#!/usr/bin/env bash
# Negative controls for shard-check.sh: each break of a rule (a section in no shard or in two, a pull across shards, a shard no
# CI job runs, a check in the shared setup) turns it red; the real tree is green.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$here/../.."
work="$(mktemp -d)"; trap 'mv "$work" "${TMPDIR:-/tmp}/shard-check-test.$$.old"' EXIT
fail=0
expect() { # expect <want rc> <label> <root>
  out="$(SHARD_CHECK_ROOT="$3" bash "$here/shard-check.sh" 2>&1)"; rc=$?
  if [[ $rc == "$1" ]]; then echo "  ok    $2 (exit $rc)"; else echo "  FAIL  $2: exit $rc, want $1"; echo "$out"; fail=1; fi
  printf '%s\n' "$out" | sed 's/^/        /'
}
fresh() { rm -rf "$work/t"; mkdir -p "$work/t/tests/ci" "$work/t/.github/workflows"; cp "$repo"/tests/handout.sh "$repo"/tests/members.sh "$work/t/tests/"; cp "$repo"/tests/ci/shards.txt "$repo"/tests/ci/shared-setup.sh "$work/t/tests/ci/"; cp "$repo"/.github/workflows/ci.yml "$work/t/.github/workflows/"; }

fresh; expect 0 "the committed shards cover every section once" "$work/t"
fresh; printf '%s\n' 'if section "members: a section no shard names"; then' 'true' 'fi' >>"$work/t/tests/members.sh"
expect 1 "a new section in no shard turns it red" "$work/t"
fresh; sed -i.bak -E 's/^members-b\t\^members: \(/members-b\t^members: (member rm and member purge|/' "$work/t/tests/ci/shards.txt"
expect 1 "a section in two shards turns it red" "$work/t"
fresh; printf 'extra\t^no such section$\n' >>"$work/t/tests/ci/shards.txt"
expect 1 "a shard that names no section turns it red" "$work/t"
fresh; sed -i.bak 's/^# pull late -> r2$/# pull late -> r2 core/' "$work/t/tests/handout.sh"
expect 1 "a group that pulls a group of another shard turns it red" "$work/t"
fresh; sed -i.bak 's/shard: \[core, tenant, state, /shard: [core, tenant, /' "$work/t/.github/workflows/ci.yml"
expect 1 "a shard that no CI job runs turns it red" "$work/t"
fresh; printf 'need_x() {\n  check "a repeated check" 1 1\n}\n' >>"$work/t/tests/ci/shared-setup.sh"
expect 1 "a check in the shared setup turns it red" "$work/t"
fresh; printf 'need_x() {\n  true\n}\n' >>"$work/t/tests/ci/shared-setup.sh"
expect 1 "a shared setup with no name line turns it red" "$work/t"
fresh; sed -i.bak 's/pair: \[members-a state, /pair: [members-a, /' "$work/t/.github/workflows/ci.yml"
expect 1 "a shard in no macOS pair turns it red" "$work/t"
fresh; sed -i.bak 's/pair: \[members-a state, core tenant/pair: [members-a state, core state tenant/' "$work/t/.github/workflows/ci.yml"
expect 1 "a shard in two macOS pairs turns it red" "$work/t"
fresh; sed -i.bak 's/"pair":"members-b members-c"/"pair":"core tenant"/' "$work/t/.github/workflows/ci.yml"
expect 1 "leaving out a pair that test-macos does not run turns it red" "$work/t"

# run-shards.sh prints both results, also when the first shard is red (a stub stands in for the suite)
fresh; cp "$here/run-shards.sh" "$work/t/tests/ci/"
# shellcheck disable=SC2016 # literal code for the stub
printf 'echo "ran $1"; [[ $1 != red ]]\n' >"$work/t/tests/ci/run-shard.sh"
out="$(bash "$work/t/tests/ci/run-shards.sh" red green)"; rc=$?
if [[ $rc == 1 && $out == *"ran red"*"ran green"*"red exit 1, green exit 0"* ]]; then echo "  ok    a red first shard still shows both results (exit 1)"
else echo "  FAIL  run-shards.sh red green: exit $rc"; echo "$out"; fail=1; fi
exit "$fail"
