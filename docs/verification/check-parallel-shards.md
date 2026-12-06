# Proof of done: check-parallel-shards

Date: 2026-12-07
Branch: chore/check-parallel-shards

## What changed

- `scripts/check.sh` gains `--shards`: the three CI shards of `tests/ci/shards.txt` run concurrently, each on its own `SHARE_TEST_PORT_BASE` (chain 46100, members-a 46200, members-b 46300). Each shard logs to its own file and stamps its own elapsed seconds; a failing shard prints its FAIL lines and the last 40 log lines; the step fails when any shard fails. bash 3.2 safe (no `wait -n`).
- Each shard runs through its own view of the repo, a directory of symlinks into the checkout. The suite derives `bin/handout`'s path from share.sh's location (`$SH`) and its end-of-run guards count `pgrep -f "$SH serve"`, so shards on one path see each other's servers: the first run of this branch failed exactly there (`no suite serve still running: expected '0', got '2'`). Distinct `$SH` paths fix it while still exercising the working tree, uncommitted edits included.
- With no merge base (a tagless shallow clone, the `independent-check` case) `check.sh` now skips the PR-shape check with a note instead of exiting 2. With a base ref nothing changes.
- Default `check.sh`, `--fast` and `--suite` are unchanged; `--shards` is opt-in.

Wall clock: the serial suite takes about 1353 s on this Mac mini (the `ci-shards` proof). The parallel run below finishes the same coverage in 941 s, bounded by the `chain` shard, which `ci.yml` already names as the floor of a sharded run.

## Recorded run

Command: `CHECK_PR_TITLE='chore(harness): run bash test shards in parallel in check.sh' CHECK_PR_BODY='no-board-row: <reason>\nno-proof: <this file, not yet committed>' bash scripts/check.sh --shards` under `time`
Exit: 0
Output:
```
== suite shards (tests/ci/shards.txt)
shard-check: 87 sections, 3 shards, each section in exactly one
== Handout Bar (swift test)
Executed 428 tests, with 0 failures (0 unexpected) in 8.480 (8.504) seconds
== suite as parallel shards
  ok    shard chain (port base 46100, 941s)
  ok    shard members-a (port base 46200, 647s)
  ok    shard members-b (port base 46300, 378s)
shards: 941s wall clock, 3 shards, 0 failed
swift test: Executed 428 tests, with 0 failures (0 unexpected) in 8.480 (8.504) seconds
check: all clear

real	16m54.104s
```
(earlier harness steps all green, 25 lines cut)
Verdict: PASS

## Negative control

The break: `printf '#!/usr/bin/env bash\nexit 3\n' > tests/ci/run-shard.sh`, so every shard process exits 3 the moment it starts. `check.sh --shards` must catch it and exit non-zero.

Command: `CHECK_PR_TITLE='chore(harness): run bash test shards in parallel in check.sh' CHECK_PR_BODY='no-board-row: <reason>\nno-proof: <this file, not yet committed>' bash scripts/check.sh --shards --fast` with the break applied, under `time`
Exit: 1
Output:
```
== suite as parallel shards
  FAIL  shard chain (port base 46100, 0s)
  FAIL  shard members-a (port base 46200, 0s)
  FAIL  shard members-b (port base 46300, 0s)
shards: 0s wall clock, 3 shards, 3 failed
== suite as parallel shards: FAILED
check: 1 failed

real	0m42.930s
```
(each shard log held only its one-line banner, so the tails printed nothing)
Verdict: RED, as expected

This proves the runner collects every shard's exit code, reports each failure by name, and turns any shard failure into a non-zero exit. Restored with `git checkout -- tests/ci/run-shard.sh`, then the green run again:

Command: `CHECK_PR_TITLE='chore(harness): run bash test shards in parallel in check.sh' CHECK_PR_BODY='no-board-row: <reason>\nno-proof: <this file, not yet committed>' bash scripts/check.sh --shards --fast` under `time`
Exit: 0
Output:
```
note  --fast: swift test skipped
== suite as parallel shards
  ok    shard chain (port base 46100, 917s)
  ok    shard members-a (port base 46200, 585s)
  ok    shard members-b (port base 46300, 284s)
shards: 917s wall clock, 3 shards, 0 failed
check: all clear

real	15m59.905s
```
Verdict: PASS

## Default run unchanged

Command: `CHECK_PR_TITLE='chore(harness): run bash test shards in parallel in check.sh' CHECK_PR_BODY='no-board-row: <reason>\nno-proof: <this file, not yet committed>' bash scripts/check.sh`
Exit: 0
Output:
```
== suite shards (tests/ci/shards.txt)
shard-check: 87 sections, 3 shards, each section in exactly one
== Handout Bar (swift test)
Executed 428 tests, with 0 failures (0 unexpected) in 6.798 (6.821) seconds
swift test: Executed 428 tests, with 0 failures (0 unexpected) in 6.798 (6.821) seconds
check: all clear
```
(harness steps above it all green, cut)
Verdict: PASS

## Not proven

- The serial `--suite` path was not rerun here; it is unchanged and still the same command CI never runs sharded.
- The `pkill -f "bin/handout leave"` in tests/members.sh matches any checkout path, so a `leave` mid-flight in another shard could still be killed. The window is narrow (the only `leave` section is in members-a) and out of scope for a check.sh-only change.
- The no-merge-base path was exercised by reading the code, not from a real shallow clone.
