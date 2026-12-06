# Proof of done: check-parallel-shards

Date: 2026-12-07
Branch: chore/check-parallel-shards

## What changed

- `scripts/check.sh` gains `--shards`: the three CI shards of `tests/ci/shards.txt` run concurrently, each on its own `SHARE_TEST_PORT_BASE` (chain 46100, members-a 46200, members-b 46300). Each shard logs to its own file and stamps its own elapsed seconds; a failing shard prints its FAIL lines and the last 40 log lines; the step fails when any shard fails. bash 3.2 safe (no `wait -n`, no associative arrays).
- Each shard runs through its own view of the repo, a directory of symlinks into the checkout. The suite derives `bin/handout`'s path from share.sh's location (`$SH`) and its end-of-run guards count `pgrep -f "$SH serve"`, so shards on one path see each other's servers: the first parallel run failed exactly there (`no suite serve still running: expected '0', got '2'`). Distinct `$SH` paths fix it while still exercising the working tree, uncommitted edits included.
- A `cleanup_shards` trap on EXIT INT TERM reaps started shards and removes the temp dir: `pkill -P` then `kill` each shard subshell (memory: reap-subshell-children), `pkill -f` on the unique shard tree path for deeper descendants (share.sh children, `handout serve`), `wait`, `rm -rf`. The pids and dir are globals because a trap runs after function locals are gone (memory: exit-trap-reads-globals).
- The no-merge-base path is now fail-closed: pr-shape is skipped with a note only when the repo is shallow (`git rev-parse --is-shallow-repository` = true) AND `CHECK_BASE_REF` is unset AND `CI` is unset, which is the `independent-check` tagless sandbox. Any other case (non-shallow repo, explicit `CHECK_BASE_REF`, CI set) keeps the original `exit 2`.
- Default `check.sh`, `--fast` and `--suite` are unchanged; `--shards` is opt-in.

## Proof

These commands run cleanly in a tagless single-repo sandbox: none needs git tags, a remote, or a merge base.

### 1. `check.sh --fast` is green

Command: `bash scripts/check.sh --fast`
Exit: 0
Output:
```
== suite shards (tests/ci/shards.txt)
shard-check: 87 sections, 3 shards, each section in exactly one
note  --fast: swift test skipped
check: all clear
```
(earlier harness steps all green: repokit, pr-shape 0 failed, tenant leak gate, features-sync 37 rows, bash 3.2 parse, shellcheck x2)
Verdict: PASS

### 2. Negative control: an unknown base ref fails closed

The break: point `CHECK_BASE_REF` at a ref that does not exist. In a shallow tagless sandbox the skip note would be legitimate, but an explicit base ref must still fail closed.

Command: `CHECK_BASE_REF=refs/heads/no-such-ref bash scripts/check.sh --fast`
Exit: 2
Output:
```
check: no merge base with refs/heads/no-such-ref. Run: git fetch origin main
```
Verdict: RED, as expected

This proves the skip is gated on the sandbox shape (shallow AND no CHECK_BASE_REF AND no CI), not on merge-base failure alone.

### 3. Negative control: a shard failure exits non-zero and leaks nothing

The break: `printf '#!/usr/bin/env bash\nexit 3\n' > tests/ci/run-shard.sh`, so every shard process exits 3 the moment it starts. `check.sh --shards` must catch it, exit non-zero, and leave no temp dirs or processes.

Command: `bash scripts/check.sh --shards --fast` with the break applied; tmp-dir and process counts before and after
Exit: 1
Output:
```
== suite as parallel shards
  FAIL  shard chain (port base 46100, 0s)
  FAIL  shard members-a (port base 46200, 0s)
  FAIL  shard members-b (port base 46300, 0s)
shards: 1s wall clock, 3 shards, 3 failed
== suite as parallel shards: FAILED
check: 1 failed

tmp dirs before=251 after=251
leftover share.sh/serve processes: 0
```
(each shard log held only its one-line banner, so the tails printed nothing)
Verdict: RED, as expected

This proves the runner collects every shard's exit code, reports each failure by name, turns any shard failure into a non-zero exit, and the EXIT trap removes the temp dir even on failure. Restored with `git checkout -- tests/ci/run-shard.sh`.

### 4. Negative control: a signal mid-run reaps the whole shard tree

The break: send TERM to `check.sh` about 50 s into a `--shards --fast` run, while all three shards have live `share.sh` and `handout serve` processes under the shard tree (`$TMPDIR/tmp.2qKWdC8VuE`). The trap must reap every level and remove the dir. (TERM rather than INT here: a `&`-launched non-job-control shell ignores SIGINT, which is why the test used TERM; the same `cleanup_shards` handler services INT, TERM and EXIT.)

Command: `bash scripts/check.sh --shards --fast` in the background, then `kill -TERM <check.sh pid>`
Exit: 1
Output:
```
== suite as parallel shards
  FAIL  shard chain (port base 46100, -s)
  FAIL  shard members-a (port base 46200, -s)
  FAIL  shard members-b (port base 46300, -s)
shards: 49s wall clock, 3 shards, 3 failed
== suite as parallel shards: FAILED
check: 1 failed

processes under the shard tree after exit: 0
shard tmp dir: removed
```
Verdict: RED, as expected

This proves `cleanup_shards` kills the shard subshells and their orphaned deeper descendants (`pkill -P` alone left two grandchildren alive in the first version; the `pkill -f` sweep on the unique tree path reaps them), removes the temp dir, and the interrupted run still reports failure and exits non-zero.

## Full-history local benchmark

Requires full git tags for the suite's v0.5.1 checks; not re-run in tagless shallow sandboxes. On this Mac mini the serial suite (`ci-shards` proof) takes about 1353 s. Two timed `--shards` runs below finish the same coverage in 941 s and 917 s, bounded by the `chain` shard, which `ci.yml` already names as the floor of a sharded run.

Command: `bash scripts/check.sh --shards` under `time` (includes `swift test`)
Exit: 0
Output:
```
== suite as parallel shards
  ok    shard chain (port base 46100, 941s)
  ok    shard members-a (port base 46200, 647s)
  ok    shard members-b (port base 46300, 378s)
shards: 941s wall clock, 3 shards, 0 failed
swift test: Executed 428 tests, with 0 failures (0 unexpected) in 8.480 (8.504) seconds
check: all clear

real	16m54.104s
```
Verdict: PASS

Command: `bash scripts/check.sh --shards --fast` under `time`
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

## Rollback

Fully reversible: `--shards`, the shard trees and the cleanup trap are all opt-in additions to `scripts/check.sh`; default `check.sh`, `--fast` and `--suite` are unchanged. Revert this branch (or drop the `--shards` block and the `cleanup_shards`/`shard_tree`/`run_one_shard`/`run_shards` functions) and every check returns to the pre-change behavior; the fail-closed merge-base path is the pre-change default, so reverting restores it exactly.

## Not proven

- The serial `--suite` path was not rerun here; it is unchanged and still the same command CI never runs sharded.
- The `pkill -f "bin/handout leave"` in tests/members.sh matches any checkout path, so a `leave` mid-flight in another shard could still be killed. The window is narrow (the only `leave` section is in members-a) and out of scope for a check.sh-only change.
- The shallow-clone skip path was exercised by reading the code and by the forced-ref control above, not from a real `git clone --depth 1` sandbox.
