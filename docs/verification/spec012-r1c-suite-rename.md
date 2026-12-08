# Proof of done: spec012-r1c-suite-rename

Date: 2026-12-08
Branch: refactor/rename-test-suite-handout
Spec: docs/specs/SPEC-012-handout-state-rename.md
Notes: docs/implementation-notes/spec012-r1c-suite-rename.md

This PR renames the test suite from `tests/share.sh` to `tests/handout.sh` and moves its own variables to `HANDOUT_*`. Places that must keep share-era names (the keep zones of SPEC-012) keep them, and their inline overrides set both names. The CI shard files, `scripts/check.sh`, the PR template, the live-leg scripts and the live docs follow. `bin/handout` is not touched: its blob is identical to `origin/main`, so the Worker source it embeds is byte-identical (HR-02). All runs below use a scratch `HOME` and port bases from 19600, or the three CI shards, never the live install.

## Green run

```
Command: HANDOUT_TEST_PORT_BASE=19600 HANDOUT_TEST_ONLY='tenant docs|TASK-015' bash tests/handout.sh
Exit: 0
Output:
607 checks, PASS (filtered by HANDOUT_TEST_ONLY: 26 sections ran, the rest skipped)
Verdict: PASS
```

```
Command: bash scripts/check.sh --shards --fast
Exit: 1 (the one failing step is pr-shape, which asks for this proof file and the PR body lines; all three shards pass)
Output:
shard-check: 102 sections, 3 shards, each section in exactly one
  ok    shard chain (port base 46100, 1089s)
  ok    shard members-a (port base 46200, 522s)
  ok    shard members-b (port base 46300, 304s)
shards: 1089s wall clock, 3 shards, 0 failed
Verdict: PASS
```

With the proof file in place, the whole harness run is green, Swift tests included:

```
Command: bash scripts/check.sh
Exit: 0
Output:
pr-shape: 0 failed
check-no-tenant-leak: PASS (1002 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
swift test: Executed 470 tests, with 0 failures (0 unexpected) in 10.362 (10.394) seconds
check: all clear
Verdict: PASS
```

The first run of this command found a real bug in this branch: the quoting of the old-binary compat env block was broken, and `shellcheck -S warning` flagged it (SC2206). The fix is the commit `fix(tests): quote the compat env block in the handout suite`. The first run also showed the three shards cut off at a 10 minute limit of the runner, not by a failure; the rerun above had no limit.

```
Command: HANDOUT_TEST_PORT_BASE=19600 HANDOUT_TEST_ONLY='^(names:|profiles|process leaks)' /bin/bash tests/handout.sh
Exit: 0
Output:
GNU bash, version 3.2.57(1)-release (arm64-apple-darwin26)
855 checks, PASS (filtered by HANDOUT_TEST_ONLY: 31 sections ran, the rest skipped)
Verdict: PASS
```

The old knob names still open the suite. `SHARE_TEST_ONLY` and `SHARE_TEST_PORT_BASE` reach the filter through the opening compatibility loop (the summary line names `HANDOUT_TEST_ONLY`, so the loop copied the value):

