# AGENTS.md

This file is the one home of the rules for Handout (BLD-01): the CLI, the Worker it deploys and the Handout Bar menu bar app. It is for maintainers, teammates, outside contributors and their coding agents. It is the single instruction file: there is no `CLAUDE.md` shim, so do not add one back. Everything you need is here and in the files it names. No plugin or extra tool is required: a shell with `git` and `gh` is enough.

Each rule cites a Repokit control ID (for example VER-02). The ID is the contract: the text of a rule lives once, in the Repokit registry, and this file says how this repo applies it. Do not restate a rule in another document; cite its ID. The reasons behind the rules are in `docs/team/TEAM-WORKFLOW.md`. How to start as an outside contributor is in `CONTRIBUTING.md` (BLD-09), and the terms your change lands under are in `LICENSE` (REL-05). Start reading the docs at `docs/README.md` and `docs/team/HANDOVER.md`.

## Commands

Run `bash scripts/check.sh` before every push (VER-01). It runs the same checks CI runs: the Repokit checks, the bash 3.2 parse, shellcheck, the shard check, the leak and feature gates and the Swift tests. `--fast` skips the Swift tests; `--suite` adds the bash suite. A missing `shellcheck` or `swift` is skipped with a note, and CI runs it.

| Area | Run | When |
|---|---|---|
| Local check | `bash scripts/check.sh` | before every push |
| Parse | `/bin/bash -n bin/handout && /bin/bash -n install.sh` | any change to either (the macOS system bash 3.2 is the floor) |
| Lint | `shellcheck bin/handout install.sh` | any change to either |
| Suite | `bash tests/handout.sh`; `HANDOUT_TEST_ONLY='<regex>'` while iterating | any CLI change, and any change to a doc the suite greps |
| Shards | `bash tests/ci/shard-check.sh` | a new or renamed suite section; it must join exactly one shard |
| Handout Bar | `swift test --package-path mac` | any change in `mac/` or in the JSON the CLI prints |
| App compat | `bash mac/compat-check.sh <last tag>` | a change to `state` or `profiles --json` |
| Tenant leak check | `bash scripts/check-no-tenant-leak.sh` | before every push |
| Feature registry | `bash scripts/check-features-sync.sh` | before every push, and with any change to `docs/FEATURES.md` |
| Live legs | `tests/e2e.sh`, `e2e-r2.sh`, `e2e-tenant.sh`, `e2e-migrate.sh` | by hand, before a release that touches the area; they need a Cloudflare zone and token |

- The suite is isolated and needs no account. It starts a server on a spare port (`HANDOUT_TEST_PORT_BASE`): run two at once only with two different bases.
- `bin/handout` must parse under macOS `/bin/bash` 3.2 as well as brew bash. The traps that already bit, bash 3.2 and process lifecycle, are in `.claude/memory/MEMORY.md`. Read them before you edit `bin/handout`.
- Test tiers: `docs/team/testing.md`. How to write a proof: `docs/verification/README.md`.

On a new machine, run `bash scripts/doctor.sh --fix` once (BLD-07). It checks git, bash and gh, and turns on the git hooks below.

## Work queue

- Work comes from GitHub issues. An issue is one unit of work for one agent run, made with the Task form (`.github/ISSUE_TEMPLATE/task.yml`): Goal, Done when (one check you can run), Scope, optional Notes (PLAN-01). List yours: `gh issue list --assignee @me --label ready --state open`.
- Labels: `ready` (Goal and Done when are set, an agent may take it), `one-way-door` (a second person says yes before merge), `blocked` (waits on something named in the body).
- A teammate claims an issue by assigning themselves before they build. An outside contributor says so in a comment, and a maintainer assigns it. An assigned issue with no linked PR after 7 days goes back to unassigned; anyone may release it.
- A PR links the work it does (PLAN-04): a `Closes #<n>` line in the body, or one body line `no-board-row: <reason, 10+ characters>` for a typo or a tooling fix.
- Larger work starts as a spec in `docs/specs/` and, when it decides something lasting, a record in `docs/decisions/`. Write a spec only when it hits a gate; otherwise write docs.

## Branches and commits

