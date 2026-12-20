# AGENTS.md

Single home of rules for Handout (BLD-01): the CLI, its Worker and the Handout Bar app. No `CLAUDE.md` shim. Why: `docs/team/TEAM-WORKFLOW.md`. Start: `CONTRIBUTING.md` (BLD-09). Terms: `LICENSE` (REL-05). Docs: `docs/README.md`, `docs/team/HANDOVER.md`.

## Commands

Run `bash scripts/check.sh` before every push (VER-01); `--fast` (or `--static`, the pre-push hook) skips Swift, `--suite` adds the bash suite, `--shards` the 3 CI shards in parallel. A missing `shellcheck` or `swift` is skipped; CI runs it. Once per clone: `bash scripts/doctor.sh --fix` turns on the git hooks (BLD-07), and `brew install consolelabs/tap/repokit && repokit sync` adds the skills and command guard, which are not in git. Without repokit, these rules and `scripts/check.sh` still apply.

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

- The suite needs no account and starts a server on a spare port (`HANDOUT_TEST_PORT_BASE`): run two at once only with different bases.
- `bin/handout` must parse under macOS bash 3.2. Read `docs/team/lessons/README.md` before you edit it. Test tiers: `docs/team/testing.md`.

## Work queue

- Work comes from issues made with the Task form (PLAN-01): Goal, Done when (one check you can run), Scope. One issue is one agent run. List yours: `gh issue list --assignee @me --label ready --state open`.
- Labels: `ready` (an agent may take it), `one-way-door` (a second person says yes before merge), `blocked` (waits on something named in the body).
- A teammate claims an issue by assigning themselves before they build. An outside contributor says so in a comment, and a maintainer assigns it. An assigned issue with no linked PR after 7 days goes back to unassigned; anyone may release it.
- A PR links its work (PLAN-04): `Closes #<n>`, or `no-board-row: <reason, 10+ characters>` for a typo or tooling fix.
- Larger work starts as a spec in `docs/specs/`, plus a record in `docs/decisions/` when it decides something lasting. Write a spec only when it hits a gate.

## Branches and commits

- Never commit on or push to `main` (BLD-03). Branch `<type>/<short-slug>` (`feat`, `fix`, `refactor`, `docs`, `test`, `chore`; two to five kebab-case words), then open a PR. `scripts/agent-guard.sh` blocks a commit or push on main and a bare `gh pr merge`.
- One worktree per branch under `.claude/worktrees/<name>`. Do not switch branches in the main checkout.
- `.githooks/` bind every agent and person (BLD-07): no commit on the default branch, `scripts/check.sh` before a push. CI stays the wall.
- PR title: conventional commit `type(scope): subject`, 72 characters or less (MRG-02). A squash merge makes it the commit subject; `bin/release` reads the subjects for the version and changelog.
- Commits carry no co-author trailer and no "Generated with" line, whatever tool wrote them. The author is the operator.
- No em dash and no en dash in any file. Use a comma, a colon, parentheses or a new sentence.
- `docs/team/TEAM-WORKFLOW.md` cites the same rule IDs as this file; `pr-shape` fails a PR that changes either when the sets differ (BLD-02).
- No secret value in any tracked file (BLD-06; `bash scripts/secret-scan.sh`). A false positive gets `secret-scan: allow <reason>` on its line.

## Proof

- A change to any non-doc file adds `docs/verification/<slug>.md`, one per PR (VER-02): green run (`Command:`, `Exit:`, `Output:`, `Verdict: PASS`) and a `## Negative control` that breaks the change, shows red, restores, shows green, ending `Verdict: RED, as expected` (VER-03). Commit first, then `bash scripts/negctl.sh "<test command>" "<break command>"`. Shape: `docs/verification/README.md` (the marker that turns the gate on, never a proof).
- No behavior effect (comment, rename, docs): `no-proof: <reason, 10+ characters>` in the PR body (VER-05).
- Evidence stays in the PR, under `docs/verification/<slug>/`, linked by head sha. A link into an evidence branch (`pr-evidence`, `evidence/...`) fails (VER-04).

## What a PR carries

- PR template sections: What, Demo, Proof, Bookkeeping (MRG-01). Marker lines carry a reason of 10+ characters: `no-board-row:`, `no-proof:`, `no-changelog:`.
- Tests for the change, and the docs it makes wrong, fixed in the same PR. The suite fails when a documented flag, verb or `state` key goes missing.
- No `CHANGELOG.md` edit: `bin/changelog` generates it at release from the commit subjects, so the PR title is the changelog line. `product_paths` in `kit.toml` is empty for that reason and the tagged-line check stays off (REL-01). `scripts/release-notes.sh` (REL-02) is unused until the changelog takes tags; the release carries GitHub's generated notes.

## Merge

- Merge with `bash scripts/pr-merge.sh [--wait] <number>`, never a bare `gh pr merge` (MRG-03). It refuses a draft, a red or pending check and a conflict, then squash merges.
- A maintainer is a login in `maintainers` in `kit.toml` `[repo]`. An outside PR merges only after a maintainer's approval; reversible work from a maintainer or teammate merges when checks pass.
- The default branch requires the `pr-shape` job (MRG-05), plus one approving review with two or more maintainers.
- A PR that changes `scripts/`, `.github/`, `.githooks/`, `.claude/` or `kit.toml` is a harness change, a one-way door (MRG-06): `pr-merge.sh` refuses it until a person who read the diff passes `--allow-harness-change=<head sha>`, a sole maintainer too.
- Never push to `main`, force-push or rewrite history. Only a maintainer runs `bin/release`, the one script that pushes to `main`.
- Fix CI by pushing to the branch, never by a self-hosted runner: a fork's PR would run its code there (CI-09).

