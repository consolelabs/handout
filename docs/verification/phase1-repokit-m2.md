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

## External and CI-only records (not re-run in tagless single-repo sandbox)

These are records of past runs and CI evidence. They are not commands to re-run in a sandbox: each one needs the full git history and tags, another repo, or an older commit.

| Record | Where it ran | Result | Why a sandbox cannot re-run it |
|---|---|---|---|
| The bash suite, in shards | GitHub CI on PR #97 at 0077877, [run 47678323843](https://github.com/consolelabs/handout/actions/runs/47678323843) | 6 of 6 jobs that ran tests or lint passed: `lint`, `test (chain)`, `test (members-a)`, `test (members-b)`, `test-macos`, `mac` | The suite reads the v0.5.1 script from its git tag. In a shallow clone with no tags, 2 checks fail for that reason |
| The bash suite, whole (`tests/share.sh`) | By hand at 6eb67d8, the first harness commit | 1970 checks, PASS | Same, and it takes about 25 minutes |
| The suite sections that read the docs | By hand on the combined tree | 1628 checks, PASS (68 sections) | Same |
| `repokit check --profile public-app` | By hand, with the CLI from the Repokit repo at 19a58e9 | Level M2 enforced, 32 of 32, no waivers. `main` was M0, 9 of 32 | The CLI lives in another repo |
| `scripts/check.sh` from before the detached-HEAD fix | By hand, in a detached clone at 3f16c0d | Red on PLAN-04, as expected. The fixed script in the same clone: all clear | A shallow clone does not hold that commit |

Nothing the suite runs or reads (`bin/`, `tests/`, `README.md`, `CHANGELOG.md`, `docs/setup.md`, `docs/how-it-works.md`, SPEC-009) changes in this PR.

## Not proven

- The maintainer's Apple Team ID is still the `TEAM_ID` default in `bin/release` and `mac/build.sh`. Both are one-way door paths, left alone here, and the leak gate does not match that shape.
- The `repokit.yml` jobs have not run on GitHub yet. GitHub blocks `pull_request_target` in a public repo until an Actions event policy allows it for that file; `repokit doctor --repo` checks for the policy (CI-09 is checked there too, not by `repokit check`).
- Branch protection with the `pr-shape`, `owners` and `secret-scan` checks required (MRG-05) is a repo setting, not a file, and is not set by this change.
- `scripts/pr-merge.sh` was not run: it merges, and nothing here is ready to merge.
- The live legs were not run; nothing they cover changed.
