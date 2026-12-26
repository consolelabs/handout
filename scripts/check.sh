#!/usr/bin/env bash
# check.sh - the one local command before a push (VER-01). It runs the checks
# CI runs, so a push does not wait for CI to find them. Needs bash, git and gh.
#
#   bash scripts/check.sh            the harness checks, parse, lint, shards, leak gates, Swift tests
#   bash scripts/check.sh --fast     the same without the Swift tests
#   bash scripts/check.sh --static   the same as --fast; .githooks/pre-push passes it
#   bash scripts/check.sh --suite    the same plus the bash suite (bash tests/handout.sh, minutes)
#   bash scripts/check.sh --shards   the same plus the suite as its CI shards in parallel
#                                    (tests/ci/shards.txt, on port bases 700 apart from 46100)
#
# PR shape reads commits, so commit first. The base is the merge base with the
# default branch: origin/HEAD, else origin/main, else origin/master
# (CHECK_BASE_REF changes the ref). The title and body come from
# the open PR when gh finds one. Else the title is the subject of the newest
# commit (git log -1). CHECK_PR_TITLE and CHECK_PR_BODY override each on its
# own, for a PR you have not opened yet: CHECK_PR_BODY='Closes #12'.
# A tool that is not installed (shellcheck, swift) is skipped with a note: CI
# runs it. The PR-shape check is skipped with a note only when there is no
# merge base AND the clone is shallow AND neither CHECK_BASE_REF nor CI is
# set; anywhere else a missing merge base still exits 2. Exit 0 all clear,
# 1 a check failed, 2 a bad flag or no base ref.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

fast=0
suite=0
shards=0
for arg in "$@"; do
    case "$arg" in
    --fast | --static) fast=1 ;;
    --suite) suite=1 ;;
    --shards) shards=1 ;;
    *)
        echo "check: unknown flag $arg (use --fast, --static, --suite or --shards)" >&2
        exit 2
        ;;
    esac
done

base_ref="${CHECK_BASE_REF-}"
if [ -z "$base_ref" ]; then
    base_ref="$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)"
fi
if [ -z "$base_ref" ]; then
    for b in origin/main origin/master; do
        if git rev-parse --verify -q "$b" >/dev/null 2>&1; then
            base_ref="$b"
            break
        fi
    done
fi
base_ref="${base_ref:-origin/main}"
have_base=1
if ! BASE_SHA="$(git merge-base "$base_ref" HEAD 2>/dev/null)"; then
    # Fail closed, with one narrow carve-out: a tagless shallow clone run standalone
    # (no CHECK_BASE_REF override, no CI) has no base ref to diff against at all.
    if [ "$(git rev-parse --is-shallow-repository 2>/dev/null)" = "true" ] && [ -z "${CHECK_BASE_REF-}" ] && [ -z "${CI-}" ]; then
        have_base=0
        BASE_SHA=""
        echo "note  no merge base with $base_ref: the PR-shape check is skipped (a shallow clone has no base ref)"
    else
        echo "check: no merge base with $base_ref. Run: git fetch origin && git remote set-head origin --auto" >&2
        exit 2
    fi
fi
HEAD_SHA="$(git rev-parse HEAD)"
export BASE_SHA HEAD_SHA

if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
    echo "note  uncommitted changes are not checked: PR shape reads commits, so commit first"
fi

PR_TITLE="${CHECK_PR_TITLE-}"
PR_BODY="${CHECK_PR_BODY-}"
pr_open=0
if command -v gh >/dev/null 2>&1; then
    # gh pr view needs a branch. A detached HEAD has none, so look the PR up by its commit.
    pr_field() { # pr_field <title|body>
        local value
        value="$(gh pr view --json "$1" --jq ".$1" 2>/dev/null || true)"
        if [ -z "$value" ]; then
            value="$(gh pr list --search "$HEAD_SHA" --state all --limit 1 --json title,body --jq ".[0].$1 // empty" 2>/dev/null || true)"
        fi
        printf '%s' "$value"
    }
    if [ -z "$PR_TITLE" ]; then
        PR_TITLE="$(pr_field title)"
        if [ -n "$PR_TITLE" ]; then pr_open=1; fi
    fi
    if [ -z "$PR_BODY" ]; then
        PR_BODY="$(pr_field body)"
        if [ -n "$PR_BODY" ]; then pr_open=1; fi
    fi
fi
if [ -z "$PR_TITLE" ]; then
    PR_TITLE="$(git log -1 --format=%s 2>/dev/null || true)"
fi
if [ -z "$PR_BODY" ]; then
    PR_BODY="$(git log -1 --format=%b 2>/dev/null || true)"
fi
export PR_TITLE PR_BODY

fails=0
step() { # step <label> <command...>
    local label="$1"
    shift
    echo "== $label"
    if ! "$@"; then
        fails=$((fails + 1))
        echo "== $label: FAILED"
    fi
}

