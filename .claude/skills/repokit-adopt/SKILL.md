---
name: repokit-adopt
description: Set up the Repokit harness in this repo and open the adoption PR. Use when asked to adopt, install, set up or stamp Repokit, or to bring this repo to the team rules. Runs repokit check and repokit init, fills the repo-specific blanks by reading the repo, and opens the PR. Works without the CLI by copying from the harness folder.
---

# Adopt the harness

Run every command from the repo root. Never commit on the default branch; the whole change goes on a branch and arrives as one PR.

## 1. See where the repo stands

```sh
repokit check
```

Note the level and the missing IDs. No `repokit` binary: skip to step 2b.

## 2a. Install with the CLI

```sh
repokit init --dry-run     # shows what it would write and what it would skip
repokit init               # branch repokit/adopt, one commit, nothing pushed
```

`init` never overwrites an existing file. It lists each skipped file and each control that still needs a hand edit. Read that list.

## 2b. Install by hand, without the CLI

Get the `harness/` folder of the Repokit repo (`git clone https://github.com/consolelabs/repokit`), create a branch (`git switch -c repokit/adopt`) and copy each file to the path below. Copy a file only when the target does not exist yet.

| From `harness/` | To the repo |
|---|---|
| `rules/AGENTS.md` | `AGENTS.md` |
| `rules/TEAM-WORKFLOW.md` | `docs/team/TEAM-WORKFLOW.md` |
| `skills/<name>/SKILL.md` | `.claude/skills/<name>/SKILL.md` |
| `scripts/*.sh` | `scripts/` (keep them executable) |
| `githooks/pre-commit`, `githooks/pre-push` | `.githooks/` (keep them executable) |
| `github/workflows/repokit.yml` | `.github/workflows/repokit.yml` |
| `github/pull_request_template.md` | `.github/pull_request_template.md` |
| `github/ISSUE_TEMPLATE/task.yml` | `.github/ISSUE_TEMPLATE/task.yml` |
| `docs/verification/README.md` | `docs/verification/README.md` |
| `docs/team/OWNERS.md` | `docs/team/OWNERS.md` |
| `docs/team/release.md`, `docs/team/digest.md` | the same paths |
| `docs/SYSTEM-DESIGN.md`, `docs/product/DIRECTION.md`, `docs/product/design/README.md` | the same paths |
| `docs/product/design/guideline.md` | the same path, only when the repo has UI code (DSN-02) |
| `meta/next-id` | `_meta/next-id` (keep it executable) |
| `memory/MEMORY.md` | `.claude/memory/MEMORY.md` |
| `claude/settings.json` | `.claude/settings.json` |

Also render `AGENTS.md` into `.cursor/rules/repokit.mdc` (BLD-08): the frontmatter `description: Team rules for this repo, rendered from AGENTS.md` and `alwaysApply: true` between `---` lines, then the line `<!-- Rendered by Repokit from AGENTS.md (sha256 <hash>). Edit AGENTS.md, then run repokit init: it renders this file again. -->`, then the text of `AGENTS.md`. `<hash>` is the first 12 hex digits of `shasum -a 256 AGENTS.md`; BLD-08 fails when it no longer matches, and `repokit init` renders the file again. Add a `kit.toml` with a `[repo]` section too (or append `[repo]` if `kit.toml` already exists; `docs/manual/reference.md` in the Repokit repo shows the starter).

When `.claude/settings.json` already exists, merge instead: add the `SessionStart` hook that runs `scripts/agent-lessons.sh` and the `PreToolUse` hook (matcher `Bash`) that runs `scripts/agent-guard.sh`. Then commit on the branch.

## 3. Fill the repo-layer blanks

Read the repo, then fill what only this repo knows. Do not invent a command: run it first and keep only what works.

0. Turn the git hooks on in this clone: `bash scripts/doctor.sh --fix`. It also checks git, bash and gh.
1. `AGENTS.md`, the Commands table: the real build, test and lint commands (look at the Makefile, `package.json`, `Cargo.toml`, `go.mod`, the existing CI workflow). Add the same commands to the end of `scripts/check.sh`.
2. `AGENTS.md`, one-way doors: the paths where a change is hard to undo (pricing, secrets, legal text, production data, wire formats). Add a short table of door path and who gives the second yes, and list the same paths as `door_paths` in `kit.toml` (`[repo]`, or legacy `repokit.toml`) (MRG-04). A repo with one maintainer sets `maintainers = ["<login>"]` in `kit.toml` `[repo]`: a door PR then needs no second yes; the harness paths still need the head sha.
3. `docs/team/OWNERS.md`: replace each `@TODO` with the real GitHub login of the owner, and add a row for every other script or workflow in the repo.
4. Changelog: when the repo keeps a `CHANGELOG.md` with an Unreleased section, add the component tags the team uses to `AGENTS.md`, and list the folders of product code as `product_paths` in `kit.toml` (`[repo]`, or legacy `repokit.toml`) (REL-01).
5. `.github/workflows/repokit.yml`: set `runs-on` to the labels of the team's own runners (never a hosted label on a private repo).
6. Existing workflows: change any hosted label (`ubuntu-*`, `macos-*`, `windows-*`) to a self-hosted one (CI-02). Each stack the repo holds needs a job that runs its tests (CI-03); an Xcode project's tests run on a runner labelled `macos-ui` (CI-04).
7. The lines only the team can write: the claude.ai link of the design canvas in `docs/product/design/README.md` (IDEA-02), the `Channel:` line in `docs/team/release.md` (REL-04), the `Scheduled:` line in `docs/team/digest.md` (OPS-01), and the text under the headings of `docs/product/DIRECTION.md`, `docs/SYSTEM-DESIGN.md` and `docs/product/design/guideline.md`. Leave a line blank when nobody knows it, and list it under Bookkeeping.

## 4. Check, then open the PR

```sh
repokit check              # the level should now read M2
bash scripts/check.sh
git push -u origin repokit/adopt
gh pr create --title "chore: adopt the repokit harness" --body-file <file>
```

The PR changes scripts, so its body needs two lines or `pr-shape` fails it: `no-proof: <reason, 10+ characters>` and `no-board-row: <reason, 10+ characters>`. Use the sections of `.github/pull_request_template.md`. List the blanks you could not fill (an owner you could not name, a door nobody could decide) under Bookkeeping, so the lead sees them.

Do not merge the PR yourself: it changes the harness, so a person reads the diff and merges it (MRG-06). Later PRs merge with `bash scripts/pr-merge.sh <number>`, and a PR that changes the harness again needs `--allow-harness-change=<head sha>` from a person.
