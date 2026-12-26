# Owners

## Rule

- Every script, workflow and scheduled or deployed job has one owner.
- An owner is a person, named here by GitHub login (`@login`), so `bash scripts/check-owners.sh` can check every row (CI-05). The owner keeps it working, reviews changes to it, and retires it.
- A PR that adds a script, a workflow or a job adds its row in the same PR. The reviewer checks it.
- Claiming ownership is editing the row in a PR. No row is empty: a path with no owner is nobody's problem until it breaks.
- Every owner is `@tieubao` for now. Handing a row to a teammate is a one-line PR.

## CLI and installer

| Path | What it does | Owner |
|---|---|---|
| `bin/handout` | The CLI: setup, add, serve, access, R2, members, state, the Worker source it deploys | @tieubao |
| `bin/share` | A symlink to `bin/handout`: the `share` alias that existing installs keep calling | @tieubao |
| `bin/release` | Cut the next release: version from commit subjects, changelog, tag, tap formula, cask | @tieubao |
| `bin/changelog` | Print `CHANGELOG.md` from tag history | @tieubao |
| `install.sh` | Install dependencies and put the CLI on `PATH` (a symlink from a clone, a download over curl) | @tieubao |

## Tests

| Path | What it does | Owner |
|---|---|---|
| `tests/handout.sh` | The self-test suite: every behavior except the live Cloudflare legs, isolated by `HANDOUT_ROOT` and `HANDOUT_CONFIG_DIR` | @tieubao |
| `tests/members.sh` | The members sections, sourced by `tests/handout.sh` | @tieubao |
| `tests/worker.mjs` | Drive the real Worker against in-memory bindings | @tieubao |
| `tests/e2e.sh` | Live leg: setup, publish, fetch, remove and teardown on a real zone | @tieubao |
| `tests/e2e-r2.sh` | Live leg: the R2 backend, a publisher joining, teardown and purge | @tieubao |
| `tests/e2e-tenant.sh` | Live leg: one hostname per tenant, members, the alias fold | @tieubao |
| `tests/e2e-migrate.sh` | Live leg: `migrate`, its rollback and a full move | @tieubao |
| `tests/prod-snapshot.sh` | Read-only snapshot of a live tenant's Cloudflare and machine state before a production step | @tieubao |
| `tests/ci/shards.txt` | The CI shards: a name and a section regex per line | @tieubao |
| `tests/ci/run-shard.sh` | Run one CI shard locally | @tieubao |
| `tests/ci/run-shards.sh` | Run several CI shards at the same time on one machine | @tieubao |
| `tests/ci/shard-check.sh` | Fail when a suite section runs in no shard or in two, or the CI matrix names other shards | @tieubao |
| `tests/ci/shared-setup.sh` | Setup that sections of more than one shard read, sourced by `tests/handout.sh` | @tieubao |
| `tests/ci/shard-check-test.sh` | Negative controls for the shard check | @tieubao |
| `.github/scripts/ci-changes-test.sh` | Run the `changes` step of CI against fake diffs | @tieubao |

## Handout app

| Path | What it does | Owner |
|---|---|---|
| `mac/build.sh` | Build the universal app, assemble the bundle, sign and notarize on request | @tieubao |
| `mac/release.sh` | Sign, notarize, upload the zip to the release, bump the cask | @tieubao |
| `mac/compat-check.sh` | Decode today's CLI output with the sources of a shipped release | @tieubao |
| `mac/shots.sh` | Drive the app against a fake CLI with real clicks and save light and dark screenshots | @tieubao |
| `mac/icons.sh` | Draw the app icon from code and build `AppIcon.icns` | @tieubao |
| `mac/Tools/make-icons.swift` | The icon drawing program that `mac/icons.sh` compiles | @tieubao |
| `mac/Tests/fixtures/bin/` | The fake CLI the screenshot scripts answer from | @tieubao |
| `mac/Tests/fixtures/ax/axdrive.swift` | The Accessibility driver: real clicks and key presses | @tieubao |
| `mac/Tests/fixtures/popover/run-shots.sh` | The popover screenshot run: step files through `mac/shots.sh` | @tieubao |
| `mac/Tests/fixtures/popover/parity-sample.swift` | The color sampler for the popover design parity check | @tieubao |
| `mac/Tests/fixtures/popover/popover-b-sample.swift` | The color sampler for the popover B parity check | @tieubao |
| `mac/Tests/fixtures/settings/parity/sample.swift` | The color sampler for the Settings parity check | @tieubao |
| `mac/Tests/fixtures/popover/parity-shots.sh` | Render the popover through the app's debug hook for the design parity check | @tieubao |
| `mac/Tests/fixtures/popover/popover-b-shots.sh` | Render the popover B screens through the debug hook, light and dark | @tieubao |
| `mac/Tests/fixtures/popover/popover-b-parity.sh` | Compare the popover B screens with the design page, sampled in sRGB | @tieubao |
| `mac/Tests/fixtures/popover/status-item-check.sh` | Check the status item and its dot through the Accessibility tree | @tieubao |
| `mac/Tests/fixtures/settings/run-shots.sh` | The Settings screens screenshot run | @tieubao |
| `mac/Tests/fixtures/settings/parity/render-reference.sh` | Render the design page headless, one image per screen and appearance | @tieubao |
| `mac/Tests/fixtures/settings/parity/compare.sh` | Build side-by-side sheets of a capture and its reference | @tieubao |
| `mac/Tests/fixtures/states/states-shots.sh` | Render the state screens through the debug hook | @tieubao |

## Demo

