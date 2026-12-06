#!/usr/bin/env bash
# pr-merge.sh - the merge guard (MRG-03, MRG-04, MRG-06). Squash-merge a PR only when it is safe.
#
#   bash scripts/pr-merge.sh <number>            check, then merge and delete the branch
#   bash scripts/pr-merge.sh --wait <number>     wait for pending checks, then check and merge
#   bash scripts/pr-merge.sh --dry-run <number>  print the verdict, merge nothing
#   bash scripts/pr-merge.sh --allow-harness-change=<head sha> <number>
#   bash scripts/pr-merge.sh --help
#
# Refuses a draft, a failing or pending check, and a merge conflict. --wait polls
# the PR's check rollup until a check has registered, none is pending and GitHub
# has computed mergeability, then judges as usual; --timeout <seconds> (default 900) bounds
# the wait: on a timeout it exits 1 and names the checks still pending.
# PR_MERGE_POLL_SECS sets the poll interval (default 15).
# It also refuses (MRG-06) a PR that changes scripts/, .github/, .githooks/,
# .claude/, kit.toml or repokit.toml (the settings the guards read, the
# secret-scan exclusions among them) unless a person who read that diff names
# the PR head sha in the flag above: the guard cannot be edited by the change
# it judges.
# And it refuses (MRG-04) a PR that changes a path in door_paths of kit.toml
# ([repo], or legacy repokit.toml, read from the PR's base branch, so the PR
# cannot edit its own door) unless the body has a line
# `One-way door: <door>. Second yes: #<login>` and <login>, who is not the
# author, approved the PR (latest review is an approval).
# A repo whose kit.toml (or legacy repokit.toml, read from the base branch)
# lists exactly one login in `maintainers` has a sole maintainer: a door PR
# (MRG-04) then needs no `Second yes:` line and no second approval, because the
# maintainer's own merge is the yes. The mode comes from that file alone, never
# from who runs this.
# MRG-06 is not relaxed: a harness PR still needs --allow-harness-change=<head sha>.
# With two or more maintainers, or no list, the rules above stand.
# The merge is pinned to the head that was judged, so a push after the check
# makes GitHub refuse it.
# Needs gh. Exit 0 merged (or dry run clean), 1 refused, 2 bad usage.
set -euo pipefail

dry=0
wait=0
allow=""
timeout=900
timeout_set=0
number=""
while [ $# -gt 0 ]; do
    arg="$1"
    shift
    case "$arg" in
    -h | --help)
        sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    --dry-run) dry=1 ;;
    --wait) wait=1 ;;
    --allow-harness-change=*) allow="${arg#--allow-harness-change=}" ;;
    --timeout | --timeout=*)
        if [ "$arg" = "--timeout" ]; then
            [ $# -gt 0 ] || {
                echo "pr-merge: --timeout needs a number of seconds" >&2
                exit 2
            }
            val="$1"
            shift
        else
            val="${arg#--timeout=}"
        fi
        case "$val" in
        '' | *[!0-9]*)
            echo "pr-merge: --timeout needs a whole number of seconds, got \"$val\"" >&2
            exit 2
            ;;
        esac
        timeout="$val"
        timeout_set=1
        ;;
    -*)
        echo "pr-merge: unknown option $arg" >&2
        exit 2
        ;;
    *) number="$arg" ;;
    esac
done
case "$number" in
'' | *[!0-9]*)
    echo "pr-merge: give a PR number: bash scripts/pr-merge.sh <number>" >&2
    exit 2
    ;;
esac
if [ "$timeout_set" -eq 1 ] && [ "$wait" -eq 0 ]; then
    echo "pr-merge: --timeout needs --wait" >&2
    exit 2
fi

view() { gh pr view "$number" --json "$1" --jq "$2"; }