### One-way doors

A door is hard to undo after it ships. Before changing one, get a second person's yes: PR body line `One-way door: <door>. Second yes: #<github-login>` and that person's approval; the author cannot be the second yes. Unsure? Treat it as a door and add the `one-way-door` label.

`pr-merge.sh` reads `door_paths` from `kit.toml` `[repo]` on the base branch and refuses a PR that changes one without that line and approval (MRG-04). With exactly one login in `maintainers` (this repo today) the maintainer's own merge is the yes, read from that file, never from whose `gh` token runs the merge. The column below stays the team rule: a teammate who changes a door asks that person first. A harness PR still needs the head sha (MRG-06).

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

- Every PR runs the `pr-checks` job (CI-01), and a `pr-shape` job that fails unless it passed, from `.github/workflows/repokit.yml`: PR shape, owners (CI-05), secret scan and tenant-leak gate (BLD-06). It runs on `pull_request_target`: a fork PR is checked by the base branch's scripts and its code never runs. A public repo needs an Actions event policy for that file; `repokit doctor --repo` checks and prints the fix.
- `.github/workflows/ci.yml` (pull_request, push to `main`): lint, the bash suite as shards on Ubuntu, a bash 3.2 parse and one shard on macOS, `swift test` for Handout Bar (CI-03, CI-10). It runs only what the diff can affect (CI-07) and a new push cancels the old run (CI-06). Live legs never run in CI.
- GitHub-hosted runners only: a fork PR must never reach owned hardware (CI-09).
- Every script and workflow has an owner row in `docs/team/OWNERS.md`, added in the same PR (CI-05; `bash scripts/check-owners.sh`).

## Design and release

- `docs/SYSTEM-DESIGN.md` is the system design (DSN-01).
- Handout Bar is SwiftUI and AppKit, so `docs/product/design/guideline.md` is the design guideline (DSN-02); design pages and parity checks live in `docs/design/`.
- `docs/team/release.md` names the release channel (REL-04). `docs/team/digest.md` says when `bash scripts/team-digest.sh` runs, the digest that replaces the stand-up (OPS-01).

## Docs layout

- `docs/` is grouped by reader: `team/` (how we work), `product/` (what it is), `brand/`, `design/`. A new doc goes in `team/` or `product/`; update `docs/README.md`.
- `how-it-works.md`, `setup.md`, `SYSTEM-DESIGN.md` and `QUALITY.md` stay at the top of `docs/`: the suite and specs cite them. `docs/FEATURES.md` is the feature registry (`bash scripts/check-features-sync.sh`).
- `decisions/`, `specs/`, `implementation-notes/`, `verification/`, `retro/`, `research/`, `briefs/` hold dated records: add, never rewrite. They keep the name `share`, the product name then.

## Playbooks and lessons

- Skills in `.claude/skills/` (BLD-05), each a plain step list: `ship-pr`, `ui-change` (what Handout Bar or the landing page shows), `write-proof`, `repokit-adopt`, `repokit-check`.
- `.cursor/rules/repokit.mdc` is rendered from this file (BLD-08): edit only this file, then run `repokit init`.
- `docs/team/lessons/README.md` lists lessons past work paid for (BLD-04): read it before you start, and add one when your PR paid for one. `scripts/agent-lessons.sh` prints only the local `.claude/memory/MEMORY.md` at session start, so it does not show them.
- `.agents/`, `.claude/`, `.codex/`, `.cursor/` and `.gemini/` stay on disk and out of git (`agent_files`). After a clone or a pull, run `repokit sync` to write them. A rule or lesson the team needs goes in this file or `docs/team/`, never only there.
- `.changes/` is Repokit's fragment folder. Handout writes no fragments: `bin/changelog` builds the changelog from commit subjects.

## Devkit operating layer

Adopted into `dwarves-kit`; every rule here wins where the two differ.

- **Config:** `kit.toml` is the one config file: `[repo]` for Repokit, `[dev.gate]` turns on `proof_of_done` and `lane_gates`, `[dev.adopt] agents_only = true` keeps this the single instruction file, `[dev.merge] command = "bash scripts/pr-merge.sh"` routes kit merges through the guard. List each door in `[repo].door_paths` only, never under `[dev.lanes]`.
- **Lane:** a change to auth, secrets, CI, `kit.toml` or a door path takes the full lane. `WORKFLOW.md` has the lane x phase matrix.
- **Proof-of-done:** `docs/verification/README.md` opts this repo into `pr-shape`'s proof check and devkit's gate.

## Never

- Never commit secrets, keys or tokens, and never touch access. Stop and ask a maintainer.
- Never touch a live profile to test a change. Use the suite (it isolates itself), throwaway `HANDOUT_ROOT`, `HANDOUT_CONFIG_DIR`, `HANDOUT_PORT` and `HANDOUT_SERVICE_LABEL`, or a named `--profile` of your own.
- Never write a real hostname, email, person, home path, Apple Team ID or tailnet IP into a doc, test or comment. Use `s.example.com` and `a@example.com` (`bash scripts/check-no-tenant-leak.sh`).
- Rename nothing in the kept-names door without that door's second yes.
- No Mermaid blocks in docs: draw diagrams in ASCII.
- Never add a step to `.github/workflows/repokit.yml` that runs a file from the PR head.

<!-- kit:adopt -->
## Operating layer (dwarves-kit)

Before touching code, classify the lane: `bash ~/.claude/dwarves-kit/bin/classify lane classify "<task>"`.
A full-lane change records its gates via `~/.claude/dwarves-kit/bin/gate ledger` or the ship-gate blocks the push.
<!-- /kit:adopt -->
