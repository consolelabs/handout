#!/usr/bin/env bash
# secret-scan.sh - fail when a tracked file holds a secret value (BLD-06).
#
#   bash scripts/secret-scan.sh
#
# A grep scanner, no download and no network: bash, git and grep. It reads every
# tracked text file of the current checkout (not the git history) for:
#   - a private key block
#   - a cloud, source host, chat, payment or model API token with a known prefix
#   - a quoted value of 16+ characters assigned to a name like password, secret,
#     api_key, access_token or auth_token
#   - a tracked file named .env, *.pem, *.p12, *.pfx, id_rsa or id_ed25519
# It prints the file and line, never the value. A false positive gets the words
# `secret-scan: allow <reason>` on the same line. A path that holds fake secrets on
# purpose (test fixtures a scanner must see) goes in secret_scan_exclude in
# kit.toml ([repo], or legacy repokit.toml), a list of repo paths, a folder
# ending in /. The list is read from the config beside this script, so in CI it
# is the base branch's copy and a PR cannot exclude its own file; a change to
# kit.toml or repokit.toml is a harness change that a person reads at merge
# (MRG-06). A value that really is a secret
# gets removed, the credential rotated, and the value read from the environment or
# a secret store. A scanner that knows the vendor formats (gitleaks, trufflehog)
# finds more; this one is the floor that needs nothing installed.
# Exit 0 clean, 1 findings or a bad exclusion, 2 not in a git work tree.
set -uo pipefail
cfg_dir="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd)"
cd "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || {
    echo "secret-scan: run it inside a git work tree" >&2
    exit 2
}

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

toml=""
cfg_name=""
need_legacy=0
if [ -e "$cfg_dir/kit.toml" ]; then
    if [ ! -f "$cfg_dir/kit.toml" ] || [ ! -r "$cfg_dir/kit.toml" ]; then
        echo "secret-scan: kit.toml cannot be read" >&2
        exit 1
    fi
    kit_state="$(kit_toml_state <"$cfg_dir/kit.toml")"
    case "$kit_state" in
    repo)
        toml="$cfg_dir/kit.toml"
        cfg_name="kit.toml"
        ;;
    devonly)
        need_legacy=1
        ;;
    *)
        echo "secret-scan: kit.toml is malformed (fix kit.toml and run again; put every repokit key under [repo])" >&2
        exit 1
        ;;
    esac
else
    need_legacy=1
fi
if [ "$need_legacy" -eq 1 ] && [ -e "$cfg_dir/repokit.toml" ]; then
    if [ ! -f "$cfg_dir/repokit.toml" ] || [ ! -r "$cfg_dir/repokit.toml" ]; then
        echo "secret-scan: repokit.toml cannot be read" >&2
        exit 1
    fi
    toml="$cfg_dir/repokit.toml"
    cfg_name="repokit.toml"
fi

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

# The excluded paths, as git pathspecs. A path that is empty, absolute, leaves
# the repo or carries pathspec magic would hide more than it names: refuse it.
excluded=()
skipped=""
if [ -n "$toml" ]; then
    while IFS= read -r x; do
        [ -n "$x" ] || continue
        case "$x" in
        . | ./ | /* | :* | *..*)
            echo "secret-scan: secret_scan_exclude in $cfg_name holds \"$x\": name a repo path such as tests/fixtures/" >&2
            exit 1
            ;;
        esac
        excluded+=(":(exclude,literal)${x#./}")
        skipped="${skipped}${skipped:+, }${x#./}"
    done <<EOF
$(toml_list secret_scan_exclude <"$toml")
EOF
fi
[ -z "$skipped" ] || echo "note  secret-scan skips secret_scan_exclude in $cfg_name: $skipped"

fails=0
report() { # report <what> <file:line>...
    local what="$1"
    shift
    local hit
    for hit in "$@"; do
        printf 'FAIL  secret-scan (BLD-06): %s at %s\n' "$what" "$hit"
        fails=$((fails + 1))
    done
}

# scan <what> <extra git grep flag or ""> <regex>: report file:line for each hit.
scan() {
    local what="$1" flag="$2" re="$3" hits
    # shellcheck disable=SC2086
    hits="$(git grep -InE $flag -e "$re" --and --not -e 'secret-scan: allow' -- . ${excluded[@]+"${excluded[@]}"} 2>/dev/null | cut -d: -f1,2)"
    [ -z "$hits" ] || {
        # shellcheck disable=SC2086
        report "$what" $hits
    }
}

scan "a private key block" "" '-----BEGIN ([A-Z]+ )*PRIVATE KEY-----'
scan "an AWS access key id" "" '(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)'
scan "a GitHub token" "" '(^|[^A-Za-z0-9])(gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,})'
scan "a Slack token" "" '(^|[^A-Za-z0-9])xox[abprs]-[A-Za-z0-9-]{10,}'
scan "a Google API key" "" '(^|[^A-Za-z0-9])AIza[0-9A-Za-z_-]{35}'
scan "a live payment key" "" '(^|[^A-Za-z0-9])[sr]k_live_[0-9A-Za-z]{16,}'
scan "a model API key" "" '(^|[^A-Za-z0-9])sk-(ant-)?[A-Za-z0-9_-]{32,}'
scan "a quoted secret assignment" "-i" "(password|passwd|secret|api[_-]?key|access[_-]?token|auth[_-]?token)[A-Za-z0-9_]*[[:space:]]*[:=][[:space:]]*[\"'][^\"'\$<{[:space:]]{16,}[\"']"

while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$(basename "$f")" in
    .env | *.pem | *.p12 | *.pfx | id_rsa | id_ed25519)
        report "a file that holds secrets by name" "$f"
        ;;
    esac
done <<EOF
$(git ls-files -- . ${excluded[@]+"${excluded[@]}"})
EOF

if [ "$fails" -ne 0 ]; then
    echo "      fix: remove the value, rotate the credential, and read it from the environment or a secret store. A false positive gets: secret-scan: allow <reason> on the line"
    echo "secret-scan: $fails finding(s)"
    exit 1
fi
echo "secret-scan: $(git ls-files -- . ${excluded[@]+"${excluded[@]}"} | wc -l | tr -d ' ') tracked files, no secret found"
