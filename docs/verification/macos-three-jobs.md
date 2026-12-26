# Proof of done: macos-three-jobs

On a push to `main`, macOS runs the six shards in three jobs, two side by side in each. The pair that `test-macos` ran, and the job `mac`, are left out when the pull request was green for exactly the same files. Date: 2026-12-26.

```
Command: bash tests/ci/shard-check-test.sh
Exit: 0
Output (the new cases):
  ok    a shard in no macOS pair turns it red (exit 1)
  ok    a shard in two macOS pairs turns it red (exit 1)
  ok    leaving out a pair that test-macos does not run turns it red (exit 1)
  ok    a red first shard still shows both results (exit 1)
Verdict: PASS
```

```
Command: the shards of the macOS jobs in ci.yml, sorted: main, then this branch
Exit: 0
Output:
before: core members-a members-b members-c state tenant
after:  core members-a members-b members-c state tenant
Verdict: PASS
```

```
Command: bash tests/ci/run-shards.sh <pair>, both pairs at the same time on one Linux machine
Exit: 0
Output:
members-a exit 0 (108 checks), state exit 0 (324 checks)
core exit 0 (653 checks), tenant exit 0 (984 checks)
Verdict: PASS
```

## Negative control

```
Command: bash tests/ci/shard-check.sh, with `state` taken out of its pair, then with `state` in two pairs
Exit: 1
Output:
shard-check: the macOS pairs run shard state 0 times, want 1
shard-check: the macOS pairs run shard state 2 times, want 1
Verdict: RED, as expected
```

`scripts/negative-control.sh` ran both breaks: green, red, restored, green.

Not proven: the jobs `tested` and `test-full-macos` run on a push only, so their first run is after the merge.
