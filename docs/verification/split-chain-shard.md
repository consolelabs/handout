# Proof of done: split-chain-shard

Date: 2026-12-26. Branch: `claude/session-rules-workflow-7y1wes`.

The CI shard `chain` took 898 s and set the wait of each pull request. It becomes three shards: `core`, `tenant` and `state`. The state that crossed a shard line is now built by four `need_*` functions in `tests/ci/shared-setup.sh`. The members shards become three, and `test-macos` runs two of them side by side (`tests/ci/run-shards.sh`). No test is removed or changed, and no product code changes.

## Where the 898 s went

From the timing table of the `chain` job of run 51741094208 (870 s of suite, 28 s to check out and install caddy and pandoc):

| Part | Seconds | Largest sections |
|---|---|---|
| `state groundwork: ` | 246 | G2c 86, G1 33, G2b 31 |
| the core group | 232 | `access: ` 125, `refresh racing rm` 31, `profiles` 30 |
| `r2 backend: `, `tenant: `, `import: ` | 142 | the alias fold 34, byte identity 25, gated add 23 |
| `names: SPEC-012` | 132 | crash, rollback and verify 91 |
| `serve: `, `host links: `, `worker` | 62 | tunnel drop 41 |
| `migrate: ` | 28 | one section |
| `members: phase 0` (the late group) | 22 | one section |

The sleeps are not the cost. The long waits are the product's own: a start that never answers waits 10 s, and a test reads that wait three times. The rest is many short CLI runs. So the saving comes from the split.

## What the groups truly shared

| Reader | What it read | Now |
|---|---|---|
| r2, late | the web server behind a live share, from `live shares` | `need_backend` |
| groundwork | the suite's own server on its port (G1 hung without it) | `need_server` |
| late | the saved tenant of G2b and the saved origin of G2c | `need_gt_snap`, `need_gu_snap` |
| late | the tenant homes of r2 | same shard, `# pull late -> r2` |
| groundwork | the fixtures of `migrate: ` | same shard, `# pull groundwork -> mig-fx` |

## The shard check

```
Command: bash tests/ci/shard-check.sh
Exit: 0
Output:
shard-check: setup that repeats on purpose: need_backend need_server need_gt_snap need_gu_snap
shard-check: 103 sections, 6 shards, each section in exactly one
Verdict: PASS
```

```
Command: bash tests/ci/shard-check-test.sh
Exit: 0
Output (the result lines; 40 lines of detail cut):
  ok    the committed shards cover every section once (exit 0)
  ok    a new section in no shard turns it red (exit 1)
  ok    a section in two shards turns it red (exit 1)
  ok    a shard that names no section turns it red (exit 1)
  ok    a group that pulls a group of another shard turns it red (exit 1)
  ok    a shard that no CI job runs turns it red (exit 1)
  ok    a check in the shared setup turns it red (exit 1)
  ok    a shared setup with no name line turns it red (exit 1)
Verdict: PASS
```

The last three cases are new rules. Against the shard check of `main` they fail (`exit 0, want 1`), which is the failing test this work started from.

## The same sections run

The logs of all groups, joined: run 51741094208 (before) against run 51941498015 (the first run of this pull request).

```
Command: compare the "=== <section> ===" lines and the "  ok    <check>" lines of all Ubuntu groups, sorted, random link ids masked
Exit: 0
Output:
sections: 112 before, 112 after
sections: no difference
check names: 2610 before, 2610 after
check names: no difference
checks: chain 1935 before; core 653 + tenant 984 + state 324 = 1961 after, which is 1935 plus two more copies of the 13 checks that each run makes
Verdict: PASS
```

## Times on CI

```
Command: gh api repos/consolelabs/handout/commits/<head>/check-runs (job wall time)
Exit: 0
Output:
job                 before (run 51741094208)   after (run 51941498015)
test (chain)        898 s                      gone
test (core)                                    374 s   653 checks, PASS
test (tenant)                                  355 s   984 checks, PASS
test (state)                                   335 s   324 checks, PASS
test (members-a)    440 s                      396 s   193 checks, PASS
test (members-b)    258 s                      253 s   215 checks, PASS
test-macos          480 s                      480 s   215 checks, PASS (no change to this job)
Verdict: PASS
```

`test-macos` got no runner in the first attempt and was cancelled by GitHub after 15 min in the queue. Its time is from the second attempt of the same run.