```
Command: SHARE_TEST_PORT_BASE=19700 SHARE_TEST_ONLY='^names:' /bin/bash tests/handout.sh
Exit: 0
Output:
261 checks, PASS (filtered by HANDOUT_TEST_ONLY: 5 sections ran, the rest skipped)
Verdict: PASS
```

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
== build HandoutBarCore at v0.10.0
== decode 10 fixtures with the v0.10.0 decoder
(10 lines, each starting "ok", one per fixture; profile counts 1 or 3)
Verdict: PASS
```

```
Command: bash .github/scripts/ci-changes-test.sh .github/workflows/ci.yml
Exit: 0
Output:
(every case printed "ok"; 0 lines contain FAIL)
Verdict: PASS
```

```
Command: go run ./cmd/repokit check --profile public-app <this worktree>   (run from a repokit checkout)
Exit: 0
Output:
Level: M2 enforced
Controls: 32 of 32 pass (profile public-app)
S1 Design 2/2, S2 Plan 2/2, S3 Build 8/8, S4 Verify 5/5, S5 Merge 5/5, S6 CI 6/6, S7 Release 4/4
Next: nothing to do
Verdict: PASS
```

One soft warn is printed and is not new: `AGENTS.md` is over its soft size limit (17383 bytes now, 17321 on `main`).

Leak count after the runs (processes whose config or script path is under a scratch `HOME` or the shard temp trees): 0 `handout serve` and 0 `caddy`. The real install runs its own caddy under the real home and was not touched.

Worker source check (HR-02):

```
Command: git diff origin/main --quiet -- bin/handout; test "$(git rev-parse HEAD:bin/handout)" = "$(git rev-parse origin/main:bin/handout)"
Exit: 0
Output:
(no diff; both blobs are the same object, so the embedded Worker JS has the same SHA256, first 12 hex 5d4d67e7c128)
Verdict: PASS
```

## Negative control

Each control breaks one thing the change adds, runs the check that must catch it, restores with `git checkout`, and runs the check again. The tree was committed first.

### Control 1: a live doc row points back at the old suite name

Broken: line 17 of `docs/FEATURES.md` cites `tests/share.sh` instead of `tests/handout.sh`.

```
Command: bash scripts/check-features-sync.sh
Exit: 0   (before the break)
Output:
features-sync: PASS (37 rows, 36 shipped)
Verdict: PASS

Command: sed -i '' '17s#tests/handout\.sh#tests/share.sh#' docs/FEATURES.md; bash scripts/check-features-sync.sh
Exit: 1
Output:
features-sync: line 17: Shipped row 'Snapshot publishing ...' cites missing Tests / Verification proof path: tests/share.sh
features-sync: FAILED (1 problem(s) in docs/FEATURES.md)
Verdict: RED, as expected

Command: git checkout -- docs/FEATURES.md; bash scripts/check-features-sync.sh
Exit: 0
Output:
features-sync: PASS (37 rows, 36 shipped)
Verdict: PASS
```

This proves the registry check follows the rename: a row that still names the old suite file fails.

### Control 2: the shard check reads the old suite file

Broken: lines 7, 18 and 22 of `tests/ci/shard-check.sh` read `tests/share.sh` again.

```
Command: bash tests/ci/shard-check.sh
Exit: 0   (before the break)
Output:
shard-check: 102 sections, 3 shards, each section in exactly one
Verdict: PASS

Command: sed -i '' '7s#tests/handout\.sh#tests/share.sh#;18s#tests/handout\.sh#tests/share.sh#;22s#tests/handout\.sh#tests/share.sh#' tests/ci/shard-check.sh; bash tests/ci/shard-check.sh
Exit: 1
Output:
grep: <repo>/tests/share.sh: No such file or directory   (3 lines)
Verdict: RED, as expected

Command: git checkout -- tests/ci/shard-check.sh; bash tests/ci/shard-check.sh
Exit: 0
Output:
shard-check: 102 sections, 3 shards, each section in exactly one
Verdict: PASS
```

This proves the shard gate only passes when it reads the renamed suite, so a half rename cannot join the shards.

### Control 3 (found by accident): a broken quote in the suite

The first `scripts/check.sh` run went red on `shellcheck: findings at severity warning` for `tests/handout.sh` line 2988 (SC2206), a quote error in the compat env block that the rename had introduced. It was fixed in a separate commit and the run above is green. This shows the lint gate catches a broken edit to the renamed suite.

## Not proven

- The live legs (`tests/e2e.sh`, `e2e-r2.sh`, `e2e-tenant.sh`, `e2e-migrate.sh`) were parsed under `/bin/bash` 3.2 and linted with `shellcheck`, not run: they need a Cloudflare zone and token.
- `ci-changes-test.sh` always exits 0 by design and is not wired into CI. A broken path shows as a `FAIL` line, and only the printed lines were checked.
- `docs/setup.md` and `docs/how-it-works.md` still show share-era paths and labels in their tables, with one note on top. A full rewrite is not in this PR.
- The 47 UML PNGs are not regenerated. The text sources say Handout Bar.

## Rollback

Revert the squash commit of this PR. Nothing outside the repo changes: no deployed Worker, no on-disk format, no Keychain item, no service label and no live install is touched. `bin/handout` is not in the diff, so a revert restores only the old suite name, the old variable names in the tests and scripts, and the old doc text.
