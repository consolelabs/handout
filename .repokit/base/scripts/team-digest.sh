#!/usr/bin/env bash
# team-digest.sh - the daily digest that replaces the stand-up (OPS-01). Prints
# markdown to stdout: what merged, what is open, who works on what. Reads GitHub
# through gh and, when the repo has one, the board file. Posts nothing and
# writes nothing: schedule it, then send its output where the team reads it.
# Say when it runs in docs/team/digest.md.
#
#   bash scripts/team-digest.sh              # last 24 hours
#   bash scripts/team-digest.sh --hours 72   # a longer window
#   bash scripts/team-digest.sh --backlog PATH
#
# Sections:
#   1. PRs merged in the last N hours (default 24)
#   2. Open PRs with author and age
#   3. Open issues with assignee and whether they carry the ready label
#   4. Executing rows: board rows whose Status starts with executing (only when
#      _meta/BACKLOG.md or --backlog PATH exists; a row is | ID-n | item | notes | status |)
# Needs gh, logged in. Exit 0 printed, 1 gh is missing, 2 bad usage.
set -euo pipefail

usage() { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; }

hours=24
backlog=""
while [ $# -gt 0 ]; do
    case "$1" in
    --hours)
        [ $# -ge 2 ] || {
            echo "team-digest: --hours needs a value" >&2
            exit 2
        }
        hours="$2"
        shift 2
        ;;
    --backlog)
        [ $# -ge 2 ] || {
            echo "team-digest: --backlog needs a path" >&2
            exit 2
        }
        backlog="$2"
        shift 2
        ;;
    -h | --help)
        usage
        exit 0
        ;;
    *)
        echo "team-digest: unknown argument: $1" >&2
        exit 2
        ;;
    esac
done
case "$hours" in
'' | *[!0-9]*)
    echo "team-digest: --hours must be a whole number" >&2
    exit 2
    ;;
esac

command -v gh >/dev/null 2>&1 || {
    echo "team-digest: gh is not installed" >&2
    exit 1
}

root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
[ -n "$backlog" ] || backlog="$root/_meta/BACKLOG.md"

# ISO time N hours ago: BSD date first (macOS), then GNU date.
since="$(date -u -v-"${hours}"H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null ||
    date -u -d "${hours} hours ago" +%Y-%m-%dT%H:%M:%SZ)"

echo "# Team digest"
echo
echo "Window: merged since $since (last ${hours}h)."
echo

section() { # section <title> <gh command...>: the lines, or "- none", or the gh error
    local title="$1" out
    shift
    echo "## $title"
    echo
    if out="$("$@" 2>&1)"; then
        if [ -n "$out" ]; then echo "$out"; else echo "- none"; fi
    else
        echo "- gh failed: $out"
    fi
    echo
}

section "Merged PRs" gh pr list --state merged --limit 100 --search "merged:>=${since}" \
    --json number,title,author,mergedAt \
    --jq 'sort_by(.mergedAt) | reverse | .[] | "- #\(.number) \(.title) (\(.author.login))"'

# shellcheck disable=SC2016  # $h and $age are jq variables
section "Open PRs" gh pr list --state open --limit 100 \
    --json number,title,author,createdAt,isDraft \
    --jq '.[] | ((now - (.createdAt | fromdateiso8601)) / 3600 | floor) as $h
      | (if $h >= 48 then "\($h / 24 | floor)d" else "\($h)h" end) as $age
      | "- #\(.number) \(.title) (\(.author.login), \($age) old\(if .isDraft then ", draft" else "" end))"'

# shellcheck disable=SC2016  # $who is a jq variable
section "Open issues" gh issue list --state open --limit 100 \
    --json number,title,assignees,labels \
    --jq '.[] | ([.assignees[].login] | join(",")) as $who
      | "- #\(.number) \(.title) (\(if $who == "" then "unassigned" else $who end), \(if any(.labels[]; .name == "ready") then "ready" else "not ready" end))"'

if [ -f "$backlog" ]; then
    echo "## Executing rows"
    echo
    executing="$(awk -F'|' '
        function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
        /^\| ID-[0-9]+ / {
            status = trim($5)
            if (status !~ /^executing/) next
            printf "- %s (%s), %s\n", trim($2), trim($3), status
        }' "$backlog")"
    if [ -n "$executing" ]; then echo "$executing"; else echo "- none"; fi
fi
