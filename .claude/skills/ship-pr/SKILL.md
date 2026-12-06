---
name: ship-pr
description: Take a GitHub issue to a merged PR in this repo. Use when asked to do, build, fix or ship an issue, or when a change is ready to push. Covers claim, branch, proof file, scripts/check.sh, the PR, CI and merge.
---

# Ship a PR

Run every command from the repo root. The rules behind each step are in `AGENTS.md`; this file holds the commands only.

## 1. Take the issue

```sh
gh issue list --assignee @me --label ready --state open
gh issue view <n>
gh issue edit <n> --add-assignee @me
```

Read Goal, Done when and Scope. Done when is your finish check. Anything that touches secrets or access: stop and ask a human.

## 2. Branch

```sh
git fetch origin
base="$(git symbolic-ref -q --short refs/remotes/origin/HEAD || { git rev-parse -q --verify origin/main >/dev/null && echo origin/main; } || echo origin/master)"
git switch -c <type>/<slug> "$base"
```

`base` is the default branch: `origin/HEAD`, else `origin/main`, else `origin/master`. `git remote set-head origin --auto` sets a missing `origin/HEAD`. `<type>` is feat, fix, refactor, docs, test, chore or ci. The slug is two to five kebab-case words. Never commit on the default branch (BLD-03).

## 3. Build

Make the change. Run the build and test commands from the Commands table in `AGENTS.md`. One logical change per commit, with a conventional subject. Stage explicit paths.

## 4. Proof

A change to a file that is not documentation owes `docs/verification/<slug>.md` (VER-02): Command, Exit, Output and Verdict blocks with pasted output, and a negative control that went red (VER-03). Follow the `write-proof` skill: commit the work first, then `bash scripts/negctl.sh "<test command>" "<command that breaks one thing>"` shows the test green, red and green again and prints the block to paste. How to write one: `docs/verification/README.md`.

## 5. Check before you push

```sh
CHECK_PR_BODY='Closes #<n>' bash scripts/check.sh
```

A red check prints `FAIL <reason>` and a `fix:` line. Do what the fix line says, commit, run it again.

## 6. Open the PR

```sh
git push -u origin <type>/<slug>
gh pr create --title "<type(scope): subject>" --body-file <file>
```

Write the body from `.github/pull_request_template.md`. Put `Closes #<n>` alone on its line, or `no-board-row: <reason>`.

## 7. Merge and clean up

```sh
bash scripts/pr-merge.sh --wait <number>
```

`--wait` waits for pending checks (15 minutes by default, `--timeout <seconds>` changes it), then judges. Never a bare `gh pr merge` (MRG-03). When the guard refuses, it names the reason: fix that, then run it again. A PR at a one-way door needs the body line `One-way door: <door>. Second yes: #<login>` and that person's approval (MRG-04). A repo with one login in `maintainers` in `kit.toml` (`[repo]`, or legacy `repokit.toml`) has a sole maintainer: a door PR needs neither that line nor an approval. A harness PR still needs `--allow-harness-change=<head sha>` (MRG-06); the refusal prints the sha.
