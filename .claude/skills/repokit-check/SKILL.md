---
name: repokit-check
description: Check this repo against the Repokit harness and explain each gap. Use when asked what the repo is missing, what level it is at, why a rule ID fails, or to audit the harness. Runs repokit check, then explains every missing rule ID and its fix.
---

# Check the harness

## 1. Run the check

```sh
repokit check
```

If `repokit` is not installed, read the registry by hand: `registry/*.toml` in the Repokit repo holds each control's design test, and `harness/README.md` there lists the files that satisfy each one. `repokit check --json` gives the same data with the reason each control failed.

The report starts with the level, then the pass count, then one row per stage with the missing control IDs, then a `Next:` line.

| Level | Means |
|---|---|
| M2 enforced | Every L3 and L4 control passes: CI and the merge guard enforce the rules. A gap at L1 or L2 does not lower it; it prints as a `warn:` line under the level |
| M1 readable | Every L1 control passes, but some L3 or L4 control fails |
| M0 none | Otherwise: an L3 or L4 control and an L1 control both fail |

Treat every `warn:` line as a to-do: the level hides it, the rule is still unmet.

## 2. Explain each missing ID

For every ID in the Missing column, say in one or two lines what it requires and which file fixes it.

| ID | Requires | Fix |
|---|---|---|
| IDEA-01 | `docs/product/DIRECTION.md` has Problem, User and Why now headings | `docs/product/DIRECTION.md` (fill the stub) |
| IDEA-02 | `docs/product/design/README.md` holds a claude.ai artifact link | edit the line: no file can hold the link for the team |
| DSN-01 | `docs/SYSTEM-DESIGN.md` exists | `docs/SYSTEM-DESIGN.md` |
| DSN-02 | A repo with UI code has `docs/product/design/guideline.*` | `docs/product/design/guideline.md` |
| DSN-05 | The design README links the canvas and names the brainstorm and showcase page groups | `docs/product/design/README.md` |
| PLAN-01 | Issue form with Goal, Done when, Scope | `.github/ISSUE_TEMPLATE/task.yml` |
| PLAN-03 | Board IDs are minted past open PRs | `_meta/next-id` |
| PLAN-04 | A PR links an issue, a board row, or `no-board-row:` with a reason | `scripts/pr-shape.sh` and a workflow that runs it |
| BLD-01 | `AGENTS.md` exists, cites rule IDs, names no plugin path | `AGENTS.md` |
| BLD-02 | `docs/team/TEAM-WORKFLOW.md` exists and `pr-shape` runs the rule-mirror check | `docs/team/TEAM-WORKFLOW.md`, `scripts/pr-shape.sh` |
| BLD-03 | No commit or push on main, no bare merge | `scripts/agent-guard.sh` wired in `.claude/settings.json` under `hooks.PreToolUse` |
| BLD-04 | Lessons print at session start | `scripts/agent-lessons.sh` wired under `hooks.SessionStart`, and `.claude/memory/MEMORY.md` |
| BLD-05 | Playbooks `ship-pr` and `ui-change` exist | `.claude/skills/<name>/SKILL.md` |
| BLD-06 | A CI job `secret-scan` runs `scripts/secret-scan.sh` | `.github/workflows/repokit.yml`, `scripts/secret-scan.sh` |
| BLD-07 | Git hooks refuse a commit on main and run the local check before a push | `.githooks/pre-commit`, `.githooks/pre-push`, `scripts/doctor.sh` |
| BLD-08 | Cursor reads the same rules as `AGENTS.md` | `.cursor/rules/repokit.mdc`, rendered by `repokit init` |
| VER-01 | `scripts/check.sh` runs CI's checks locally | `scripts/check.sh` |
| VER-02 | A behavior PR adds a proof file | `scripts/pr-shape.sh`, `docs/verification/README.md` |
| VER-03 | The proof holds a negative control that went red | `scripts/pr-shape.sh`, `scripts/negctl.sh` |
| VER-04 | `pr-shape` refuses a link into an evidence branch | `scripts/pr-shape.sh` |
| VER-05 | `pr-shape` fails a `no-proof:` line with a reason under 10 characters | `scripts/pr-shape.sh` |
| MRG-01 | PR template has What, Demo, Proof, Bookkeeping | `.github/pull_request_template.md` |
| MRG-02 | PR title is a conventional commit | `scripts/pr-shape.sh` |
| MRG-03 | Merge only green, non-draft, conflict-free PRs | `scripts/pr-merge.sh` |
| MRG-04 | The door table in `AGENTS.md`, `door_paths` in `kit.toml` (`[repo]`, or legacy `repokit.toml`), and the door guard in `pr-merge.sh` | `AGENTS.md`, `kit.toml`, `scripts/pr-merge.sh` |
| MRG-06 | A PR that changes the harness needs a person to name its head sha at merge | `scripts/pr-merge.sh` (the `--allow-harness-change` guard) |
| CI-01 | A workflow runs `pr-shape` on every PR | `.github/workflows/repokit.yml` |
| CI-02 | A private repo uses self-hosted labels only | no file to add: change each `runs-on` by hand |
| CI-03 | Each stack the repo holds has a CI job that runs its tests | no file to add: add the job by hand |
| CI-04 | An Xcode project's tests run on a runner labelled `macos-ui` | no file to add: change the `runs-on` by hand |
| CI-05 | Every script, workflow and job has an owner | `scripts/check-owners.sh`, `docs/team/OWNERS.md`, a workflow step |
| REL-01 | `pr-shape` fails a product change with no tagged changelog line (needs `product_paths` in `kit.toml` or `repokit.toml`) | `scripts/pr-shape.sh` |
| REL-02 | Release notes come from the changelog tags | `scripts/release-notes.sh` |
| REL-04 | `docs/team/release.md` has a `Channel:` line | `docs/team/release.md` (fill the stub) |
| OPS-01 | `scripts/team-digest.sh` exists and `docs/team/digest.md` has a `Scheduled:` line | `scripts/team-digest.sh`, `docs/team/digest.md` |

Use the reason from `repokit check --json` to say what exactly is wrong (a missing file, a missing line, a hook not wired).

## 3. Say what to do next

- Files missing: run `repokit init`, or follow the `repokit-adopt` skill.
- A file exists but a control still fails (for example `.claude/settings.json` has no hook): `init` never overwrites, so edit the file by hand. The harness copy in `harness/` shows the wanted content.
- CI-02: replace each hosted label (`ubuntu-*`, `macos-*`, `windows-*`) with the labels of your own runners.

Report the level, the missing IDs and the single next command. Do not edit files in this skill; it only reports.
