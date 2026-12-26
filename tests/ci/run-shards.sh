#!/usr/bin/env bash
# run-shards.sh <name> <name>...: run CI shards at the same time on one machine. Exit 1 when one of them fails.
# Each runs in its own view of the repo (symlinks) on its own port base: the suite counts the processes of its own path.
# bash 3.2 safe: macOS runs this in the jobs test-macos and test-full-macos.
set -u
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[[ $# -gt 0 ]] || { echo "usage: run-shards.sh <shard name>..." >&2; exit 2; }
work="$(mktemp -d)" || exit 1
pids=(); names=("$@"); i=0
for n in "${names[@]}"; do
  mkdir -p "$work/$n" || exit 1
  for e in "$root"/* "$root"/.[!.]*; do ln -s "$e" "$work/$n/" || exit 1; done
  HANDOUT_TEST_PORT_BASE=$((18787 + 700 * i)) bash "$work/$n/tests/ci/run-shard.sh" "$n" >"$work/$n.log" 2>&1 &
  pids[i]=$!; i=$((i + 1))
done
bad=0; i=0; sum=""
for n in "${names[@]}"; do
  wait "${pids[i]}"; rc=$?; i=$((i + 1))
  echo "===== shard $n: exit $rc ====="; cat "$work/$n.log"; sum="$sum${sum:+, }$n exit $rc"
  [[ $rc == 0 ]] || bad=1
done
echo "run-shards: $sum"
rm -rf "$work"
exit "$bad"