| Path | What it does | Owner |
|---|---|---|
| `demo/render.sh` | Record a tape with vhs and build the GIF with ffmpeg | @tieubao |
| `demo/env.sh` | The hidden prelude of every tape: its own config, root, port and service label | @tieubao |
| `demo/setup.tape` | The install and setup story | @tieubao |
| `demo/use.tape` | The hand out, visit, count and take-down story | @tieubao |
| `demo/README.md` | How to re-record the demo | @tieubao |
| `demo/.gitignore` | Keeps the frames that vhs captures out of git | @tieubao |
| `demo/setup.gif` | The recorded setup story, shown in the root README | @tieubao |
| `demo/use.gif` | The recorded use story, shown in the root README | @tieubao |
| `demo/visitor.png` | What a visitor sees on a folder link | @tieubao |
| `demo/team-guide/README.md` | The sample folder the use tape hands out | @tieubao |
| `demo/team-guide/checklist.md` | A second file in the sample folder | @tieubao |
| `demo/team-guide/img/flow.svg` | The image the sample folder's README shows | @tieubao |

## Site

| Path | What it does | Owner |
|---|---|---|
| `site/index.html` | The landing page: one static file, no script, no external font | @tieubao |
| `site/check.sh` | Offline check of the page: links resolve, nothing third-party loads, no dash, no pinned domain | @tieubao |
| `site/assets/use.gif` | A copy of `demo/use.gif`, so the site folder stands alone | @tieubao |
| `site/assets/visitor.png` | A copy of `demo/visitor.png` | @tieubao |
| `site/assets/mark.svg` | A copy of `docs/brand/share-mark.svg`, the page icon and logo | @tieubao |

## Harness

The Repokit harness: the local check, the PR guards and the agent hooks. A change here is a harness change (MRG-06).

| Path | What it does | Owner |
|---|---|---|
| `scripts/check.sh` | The one local command before a push: the CI checks plus parse, lint, shards, the Swift tests and the leak gates (VER-01) | @tieubao |
| `scripts/pr-shape.sh` | Check a PR's title, body, proof and changelog shape (PLAN-04, VER-02 to VER-05, MRG-02, REL-01, BLD-02) | @tieubao |
| `scripts/pr-merge.sh` | The merge guard: refuse a draft, a red check, a conflict, an unapproved door or an unread harness change (MRG-03, MRG-04, MRG-06) | @tieubao |
| `scripts/negctl.sh` | Run a negative control (green, break, red, restore, green) and print the proof block (VER-03) | @tieubao |
| `scripts/negative-control.sh` | Run a negative control and print the proof block; `negctl.sh` calls it (VER-03) | @tieubao |
| `scripts/proof-index.sh` | Build an index of the proof files | @tieubao |
| `scripts/doc-gate.sh` | Run the doc freshness check when a trusted repokit is on PATH | @tieubao |
| `scripts/secret-scan.sh` | Grep tracked files for secret values (BLD-06) | @tieubao |
| `scripts/check-owners.sh` | Fail when a script or workflow has no row on this page (CI-05) | @tieubao |
| `scripts/check-features-sync.sh` | Fail when `docs/FEATURES.md` is missing, malformed, or cites a missing path on a Shipped row | @tieubao |
| `scripts/check-no-tenant-leak.sh` | Fail when a tracked file holds a home path, a personal email, an Apple Team ID or a tailnet IP | @tieubao |
| `scripts/check-no-private-data.sh` | The same scan under its new name; `check-no-tenant-leak.sh` calls it (BLD-06) | @tieubao |
| `scripts/doctor.sh` | Check git, bash and gh on this machine, and turn the git hooks on with `--fix` (BLD-07) | @tieubao |
| `scripts/agent-guard.sh` | Claude Code hook: block a commit or push on main and a bare `gh pr merge` (BLD-03) | @tieubao |
| `scripts/agent-lessons.sh` | Print `.claude/memory/MEMORY.md` at session start (BLD-04) | @tieubao |
| `scripts/release-notes.sh` | Turn tagged changelog lines into release notes (REL-02) | @tieubao |
| `scripts/team-digest.sh` | Print what merged, what is open and who works on what (OPS-01) | @tieubao |
| `.githooks/pre-commit` | Refuse a commit on the default branch (BLD-07) | @tieubao |
| `.githooks/pre-push` | Run `scripts/check.sh` before a push leaves the machine (BLD-07) | @tieubao |

## Workflows and jobs

The workflows run on GitHub-hosted runners: the repo is public, and a fork PR must never reach owned hardware.

| Path | What it does | Owner |
|---|---|---|
| `.github/workflows/ci.yml` | CI on each pull request and each push to `main`. Jobs: `changes` (every run), `lint` (every run), `test` and `test-macos` (a PR that can affect the CLI), `tested`, `test-full` and `test-full-macos` (a push to `main`), `mac` (a diff that touches `mac/`) | @tieubao |
| `.github/workflows/repokit.yml` | The Repokit checks on every PR, under `pull_request_target` with no PR code on the runner. Job `pr-checks`, plus a `pr-shape` job that fails unless it passed: PR shape, owners, secret scan and tenant-leak gate (CI-01, CI-05, BLD-06) | @tieubao |
| `.github/workflows/repokit-docs.yml` | Weekly and on issue close: sync roadmap rows and open the `chore/doc-sync` PR | @tieubao |
| `.github/workflows/release.yml` | A pushed `v*` tag publishes the GitHub release with generated notes | @tieubao |

| Name | Where it runs | Trigger | Owner |
|---|---|---|---|
| Homebrew formula and cask | The `consolelabs/homebrew-tap` tap, bumped by `bin/release` and `mac/release.sh` | Each release | @tieubao |
