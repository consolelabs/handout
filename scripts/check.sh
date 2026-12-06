#!/usr/bin/env bash
# check.sh - the one local command before a push (VER-01). It runs the checks
# CI runs, so a push does not wait for CI to find them. Needs bash, git and gh.
#
#   bash scripts/check.sh            the harness checks, parse, lint, shards, leak gates, Swift tests
#   bash scripts/check.sh --fast     the same without the Swift tests
#   bash scripts/check.sh --suite    the same plus the bash suite (bash tests/share.sh, minutes)
#   bash scripts/check.sh --shards   the same plus the suite as the 3 CI shards in parallel
#                                    (chain, members-a, members-b on port bases 46100 to 46300)
#
# A tool that is not installed (shellcheck, swift) is skipped with a note: CI
# runs it. With no base ref (a tagless shallow clone) the PR-shape check is
# skipped with a note instead of failing. Exit 0 all clear, 1 a check failed,
# 2 a bad flag.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

fast=0
suite=0
shards=0
for arg in "$@"; do
    case "$arg" in
    --fast) fast=1 ;;
    --suite) suite=1 ;;
    --shards) shards=1 ;;
    *)
        echo "check: unknown flag $arg (use --fast, --suite or --shards)" >&2
        exit 2
        ;;
    esac
done

base_ref="${CHECK_BASE_REF:-origin/main}"
have_base=1
if ! BASE_SHA="$(git merge-base "$base_ref" HEAD 2>/dev/null)"; then
    have_base=0
    BASE_SHA=""
    echo "note  no merge base with $base_ref: the PR-shape check is skipped (a shallow clone has no base ref)"
fi
HEAD_SHA="$(git rev-parse HEAD)"
export BASE_SHA HEAD_SHA

if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
    echo "note  uncommitted changes are not checked: PR shape reads commits, so commit first"
fi

PR_TITLE="${CHECK_PR_TITLE-}"
PR_BODY="${CHECK_PR_BODY-}"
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
    if [ -z "$PR_TITLE" ]; then PR_TITLE="$(pr_field title)"; fi
    if [ -z "$PR_BODY" ]; then PR_BODY="$(pr_field body)"; fi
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

# Parallel shards: the three CI shards of tests/ci/shards.txt at once. Each runs in its
# own view of the repo (a directory of symlinks into this checkout) on its own
# SHARE_TEST_PORT_BASE. The suite derives bin/handout's path from share.sh's location
# ($SH) and its end-of-run guards count `pgrep -f "$SH serve"`, so shards on the one
# path would see each other's servers and fail; the symlinked path keeps each $SH
# distinct while still exercising the working tree, uncommitted edits included. Each
# shard logs to its own file and stamps its own elapsed seconds; a failing shard shows
# its FAIL lines plus the tail of its log. Exit 1 when any shard fails.
# bash 3.2 safe: no wait -n, no associative arrays.
shard_names=(chain members-a members-b)
shard_bases=(46100 46200 46300)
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
    SHARE_TEST_PORT_BASE="$2" bash "$5/tests/ci/run-shard.sh" "$1" >"$3" 2>&1
    rc=$?
    echo $((SECONDS - t0)) >"$4"
    return "$rc"
}
run_shards() {
    local dir i rc=0 failed=0 t0=$SECONDS elapsed shard_rc
    local pids=()
    dir="$(mktemp -d)" || return 1
    for i in "${!shard_names[@]}"; do
        shard_tree "$dir/${shard_names[i]}" || { rm -rf "$dir"; return 1; }
        run_one_shard "${shard_names[i]}" "${shard_bases[i]}" "$dir/${shard_names[i]}.log" "$dir/${shard_names[i]}.time" "$dir/${shard_names[i]}" &
        pids[i]=$!
    done
    for i in "${!shard_names[@]}"; do
        if wait "${pids[i]}"; then shard_rc=0; else shard_rc=1; fi
        elapsed="-"
        [ -f "$dir/${shard_names[i]}.time" ] && read -r elapsed <"$dir/${shard_names[i]}.time"
        if [ "$shard_rc" -eq 0 ]; then
            echo "  ok    shard ${shard_names[i]} (port base ${shard_bases[i]}, ${elapsed}s)"
        else
            echo "  FAIL  shard ${shard_names[i]} (port base ${shard_bases[i]}, ${elapsed}s)"
            grep -n "  FAIL" "$dir/${shard_names[i]}.log"
            tail -n 40 "$dir/${shard_names[i]}.log"
            failed=$((failed + 1))
            rc=1
        fi
    done
    echo "shards: $((SECONDS - t0))s wall clock, ${#shard_names[@]} shards, $failed failed"
    rm -rf "$dir"
    return "$rc"
}

if [ -f scripts/check-owners.sh ]; then step "owners (CI-05)" bash scripts/check-owners.sh; fi
if [ -f scripts/secret-scan.sh ]; then step "secret scan (BLD-06)" bash scripts/secret-scan.sh; fi
if [ "$have_base" -eq 1 ] && [ -f scripts/pr-shape.sh ]; then step "PR shape (PLAN-04, VER-02 to VER-05, MRG-02, REL-01, BLD-02)" bash scripts/pr-shape.sh; fi
if [ -f scripts/check-no-tenant-leak.sh ]; then step "tenant leak gate" bash scripts/check-no-tenant-leak.sh; fi
step "feature registry sync" bash scripts/check-features-sync.sh

# The repo's own commands, the same ones CI runs (AGENTS.md, Commands).
step "parse under /bin/bash 3.2" bash -c '/bin/bash -n bin/handout && /bin/bash -n install.sh'
if command -v shellcheck >/dev/null 2>&1; then
    step "shellcheck" shellcheck bin/handout install.sh tests/share.sh tests/members.sh tests/e2e.sh tests/ci/*.sh demo/render.sh mac/*.sh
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
    step "suite (tests/share.sh)" bash tests/share.sh
fi

if [ -n "$swift_summary" ]; then echo "swift test: $swift_summary"; fi
if [ "$fails" -ne 0 ]; then
    echo "check: $fails failed"
    exit 1
fi
echo "check: all clear"