- Never commit on `main` and never push to it (BLD-03). Work on a branch named `<type>/<short-slug>` (`feat`, `fix`, `refactor`, `docs`, `test`, `chore`, two to five kebab-case words), in your fork or in this repo, and open a PR. The Claude Code hook in `.claude/settings.json` (`scripts/agent-guard.sh`) blocks a commit on main, a push to main and a bare `gh pr merge`, and prints the fix.
- One worktree per branch under `.claude/worktrees/<name>`. Do not switch branches in the main checkout.
- Git hooks bind every agent and every person, not only Claude Code (BLD-07). `.githooks/pre-commit` refuses a commit on the default branch and prints the fix. `.githooks/pre-push` runs `scripts/check.sh`. `bash scripts/doctor.sh --fix` turns them on, once per clone. CI stays the wall, because a clone can skip hooks.
- The PR title is a conventional commit: `type(scope): subject`, 72 characters or less (MRG-02). A squash merge makes it the commit subject on main, and `bin/release` reads the subjects to pick the version and write the changelog.
- Commits carry no co-author trailer and no "Generated with" line, whatever tool wrote them. The author is the operator.
- No em dash and no en dash in any file: code, comments or docs. Use a comma, a colon, parentheses or a new sentence.
- `docs/team/TEAM-WORKFLOW.md` cites the same rule IDs as this file. `pr-shape` fails a PR that changes either file when the two sets differ (BLD-02).
- No secret value in any tracked file (BLD-06). The `secret-scan` job runs `bash scripts/secret-scan.sh`, a grep scanner that needs nothing installed. A false positive gets `secret-scan: allow <reason>` on its line.

## Proof

- A change to any file that is not documentation adds `docs/verification/<slug>.md`, one file per PR (VER-02). It is shaped like the files there: a title `# Proof of done: <slug>`, the date and branch, a green run (`Command:`, `Exit:`, `Output:` with the trimmed output, `Verdict: PASS`) and a `## Negative control` section. How to write one: `docs/verification/README.md`.
- The negative control breaks the change on purpose, shows the check go red, restores, and shows green again. Its block ends `Verdict: RED, as expected`, with a line on why it proves the check (VER-03). Commit first, so the restore is clean. `bash scripts/negctl.sh "<test command>" "<command that breaks one thing>"` runs the steps and prints the block.
- A change with no behavior effect (a comment, a rename, docs) puts `no-proof: <reason, 10+ characters>` in the PR body instead. A `no-proof:` line with a shorter reason fails the PR (VER-05).
- Evidence stays in the PR: screens and other files go under `docs/verification/<slug>/` and are linked from the PR by the head commit sha. Never push to a branch made to hold evidence: a link into an evidence branch (`pr-evidence`, `evidence/...`) fails the PR (VER-04).
- `docs/verification/README.md` is the marker that turns the proof gate on. It is never a proof.

## What a PR carries

- The PR template (`.github/pull_request_template.md`) has four sections: What, Demo, Proof, Bookkeeping (MRG-01). Fill each one.
- `Closes #<n>` in the body, or a `no-board-row:` line saying why there is no issue (PLAN-04).
- Tests for the change, and the docs it makes wrong, fixed in the same PR. The suite fails when a documented flag, verb or `state` key goes missing.
- A proof file for a behavior change (see Proof), or a `no-proof:` line.
- Optional marker lines in the body, each with a reason of 10+ characters: `no-board-row:`, `no-proof:`, `no-changelog:`.
- No `CHANGELOG.md` edit: `bin/changelog` generates the whole file at release from the commit subjects, so the PR title is the changelog line. For that reason `product_paths` in `kit.toml` `[repo]` is empty, and the tagged-line check of `pr-shape` stays off (REL-01). `scripts/release-notes.sh` turns a tagged changelog section (`- app: what changed`) into release notes (REL-02). The generated changelog has no tagged sections, so today the GitHub release carries GitHub's generated notes and the script is unused until the changelog takes tags.

## Merge

