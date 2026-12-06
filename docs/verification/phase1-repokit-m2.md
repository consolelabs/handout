# Proof of done: phase1-repokit-m2

Date: 2026-12-06. Branch: `chore/phase1a-repokit-m2-harness`.

Two parts in one PR. Phase 1A adopts the Repokit harness. Phase 1B adds `docs/FEATURES.md`, `docs/product/ROADMAP.md` and `docs/product/USER-JOURNEY.md`, and brings the status text up to v0.10.0. Every run below is on the combined tree unless its line says otherwise.

Phase 1A adopts the harness under the `public-app` profile and brings the repo to Level M2 enforced. One `kit.toml` replaces `.kit.toml`. `AGENTS.md` is the single instruction file, citing Repokit control IDs; the `CLAUDE.md` shim is removed and its lessons live in `.claude/memory/`. New: the harness scripts, the git hooks, `.github/workflows/repokit.yml`, the playbooks, the Cursor render, `docs/team/TEAM-WORKFLOW.md`, `docs/team/digest.md`, `docs/product/design/guideline.md`, and two Handout gates, `scripts/check-no-tenant-leak.sh` and `scripts/check-features-sync.sh`. `release.yml` gains a concurrency block, and the CI lint job runs the two gates. Home paths, an Apple Team ID and real emails are redacted from dated records, token by token. `bin/handout`, `mac/`, `site/` and every wire or on-disk format are untouched.

## Green runs

The primary check. One command, from a checkout of this repo, with or without a branch. It runs owners, the secret scan, PR shape, the leak gate, the feature registry sync, the bash 3.2 parse, shellcheck, the shard check and `swift test --package-path mac`.

Command: bash scripts/check.sh
Exit: 0
Output (trimmed; run on a detached HEAD):
owners: 18 paths, all have a row
secret-scan: 912 tracked files, no secret found
pr-shape: 0 failed
check-no-tenant-leak: PASS (912 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 87 sections, 3 shards, each section in exactly one
swift test: Executed 428 tests, with 0 failures (0 unexpected) in 7.234 (7.268) seconds
check: all clear
Verdict: PASS

An external check: the `repokit` CLI lives in another repo, so a sandbox that holds only this repo cannot run it.

External command (from a checkout of the Repokit repo at 19a58e9): go run ./cmd/repokit check --profile public-app <path to this repo>
Exit: 0
Output:
Level: M2 enforced
Controls: 32 of 32 pass (profile public-app)
S1 Design 2/2, S2 Plan 2/2, S3 Build 8/8, S4 Verify 5/5, S5 Merge 5/5, S6 CI 6/6, S7 Release 4/4
Verdict: PASS

No waiver is used. The CI-06 warning about `release.yml` that the baseline printed is gone. The baseline on `main` was `Level: M0 none`, 9 of 32.

The full suite ran on the first 1A commit (6eb67d8). Nothing it runs or reads (`bin/`, `tests/`, `README.md`, `CHANGELOG.md`, `docs/setup.md`, `docs/how-it-works.md`, SPEC-009) changes in this PR.

Command: SHARE_TEST_PORT_BASE=46100 bash tests/share.sh
Exit: 0
Output:
1970 checks, PASS
Verdict: PASS

The suite sections that read the docs, run again on the combined tree:

Command: SHARE_TEST_PORT_BASE=47100 SHARE_TEST_ONLY='docs cover every|^tenant docs|^members: phase 0' bash tests/share.sh
Exit: 0
Output (trimmed):
  ok    every handout state field name appears in docs/how-it-works.md
  ok    every tenant command, flag, and state key in the docs is in bin/share
  ok    every member verb, flag, config key and code in the docs is in bin/share, and the docs name each
  ok    mm OT-19: handout version equals the newest CHANGELOG heading
1628 checks, PASS (filtered by SHARE_TEST_ONLY: 68 sections ran, the rest skipped)
Verdict: PASS

## Negative control

Three gates, each broken once with `scripts/negctl.sh` on the combined tree: green, red, restored, green.

Command: bash scripts/negctl.sh "bash scripts/check-no-tenant-leak.sh" "printf 'see /Users/%s/notes\n' realperson >> docs/setup.md"
Exit: 1 (under the break)
Output (the planted path is masked here, so this file passes the same gate):
LEAK[user-home] docs/setup.md:450:see /Users/<planted>/notes
check-no-tenant-leak: FAILED (private tenant references detected)
Verdict: RED, as expected. One home path in one doc turns the gate red; negctl restored the file and the gate was green again (exit 0).

Command: bash scripts/negctl.sh "bash scripts/check-owners.sh" "perl -i -ne 'print unless m{scripts/negctl.sh}' docs/team/OWNERS.md"
Exit: 1 (under the break)
Output:
owners: FAIL
  no owner row: scripts/negctl.sh
Verdict: RED, as expected. Dropping one owner row fails CI-05; negctl restored the file and the check was green again (exit 0).

Command: bash scripts/negctl.sh "bash scripts/check-features-sync.sh" "perl -i -pe 's{docs/verification/live-shares.md}{docs/verification/no-such-proof.md}' docs/FEATURES.md"
Exit: 1 (under the break)
Output (row names trimmed):
features-sync: line 17: Shipped row 'Snapshot publishing (...)' cites missing Tests / Verification proof path: docs/verification/no-such-proof.md
features-sync: line 18: Shipped row 'Live dev-server shares (...)' cites missing Tests / Verification proof path: docs/verification/no-such-proof.md
features-sync: line 21: Shipped row 'Link lifecycle (...)' cites missing Tests / Verification proof path: docs/verification/no-such-proof.md
features-sync: FAILED (3 problem(s) in docs/FEATURES.md)
Verdict: RED, as expected. A Shipped row that cites a missing path fails; negctl restored the file and the check was green again (exit 0).

The PR lookup in `scripts/check.sh` on a detached HEAD, where `gh pr view` finds no branch. The same clone at 3f16c0d, whose commit body has no `no-board-row:` line, with the script from before the fix:

Command: git checkout --detach 3f16c0d && bash scripts/check.sh --fast
Exit: 1
Output:
FAIL  board (PLAN-04): a behavior path changed, _meta/BACKLOG.md did not, and the body has no issue link
pr-shape: 1 failed
check: 1 failed
Verdict: RED, as expected. With the fixed script in the same clone the PR is found by its commit sha, and the run ends `check: all clear` (exit 0).

## Not proven

- The maintainer's Apple Team ID is still the `TEAM_ID` default in `bin/release` and `mac/build.sh`. Both are one-way door paths, left alone here, and the leak gate does not match that shape.
- The `repokit.yml` jobs have not run on GitHub yet. GitHub blocks `pull_request_target` in a public repo until an Actions event policy allows it for that file; `repokit doctor --repo` checks for the policy (CI-09 is checked there too, not by `repokit check`).
- Branch protection with the `pr-shape`, `owners` and `secret-scan` checks required (MRG-05) is a repo setting, not a file, and is not set by this change.
- `scripts/pr-merge.sh` was not run: it merges, and nothing here is ready to merge.
- The live legs were not run; nothing they cover changed.