# kit_toml_state classifies kit.toml on stdin as:
#   repo    - has [repo]/[repo.*] or top-level repokit keys, never both (kit.toml wins)
#   devonly - valid TOML holding only [dev]/[dev.*] (safe to fall back to repokit.toml)
#   invalid - malformed TOML, unknown top-level keys/sections, a top-level dotted
#             repo.* key, or top-level repokit keys beside [repo]: toml_list would
#             read none of those lists (fail closed)
kit_toml_state() {
    awk '
        function scan_val(s,    i, n, ch, ch3) {
            n = length(s)
            i = 1
            while (i <= n) {
                ch = substr(s, i, 1)
                if (ml_quote != "") {
                    ch3 = substr(s, i, 3)
                    if (ch3 == ml_quote) { ml_quote = ""; i += 3; continue }
                    if (ml_quote == "\"\"\"" && ch == "\\") { i += 2; continue }
                    i++; continue
                }
                if (in_dq) {
                    if (ch == "\\") { i += 2; continue }
                    if (ch == "\"") in_dq = 0
                    i++; continue
                }
                if (in_sq) {
                    if (ch == "\047") in_sq = 0
                    i++; continue
                }
                if (ch == "#") break
                ch3 = substr(s, i, 3)
                if (ch3 == "\"\"\"" || ch3 == "\047\047\047") { ml_quote = ch3; i += 3; continue }
                if (ch == "\"") { in_dq = 1; i++; continue }
                if (ch == "\047") { in_sq = 1; i++; continue }
                if (ch == "[") { arr_depth++; i++; continue }
                if (ch == "]") { arr_depth--; if (arr_depth < 0) { invalid = 1; return }; i++; continue }
                if (ch == "{") { brace_depth++; i++; continue }
                if (ch == "}") { brace_depth--; if (brace_depth < 0) { invalid = 1; return }; i++; continue }
                i++
            }
            if (in_dq || in_sq) { invalid = 1; in_dq = 0; in_sq = 0 }
        }
        BEGIN {
            top_keys["profile"] = 1; top_keys["preset"] = 1; top_keys["ci"] = 1
            top_keys["door_paths"] = 1; top_keys["product_paths"] = 1
            top_keys["runner_labels"] = 1; top_keys["maintainers"] = 1
            top_keys["test_commands"] = 1; top_keys["secret_scan_exclude"] = 1
            top_keys["waiver"] = 1
        }
        {
            raw = $0
            sub(/\r$/, "", raw)
            if (ml_quote != "" || arr_depth > 0 || brace_depth > 0) { scan_val(raw); next }
            if (raw ~ /^[ \t]*$/ || raw ~ /^[ \t]*#/) next
            if (raw ~ /^[ \t]*\[/) {
                if (raw ~ /^[ \t]*\[\[[ \t]*[^][#=]+[ \t]*\]\][ \t]*(#.*)?$/ ||
                    raw ~ /^[ \t]*\[[ \t]*[^][#=]+[ \t]*\][ \t]*(#.*)?$/) {
                    s = raw
                    sub(/[ \t]*#.*$/, "", s)
                    gsub(/^[ \t]*\[+|[ \t]*\]+[ \t]*$/, "", s)
                    gsub(/^[ \t]+|[ \t]+$/, "", s)
                    sec = s
                    if (sec == "repo" || sec ~ /^repo\./) repo_sec = 1
                    else if (sec == "ci" || sec ~ /^ci\./ || sec == "waiver") top_cfg = 1
                    else if (sec != "dev" && sec !~ /^dev\./) invalid = 1
                } else {
                    invalid = 1
                }
                next
            }
            eq = index(raw, "=")
            if (eq == 0) { invalid = 1; next }
            lhs = substr(raw, 1, eq - 1)
            rhs = substr(raw, eq + 1)
            gsub(/^[ \t]+|[ \t]+$/, "", lhs)
            gsub(/^[ \t]+/, "", rhs)
            if (lhs == "" || lhs !~ /^[A-Za-z0-9_."\047 -]+$/ || rhs == "" || rhs ~ /^#/) { invalid = 1; next }
            if (sec == "") {
                if (lhs in top_keys || lhs ~ /^ci\./) top_cfg = 1
                else if (lhs != "dev" && lhs !~ /^dev\./) invalid = 1
            }
            scan_val(rhs)
        }
        END {
            if (invalid || (repo_sec && top_cfg) || arr_depth != 0 || brace_depth != 0 || ml_quote != "") print "invalid"
            else if (repo_sec || top_cfg) print "repo"
            else print "devonly"
        }'
}

# toml_list <key> reads a TOML file on stdin and prints the strings of
# `key = ["a", "b"]` from [repo] (or top-level when [repo] is absent), one
# per line, across lines until the closing bracket. Other tables ([dev], etc.)
# are ignored.
toml_list() {
    awk -v key="$1" '
        {
            raw = $0
            sub(/\r$/, "", raw)
        }
        !on && raw ~ /^[ \t]*\[\[?[ \t]*[^][ \t#]/ {
            s = raw
            sub(/[ \t]*#.*$/, "", s)
            gsub(/^[ \t]*\[+|[ \t]*\]+[ \t]*$/, "", s)
            gsub(/^[ \t]+|[ \t]+$/, "", s)
            sec = s
            if (sec == "repo") has_repo = 1
            next
        }
        !on && (sec == "repo" || sec == "") && raw ~ "^[ \t]*" key "[ \t]*=" {
            on = 1
            target = sec
        }
        on {
            line = raw
            sub(/^[ \t]*#.*$/, "", line)
            sub(/[ \t]#.*$/, "", line)
            if (target == "repo") repo_buf = repo_buf line "\n"
            else top_buf = top_buf line "\n"
            if (line ~ /\]/) on = 0
        }
        END {
            if (has_repo) printf "%s", repo_buf
            else printf "%s", top_buf
        }' | { grep -o '"[^"]*"' || true; } | tr -d '"'
}

lower() { printf '%s' "$1" | tr 'A-Z' 'a-z'; }

# A check run that has not concluded, or a status that is pending, is pending.
# An empty rollup is pending too: right after a PR opens no check has registered
# yet, and the harness always installs the pr-shape job.
# shellcheck disable=SC2016
pending_expr='if ((.statusCheckRollup // []) | length) == 0 then "(no check has registered yet)" else [.statusCheckRollup[]? | select(((.conclusion // "") == "") and (((.state // "") == "") or .state == "PENDING" or .state == "EXPECTED")) | (.name // .context)] | join(", ") end'

# --wait: poll until no check is pending and mergeability is computed. A draft
# is refused at once, so it is not waited on.
if [ "$wait" -eq 1 ] && [ "$(view isDraft .isDraft)" != "true" ]; then
    interval="${PR_MERGE_POLL_SECS:-15}"
    start=$SECONDS
    while :; do
        pending="$(view statusCheckRollup "$pending_expr")"
        if [ -z "$pending" ] && [ "$(view mergeable .mergeable)" = "UNKNOWN" ]; then
            pending="(GitHub has not computed mergeability yet)"
        fi
        [ -n "$pending" ] || break
        if [ $((SECONDS - start)) -ge "$timeout" ]; then
            echo "pr-merge: timed out after ${timeout}s waiting on PR #$number, still pending: $pending" >&2
            echo "pr-merge: fix: gh pr checks $number shows the state; a run stuck in the queue needs a rerun (gh run rerun <id>), then run this again" >&2
            exit 1
        fi
        echo "pr-merge: waiting on PR #$number ($((SECONDS - start))s of ${timeout}s), pending: $pending" >&2
        sleep "$interval"
    done
fi

draft="$(view isDraft .isDraft)"
head="$(view headRefOid .headRefOid)"
mergeable="$(view mergeable .mergeable)"
# A check is good when it concluded SUCCESS, SKIPPED or NEUTRAL. A check run
# still in progress has an empty conclusion, so it counts as not good.
not_green="$(view statusCheckRollup '[.statusCheckRollup[]? | select((.conclusion // .state // "") as $c | ($c != "SUCCESS" and $c != "SKIPPED" and $c != "NEUTRAL")) | (.name // .context)] | join(", ")')"

# The changed files come from the REST API, all pages, with the old name of a
# renamed file, so a script moved out of scripts/ still counts. A list that
# cannot be read in full counts as a hit, because the part that was not read
# could hold a harness path or a door.
harness_hits=""
door_candidates=""
listed=0
if changed="$(gh api "repos/{owner}/{repo}/pulls/$number/files" --paginate --jq '.[] | "F " + .filename, (if .previous_filename then "P " + .previous_filename else empty end)')"; then
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        path="${line#? }"
        [ "${line%% *}" = "F" ] && listed=$((listed + 1))
        door_candidates="${door_candidates}${path}
"
        case "$path" in
        scripts/* | .github/* | .githooks/* | .claude/* | kit.toml | repokit.toml) harness_hits="${harness_hits}${harness_hits:+, }$path" ;;
        esac
    done <<EOF
$changed
EOF
    changed_total="$(view changedFiles '.changedFiles // empty')"
    if [ -n "$changed_total" ] && [ "$listed" -lt "$changed_total" ]; then
        harness_hits="${harness_hits}${harness_hits:+, }(only $listed of $changed_total changed files could be read)"
    fi
else
    harness_hits="(the changed files could not be read from the GitHub API)"
fi

# MRG-04: the door paths come from kit.toml (or legacy repokit.toml) on the
# base branch. A valid devkit-only kit.toml (only [dev]/[dev.*], no [repo] and
# no top-level repokit keys) falls back to repokit.toml when repokit.toml
# exists. Missing files mean no doors; any unreadable or malformed config fails
# closed.
door_hits=""
door_unreadable=""
door_fix="gh auth status, then run again"
door_cfg_name=""
base="$(view baseRefName '.baseRefName // empty')"
ref=""
[ -z "$base" ] || ref="?ref=$base"
solo=""
toml=""
need_legacy=0
if toml="$(gh api "repos/{owner}/{repo}/contents/kit.toml$ref" -H 'Accept: application/vnd.github.raw' 2>&1)"; then
    kit_state="$(printf '%s\n' "$toml" | kit_toml_state)"
    case "$kit_state" in
    repo)
        door_cfg_name="kit.toml"
        ;;
    devonly)
        need_legacy=1
        ;;
    *)
        door_unreadable="kit.toml"
        toml="kit.toml is malformed or holds repokit keys outside [repo]"
        door_fix="on the base branch, put every repokit key under [repo] in kit.toml, then run again"
        ;;
    esac
else
    case "$toml" in
    *404* | *"Not Found"*) need_legacy=1 ;;
    *) door_unreadable="kit.toml" ;;
    esac
fi
if [ "$need_legacy" -eq 1 ]; then
    if legacy_toml="$(gh api "repos/{owner}/{repo}/contents/repokit.toml$ref" -H 'Accept: application/vnd.github.raw' 2>&1)"; then
        door_cfg_name="repokit.toml"
        toml="$legacy_toml"
    else
        case "$legacy_toml" in
        *404* | *"Not Found"*) toml="" ;;
        *)
            door_unreadable="repokit.toml"
            toml="$legacy_toml"
            ;;
        esac
    fi
fi
if [ -n "$door_cfg_name" ]; then
    door_paths="$(printf '%s\n' "$toml" | toml_list door_paths)"
    # Exactly one maintainer declared: a sole maintainer (MRG-04 needs no second yes).
    maintainers="$(printf '%s\n' "$toml" | toml_list maintainers)"
    if [ -n "$maintainers" ] && [ "$(printf '%s\n' "$maintainers" | wc -l | tr -d ' ')" -eq 1 ]; then solo="$maintainers"; fi
else
    door_paths=""
fi
if [ -n "$door_paths" ]; then
    while IFS= read -r path; do
        [ -n "$path" ] || continue
        while IFS= read -r door; do
            [ -n "$door" ] || continue
            case "$path" in
            "$door"*) door_hits="${door_hits}${door_hits:+, }$path" ;;
            esac
        done <<EOF
$door_paths
EOF
    done <<EOF
$door_candidates
EOF
fi

refusals=""
refuse() { refusals="${refusals}  refused: $1
"; }
if [ "$draft" = "true" ]; then refuse "the PR is a draft. Fix: gh pr ready $number"; fi
if [ -n "$not_green" ]; then refuse "checks are red or pending: $not_green. Fix: gh pr checks $number, fix the failure or wait (or run this again with --wait)"; fi
case "$mergeable" in
MERGEABLE) ;;
CONFLICTING) refuse "the PR has a merge conflict. Fix: gh pr update-branch $number, or merge main into the branch and resolve" ;;
*) refuse "GitHub has not computed mergeability yet ($mergeable). Fix: wait a minute and run again, or run with --wait" ;;
esac
if [ -n "$harness_hits" ] && [ "$allow" != "$head" ]; then
    if [ -n "$allow" ]; then
        refuse "MRG-06 the flag names $allow but the PR head is now $head, so the PR changed after it was read. Fix: read the new diff (gh pr diff $number), then pass the new head sha"
    else
        refuse "MRG-06 the PR changes the harness: $harness_hits. Fix: a person reads the diff (gh pr diff $number), then runs bash scripts/pr-merge.sh --allow-harness-change=<head sha> $number (the head is $head: --allow-harness-change=$head)"
    fi
fi

if [ -n "$door_unreadable" ]; then
    refuse "MRG-04 $door_unreadable could not be read from the base branch, so the door paths are unknown: $toml. Fix: $door_fix"
elif [ -n "$door_hits" ] && [ -z "$solo" ]; then
    body="$(view body '.body // ""')"
    author="$(view author '.author.login')"
    second=""
    while IFS= read -r line; do
        line="${line%$'\r'}"
        if [[ "$line" =~ ^One-way\ door:\ .+\.\ Second\ yes:\ \#([A-Za-z0-9][A-Za-z0-9-]*)[[:space:]]*$ ]]; then
            second="${BASH_REMATCH[1]}"
            break
        fi
    done <<EOF
$body
EOF
    # The latest decision of each reviewer counts; a comment does not change it.
    # shellcheck disable=SC2016
    approvers="$(view reviews '[(.reviews // []) | map(select(.state == "APPROVED" or .state == "CHANGES_REQUESTED" or .state == "DISMISSED")) | group_by(.author.login)[] | sort_by(.submittedAt) | last | select(.state == "APPROVED") | .author.login] | join(" ")')"
    door_fix="add one body line: One-way door: <door>. Second yes: #<github-login>, and ask that person to approve the PR"
    if [ -z "$second" ]; then
        refuse "MRG-04 the PR changes a one-way door ($door_hits) and the body has no line \"One-way door: <door>. Second yes: #<login>\". Fix: $door_fix"
    elif [ "$(lower "$second")" = "$(lower "$author")" ]; then
        refuse "MRG-04 the second yes (#$second) is the author of the PR. Fix: a different person says yes: $door_fix"
    else
        found=0
        for who in $approvers; do
            [ "$(lower "$who")" = "$(lower "$second")" ] && found=1
        done
        if [ "$found" -eq 0 ]; then
            refuse "MRG-04 #$second has not approved the PR (door paths changed: $door_hits). Fix: ask #$second to approve it (their latest review must be an approval), then run again"
        fi
    fi
fi

if [ -n "$solo" ] && [ -n "$door_hits" ]; then
    echo "pr-merge: #$solo is the sole maintainer (maintainers in $door_cfg_name), so the door change ($door_hits) needs no second yes (MRG-04)"
fi
if [ -n "$refusals" ]; then
    printf 'pr-merge: PR #%s is not safe to merge\n%s' "$number" "$refusals" >&2
    exit 1
fi
if [ "$dry" -eq 1 ]; then
    echo "pr-merge: PR #$number would merge (green, not a draft, no conflict)"
    exit 0
fi
gh pr merge "$number" --squash --delete-branch --match-head-commit "$head"