- Merge with `bash scripts/pr-merge.sh <number>`, never a bare `gh pr merge` (MRG-03). It refuses a draft, a red or pending check and a conflict, then squash merges. Add `--wait` to wait for pending checks first.
- A maintainer is a login in `maintainers` in `kit.toml` `[repo]`. An outside contributor's PR merges only after a maintainer has reviewed and approved it. Reversible work from a maintainer or a teammate merges when the checks pass, with no approval.
- The default branch is protected, with the `pr-shape`, `owners` and `secret-scan` checks required (MRG-05). With two or more maintainers, the protection also asks for one approving review.
- A PR that changes `scripts/`, `.github/`, `.githooks/`, `.claude/` or `kit.toml` changes the harness itself, so it is a one-way door (MRG-06). `pr-merge.sh` refuses it until a person who read the diff passes `--allow-harness-change=<head sha>`. A sole maintainer needs it too: it pins the merge to the head that was read.
- Never push to `main`, never force-push, never rewrite history. `bin/release` is the one script that pushes to `main`, and only a maintainer runs it.
- Fix CI by pushing to the branch, never by moving the repo to a self-hosted runner: the repo is public, and a fork's PR would run its code there (CI-09).

### One-way doors

A door is hard to undo after it ships. Get a second person's yes, recorded in the PR, before you change one: the line `One-way door: <door>. Second yes: #<github-login>` in the PR body, and that person approves the PR. The author cannot be the second yes. Unsure? Treat it as a door, and add the `one-way-door` label.

`pr-merge.sh` reads `door_paths` from `kit.toml` `[repo]` on the base branch and refuses a PR that changes one of them until that line and that approval are there (MRG-04). A repo that lists exactly one login in `maintainers` has a sole maintainer: the guard then takes the maintainer's own merge as the yes, and the mode comes from that file, never from whose `gh` token runs the merge. This repo lists one maintainer today, so the guard is in sole-maintainer mode. The Second yes column below is still the team rule: a teammate who changes a door asks that person first. A harness PR still needs the head sha (MRG-06).