# swift test prints thousands of characters. Show the pass count only, or the full output on a failure.
swift_summary=""
swift_tests() {
    local log rc
    log="$(mktemp)" || return 1
    swift test --package-path mac >"$log" 2>&1
    rc=$?
    swift_summary="$(grep -E 'Executed [0-9]+ tests?' "$log" | tail -n 1 | sed 's/^[[:space:]]*//')"
    if [ "$rc" -ne 0 ]; then cat "$log"; fi
    rm -f "$log"
    echo "${swift_summary:-no test count in the swift test output}"
    return "$rc"
}

# Parallel shards: every CI shard of tests/ci/shards.txt at once. Each runs in its
# own view of the repo (a directory of symlinks into this checkout) on its own
# HANDOUT_TEST_PORT_BASE. The suite derives bin/handout's path from handout.sh's location
# ($SH) and its end-of-run guards count `pgrep -f "$SH serve"`, so shards on the one
# path would see each other's servers and fail; the symlinked path keeps each $SH
# distinct while still exercising the working tree, uncommitted edits included. Each
# shard logs to its own file and stamps its own elapsed seconds; a failing shard shows
# its FAIL lines plus the tail of its log. Exit 1 when any shard fails.
# bash 3.2 safe: no wait -n, no associative arrays.
shard_names=()
shard_bases=()
while IFS="$(printf '\t')" read -r shard_n _; do
    case "$shard_n" in '' | \#*) continue ;; esac
    shard_names+=("$shard_n")
    shard_bases+=($((46100 + 700 * ${#shard_bases[@]})))   # a shard uses ports up to its base+383, and base+1500 to 1506
done <tests/ci/shards.txt
shard_tree() { # shard_tree <dir>: a symlink view of this checkout, so $SH inside is unique
    local e
    mkdir -p "$1" || return 1
    for e in "$PWD"/* "$PWD"/.[!.]* "$PWD"/..?*; do
        [ -e "$e" ] || continue
        ln -s "$e" "$1/$(basename "$e")" || return 1
    done
}
run_one_shard() { # run_one_shard <name> <port-base> <log> <timefile> <tree>
    local t0=$SECONDS rc
    HANDOUT_TEST_PORT_BASE="$2" bash "$5/tests/ci/run-shard.sh" "$1" >"$3" 2>&1
    rc=$?
    echo $((SECONDS - t0)) >"$4"
    return "$rc"
}
# The pids and the temp dir an EXIT/INT/TERM trap reaps are globals: a trap runs after
# the function's locals are gone (memory: exit-trap-reads-globals). pkill -P the shard
# subshell before kill, since kill alone orphans its foreground child (memory:
# reap-subshell-children); set +u so bash 3.2 can read an empty list. Deeper
# descendants (handout.sh's children, handout serve) sit more than one level down, so
# pkill -f on the shard tree path reaps them too; the mktemp dir is unique to this run,
# and every shard process carries it in argv because $SH points inside the tree.
shard_tmp_dir=""
shard_pids=()
cleanup_shards() { # kill started shards, reap them, drop the temp dir; safe to call twice
    trap - EXIT INT TERM
    set +u
    local pid
    for pid in ${shard_pids[@]+"${shard_pids[@]}"}; do
        pkill -P "$pid" 2>/dev/null || true
        kill "$pid" 2>/dev/null || true
    done
    [ -n "$shard_tmp_dir" ] && pkill -f "$shard_tmp_dir" 2>/dev/null
    wait 2>/dev/null || true
    [ -n "$shard_tmp_dir" ] && rm -rf "$shard_tmp_dir"
    shard_pids=()
    shard_tmp_dir=""
}
run_shards() {
    local i rc=0 failed=0 t0=$SECONDS elapsed shard_rc
    shard_tmp_dir="$(mktemp -d)" || return 1
    shard_pids=()
    trap cleanup_shards EXIT INT TERM
    for i in "${!shard_names[@]}"; do
        if ! shard_tree "$shard_tmp_dir/${shard_names[i]}"; then
            cleanup_shards
            return 1
        fi
        run_one_shard "${shard_names[i]}" "${shard_bases[i]}" "$shard_tmp_dir/${shard_names[i]}.log" "$shard_tmp_dir/${shard_names[i]}.time" "$shard_tmp_dir/${shard_names[i]}" &
        shard_pids[i]=$!
    done
    for i in "${!shard_names[@]}"; do
        if wait "${shard_pids[i]}"; then shard_rc=0; else shard_rc=1; fi
        elapsed="-"
        [ -f "$shard_tmp_dir/${shard_names[i]}.time" ] && read -r elapsed <"$shard_tmp_dir/${shard_names[i]}.time"
        if [ "$shard_rc" -eq 0 ]; then
            echo "  ok    shard ${shard_names[i]} (port base ${shard_bases[i]}, ${elapsed}s)"
        else
            echo "  FAIL  shard ${shard_names[i]} (port base ${shard_bases[i]}, ${elapsed}s)"
            if [ -f "$shard_tmp_dir/${shard_names[i]}.log" ]; then
                grep -n "  FAIL" "$shard_tmp_dir/${shard_names[i]}.log"
                tail -n 40 "$shard_tmp_dir/${shard_names[i]}.log"
            fi
            failed=$((failed + 1))
            rc=1
        fi
    done
    echo "shards: $((SECONDS - t0))s wall clock, ${#shard_names[@]} shards, $failed failed"
    cleanup_shards
    return "$rc"
}

if [ -f scripts/check-owners.sh ]; then step "owners (CI-05)" bash scripts/check-owners.sh; fi
if [ -f scripts/secret-scan.sh ]; then step "secret scan (BLD-06)" bash scripts/secret-scan.sh; fi
if [ -f scripts/check-no-tenant-leak.sh ]; then step "tenant leak (BLD-06)" bash scripts/check-no-tenant-leak.sh; fi
if [ -f scripts/check-features-sync.sh ] && [ -f docs/FEATURES.md ]; then step "features sync" bash scripts/check-features-sync.sh; fi
shape_fails=0
shape_out=""
if [ "$have_base" -eq 1 ] && [ -f scripts/pr-shape.sh ]; then
    shape_before=$fails
    echo "== PR shape (PLAN-04, VER-02 to VER-05, MRG-02, REL-01, BLD-02)"
    shape_rc=0
    shape_out="$(bash scripts/pr-shape.sh 2>&1)" || shape_rc=$?
    printf '%s\n' "$shape_out"
    if [ "$shape_rc" -ne 0 ]; then
        fails=$((fails + 1))
        echo "== PR shape (PLAN-04, VER-02 to VER-05, MRG-02, REL-01, BLD-02): FAILED"
    fi
    shape_fails=$((fails - shape_before))
fi

# The repo's own commands, the same ones CI runs (AGENTS.md, Commands).
step "parse under /bin/bash 3.2" bash -c '/bin/bash -n bin/handout && /bin/bash -n install.sh'
if command -v shellcheck >/dev/null 2>&1; then
    step "shellcheck" shellcheck bin/handout install.sh tests/handout.sh tests/members.sh tests/e2e.sh tests/ci/*.sh demo/render.sh mac/*.sh
    # The harness scripts come from Repokit unchanged; their info notes stay upstream's call.
    step "shellcheck (harness)" shellcheck --severity=warning scripts/*.sh .githooks/pre-commit .githooks/pre-push
else
    echo "note  shellcheck is not installed, so lint is skipped here; CI runs it"
fi
step "suite shards (tests/ci/shards.txt)" bash tests/ci/shard-check.sh
if [ "$fast" -eq 1 ]; then
    echo "note  --fast: swift test skipped"
elif command -v swift >/dev/null 2>&1; then
    step "Handout Bar (swift test)" swift_tests
else
    echo "note  swift is not installed, so the Handout Bar tests are skipped here; CI runs them"
fi
if [ "$shards" -eq 1 ]; then
    step "suite as parallel shards" run_shards
elif [ "$suite" -eq 1 ]; then
    step "suite (tests/handout.sh)" bash tests/handout.sh
fi

if [ -n "$swift_summary" ]; then echo "swift test: $swift_summary"; fi

if [ "$fails" -ne 0 ]; then
    # No PR yet and only the PR-shape checks failed: they ran on an empty
    # title and body, so the fix is to pass them inline on the first push.
    # That holds only when every FAIL is a missing-body check (VER-02 proof,
    # PLAN-04 board, REL-01 changelog); a bad title, a dash, a shellcheck or
    # mirror finding, or an incomplete proof is a real problem, not a
    # first-push one.
    body_only=0
    if [ "$shape_fails" -gt 0 ]; then
        body_only=1
        saw_fail=0
        while IFS= read -r line; do
            case "$line" in
            "FAIL  proof (VER-02)"* | "FAIL  board (PLAN-04)"* | "FAIL  changelog (REL-01)"*)
                saw_fail=1 ;;
            "FAIL  "*)
                body_only=0 ;;
            esac
        done <<EOF
$shape_out
EOF
        [ "$saw_fail" -eq 1 ] || body_only=0
    fi
    if [ "$pr_open" -eq 0 ] && [ -z "${CHECK_PR_BODY-}" ] && [ "$shape_fails" -eq "$fails" ] && [ "$body_only" -eq 1 ]; then
        cur="$(git branch --show-current 2>/dev/null || true)"
        echo "check: only the PR-shape checks failed and no PR is open on this branch yet,"
        echo "       so the checks that read the PR title or body ran on an empty one."
        echo "       Pass the body inline on the first push:"
        printf '       CHECK_PR_BODY=$'"'"'no-proof: <reason, 10+ characters>\\nno-board-row: <reason, 10+ characters>'"'"' %s %s -u origin %s\n' "git" "push" "${cur:-<branch>}"
    fi
    echo "check: $fails failed"
    exit 1
fi
echo "check: all clear"