The second run (51941498015 was the first) took 489 s on macOS and 459 s for `members-a`. That is over the goal of 480 s, so the members sections were split again:

- `members-c` is new. It takes a part of `members-b`, and the sections `tenant T1 to T2` and `revoke and reconcile` of `members-a`. The two `leave` sections go from `members-a` to `members-b`. (With those three still in `members-a` it took 422 s and 488 s.)
- `test-macos` runs `members-b` and `members-c` side by side on its one runner. It runs each section it ran before, and four more.

```
Command: bash tests/ci/run-shards.sh members-b members-c
Exit: 0
Output (the split before the last three sections moved):
side by side: exit 0 136s
Verdict: PASS
```

The times of two CI runs of this final layout are in the pull request body.

## Alone, and after another group in a random order

On CI each group runs alone on a clean machine: green above. Here each new group ran right after a random other group, in one checkout and on one port base (seed 4776), as a user who is not root.

```
Command: bash tests/ci/run-shard.sh <first>; bash tests/ci/run-shard.sh <second>
Exit: 0
Output:
state,  then core    exit 0   324 checks, PASS   653 checks, PASS
core,   then state   exit 0   653 checks, PASS   324 checks, PASS
core,   then tenant  exit 0   653 checks, PASS   984 checks, PASS
Verdict: PASS
```

My first `tenant` lane had one red check (HR-02) and I stopped it: the test calls `git show` in the current folder, and I had started the lane outside the checkout. The lane above started inside it.

## All shards at once on one machine

```
Command: bash scripts/check.sh --fast --shards (the shard part)
Exit: 0 for each shard
Output:
  ok    shard core (port base 46100, 335s)
  ok    shard tenant (port base 46800, 389s)
  ok    shard state (port base 47500, 300s)
  ok    shard members-a (port base 48200, 457s)
  ok    shard members-b (port base 48900, 242s)
shards: 457s wall clock, 5 shards, 0 failed
Verdict: PASS
```

A limit that was there before: `r2 backend: byte identity` starts a server on the fixed default port 8787, whatever the port base is. Two copies of `tenant` at once on one machine can make that section red. I saw it when I ran copies side by side. The shards above do not clash: only `tenant` was seen on that port.

## Negative control

```
Command: bash tests/ci/shard-check.sh
Exit: 1
Output:
shard-check: 2 shards run section: state groundwork: G1 (tenant state)
shard-check: 2 shards run section: state groundwork: G1b (tenant state)
shard-check: 2 shards run section: state groundwork: G2a (tenant state)
shard-check: 2 shards run section: state groundwork: G2b (tenant state)
shard-check: 2 shards run section: state groundwork: G2c (tenant state)
shard-check: 2 shards run section: state groundwork: G3 (tenant state)
shard-check: 2 shards run section: state groundwork: G4 (tenant state)
shard-check: 2 shards run section: state groundwork: G13 (tenant state)
shard-check: 2 shards run section: state groundwork: G5 (tenant state)
shard-check: 2 shards run section: state groundwork: G6 (tenant state)
shard-check: 2 shards run section: state groundwork: G7 (tenant state)
shard-check: 2 shards run section: state groundwork: G8 (tenant state)
shard-check: 2 shards run section: state groundwork: G9 (tenant state)
shard-check: 2 shards run section: state groundwork: G10 (tenant state)
shard-check: 2 shards run section: state groundwork: G14 (tenant state)
Verdict: RED, as expected
```
Broke: sed -i.bak 's/^# pull late -> r2$/# pull late -> r2 groundwork/' tests/handout.sh && rm tests/handout.sh.bak (changed: tests/handout.sh). Restored with git checkout; the tree is clean and the test is green again (exit 0).

The break makes the late group pull the groundwork group again, the way `main` had it, so those sections would run in two shards.

## The local check

```
Command: bash scripts/check.sh (with shellcheck 0.11.0)
Exit: 0
Output (last line):
check: all clear
Verdict: PASS
```

## Not proven

- The shards `core`, `tenant` and `state` on macOS: a pull request runs only `members-b` there. The first push to `main` runs them (job `test-full`).
- Swift tests: no change in `mac/`, and this machine has no `swift`.

## Rollback

Revert the pull request. The CI returns to three groups. No deploy and no stored state is touched.