| Door | Paths | Second yes |
|---|---|---|
| A name kept from the share era: `~/share`, `~/.config/share`, a `SHARE_*` variable (each mirrored by a `HANDOUT_*` name that wins), a Keychain item `share-tunnel*` or `share-api*`, a service label `foundation.d.share*` (the app's bundle id too), a Worker, tunnel or Access app name, the `share.json` marker, an `X-Share-*` header, `share-invite-id:`, a refusal code (list: `docs/team/development.md`) | `bin/handout`, `mac/Info.plist` | Owner |
| A wire or on-disk format a deployed Worker or an older CLI reads: record `v`, `state` `schema`, `codes_v`, the bucket marker, `min_cli`, the sealed invite | `bin/handout` (the Worker source is inside it) | Any teammate |
| Money and pricing: prices, tiers, billing, the licence | `docs/product/DIRECTION.md`, `LICENSE` | Owner |
| Brand and naming: the product name, the mark, the domain | `docs/brand/` | Owner |
| Secrets and access: tokens, the signing identity, who can release or push to the tap | `mac/build.sh`, `mac/release.sh` | Owner |
| Production data deletion: a change to `teardown --purge`, `member purge` or `migrate` | `bin/handout` | Any teammate |
| Cutting a release | `bin/release` | Maintainer |

## CI

- Every PR runs the `pr-shape`, `owners` and `secret-scan` jobs (CI-01, CI-05, BLD-06), defined in `.github/workflows/repokit.yml`. It runs on `pull_request_target`, so a fork PR is checked by the base branch's scripts and its own code never runs. GitHub blocks `pull_request_target` in a public repo until an Actions event policy allows it for that file: `repokit doctor --repo` checks for the policy and prints the command that adds it.
- `.github/workflows/ci.yml` runs on `pull_request` and on a push to `main`: lint (shellcheck, the shard check, the leak gate, the feature registry), the bash suite as shards on Ubuntu, a bash 3.2 parse and one shard on macOS, and `swift test` for Handout Bar (CI-03, CI-10). It runs only what the diff can affect (CI-07), and a new push cancels the PR run it replaces (CI-06). The live legs never run in CI: you run them.
- The jobs run on GitHub-hosted runners, never on a self-hosted one: a fork PR must never reach owned hardware (CI-09).
- Every script and workflow has an owner row in `docs/team/OWNERS.md` (CI-05). A PR that adds one adds its row in the same PR. `bash scripts/check-owners.sh` checks it.

## Design and release

- `docs/SYSTEM-DESIGN.md` holds the system design (DSN-01).
- Handout Bar is SwiftUI and AppKit, so the repo has UI code and `docs/product/design/guideline.md` is the design guideline (DSN-02). The design pages and the parity checks it cites live in `docs/design/`.
- `docs/team/release.md` names the release channel (REL-04). `docs/team/digest.md` says when `bash scripts/team-digest.sh` runs, the digest that replaces the stand-up (OPS-01).

## Docs layout

- Docs sit in `docs/` grouped by reader: `team/` (how we work), `product/` (what the product is), `brand/` and `design/`.
- `how-it-works.md`, `setup.md`, `SYSTEM-DESIGN.md` and `QUALITY.md` stay at the top of `docs/`: the suite and the specs cite them. `docs/FEATURES.md` is the feature registry; `bash scripts/check-features-sync.sh` keeps it true to the code.
- `decisions/`, `specs/`, `implementation-notes/`, `verification/`, `retro/`, `research/` and `briefs/` hold dated records. Add to them; never rewrite them. They keep the name `share`, because that was the product name when they were written.
- A new doc goes in `team/` if it tells people how to work, and in `product/` if it says what the product is or does. Update the index in `docs/README.md` when you add one.

## Playbooks and lessons

- Claude Code loads the skills in `.claude/skills/` as project skills (BLD-05). Any other agent reads each `SKILL.md` as a plain step list.
  - `ship-pr`: an issue to a merged PR.
  - `ui-change`: a change to what Handout Bar or the landing page shows.
  - `write-proof`: a proof file with a negative control.
  - `repokit-adopt`: set up this harness in a repo and open the PR.
  - `repokit-check`: run `repokit check` and explain each missing rule ID.
- Cursor reads `.cursor/rules/repokit.mdc`, which Repokit renders from this file (BLD-08). Edit this file only. When it changes, run `repokit init`: it renders a stale `.mdc` again, since the file is generated.
- `.claude/memory/MEMORY.md` lists what past work already paid for, one line each. Claude Code prints it at session start through the hook in `.claude/settings.json` (BLD-04). Other agents run `bash scripts/agent-lessons.sh`. Add a lesson when your PR paid for one.

## Devkit operating layer

This repo is adopted into `dwarves-kit` (`devkit`). Every rule in this file stays binding and wins where the two differ.

- **Config:** `kit.toml` is the one config file. `[repo]` holds the Repokit settings (profile, maintainers, door and product paths, runner labels). `[dev.*]` holds the devkit settings: `[dev.gate]` turns on `proof_of_done` and `lane_gates`, `[dev.adopt] agents_only = true` keeps this file as the single instruction file, and `[dev.merge] command = "bash scripts/pr-merge.sh"` routes kit-driven merges through the guard. devkit inherits `[repo].door_paths` into its hard-path floor, so list each door there only, never again under `[dev.lanes]`.
- **Lane classification:** before touching code, classify the task with `bash ~/.claude/dwarves-kit/bin/classify lane classify "<task>"`. `WORKFLOW.md` points at the lane x phase matrix. A change to auth, secrets, CI, `kit.toml` or a door path (the door table above) takes the full lane.
- **Gate ledger:** record the lane's required phase gates with `~/.claude/dwarves-kit/bin/gate ledger` before pushing; `ship-gate` checks them on push.
- **Proof-of-done:** `docs/verification/README.md` opts this repo into both `pr-shape`'s proof check and devkit's proof-of-done gate.

## Never

- Never commit secrets, keys or tokens, and never touch access. Stop and ask a maintainer.
- Never touch a live profile to test a change. Isolate the run: use the suite, which isolates itself, or throwaway `HANDOUT_ROOT`, `HANDOUT_CONFIG_DIR`, `HANDOUT_PORT` and `HANDOUT_SERVICE_LABEL`, or a named `--profile` of your own.
- Never write a real hostname, email, person, home path, Apple Team ID or tailnet IP into a doc, a test or a comment. Use `s.example.com` and `a@example.com`. `bash scripts/check-no-tenant-leak.sh` checks it.
- Rename nothing in the kept-names door without that door's second yes.
- No Mermaid blocks in docs: draw diagrams in ASCII.
- Never add a step to `.github/workflows/repokit.yml` that runs a file from the PR head.

<!-- kit:adopt -->
## Operating layer (dwarves-kit)

Before touching code, classify the lane: `bash ~/.claude/dwarves-kit/bin/classify lane classify "<task>"`.
A full-lane change records its gates via `~/.claude/dwarves-kit/bin/gate ledger` or the ship-gate blocks the push.
<!-- /kit:adopt -->
