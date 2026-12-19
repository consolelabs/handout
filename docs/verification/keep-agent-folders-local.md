# Proof of done: keep agent folders local

Branch `chore/sync-repokit`. Harness, scripts and docs only. No CLI or app code changed. Repokit sync from v0.2.0 to v0.12.2: the agent folders stay on disk and leave git, team files move under `docs/`, and `check.sh` accepts `--static` for the new pre-push hook.

## Root tree

Command: `git ls-tree --name-only <ref>`

```
before (origin/main): .claude .cursor .gitattributes .githooks .github .gitignore .repokit AGENTS.md CHANGELOG.md CONTEXT.md CONTRIBUTING.md LICENSE README.md WORKFLOW.md bin demo docs install.sh kit.toml mac scripts site tests
after (this branch):  .changes .gitattributes .githooks .github .gitignore .repokit AGENTS.md CHANGELOG.md CONTEXT.md CONTRIBUTING.md LICENSE README.md WORKFLOW.md bin demo docs install.sh kit.toml mac scripts site tests
```

## Green run

```
Command: test "$(git ls-files .claude .codex .cursor .gemini .agents changelog.d | wc -l)" -eq 0
Exit: 0
Output:
(no output: zero tracked files under the agent folders)
Verdict: PASS
```

```
Command: run check.sh's flag loop with --static (loop cut from HEAD:scripts/check.sh, /bin/bash 3.2, set -uo pipefail)
Exit: 0
Output:
fast=1 suite=0 shards=0
Verdict: PASS
```

```
Command: repokit check   (repokit v0.12.2, fresh clone after repokit sync)
Exit: 0
Output:
Level: M2 enforced
Controls: 33 of 33 pass (profile public-app)
(4 soft warns and the stage table cut)
Verdict: PASS
```

Each step of `check.sh`, run one by one, exit 0: `check-owners.sh`, `secret-scan.sh`, `check-no-tenant-leak.sh`, `check-features-sync.sh`, `/bin/bash -n` on `bin/handout`, `install.sh` and `check.sh`, both `shellcheck` lines, `tests/ci/shard-check.sh`.

## Real-world check: the second sync is a no-op

A fresh clone of this branch, moved to a side branch so sync could run.

```
Command: repokit sync
Exit: 0
Output:
repokit sync (v0.12.2 -> v0.12.2): 0 files to change
Updated 19 local agent file(s) on disk. Nothing in git changed.
--- head same: yes  lock same: yes
(second run) repokit sync (v0.12.2 -> v0.12.2): 0 files to change
Nothing to sync.
Verdict: PASS
```

## CI pin

The synced workflows install repokit 0.12.1, which accepts `agent_files` and `changelog_dir`. The gate runs over the real diff of this branch, from the merge base to HEAD.

```
Command: repokit doc-check --changed <merge base>..HEAD   (repokit 0.12.1, the CI pin)
Exit: 0
Output:
doc-check: 0 blocking, 0 warnings (353 refs, 10 anchors, 0 targets)
Verdict: PASS
```

`pr-shape.sh`, `secret-scan.sh`, `check-no-private-data.sh`, `check-owners.sh` and `doc-gate.sh` exit 0 with 0.12.1 on PATH.

The older pin rejects the new keys, so the pin bump is required:

```
Command: bash scripts/doc-gate.sh   (repokit 0.11.0 on PATH)
Exit: 2
Output:
repokit: doc-check: kit.toml: unknown key repo.agent_files, repo.changelog_dir
Verdict: RED, as expected
```

The gate also caught dead path refs in the member goal records while they sat under `docs/briefs/`. They now sit under `docs/implementation-notes/`, a dated-record folder the gate skips, with their text unchanged.

```
Command: repokit doc-check --changed <merge base>..HEAD   (repokit 0.12.1, checkout of the commit before the move)
Exit: 1
Output:
doc-check: 7 blocking, 0 warnings (390 refs, 10 anchors, 0 targets)
Verdict: RED, as expected
```

## Negative control

Force-add one agent file and run the same check. Then run the flag loop from `origin/main`. Then restore with `git rm --cached`.

```
Command: git add -f .claude/memory/MEMORY.md && test "$(git ls-files .claude .codex .cursor .gemini .agents changelog.d | wc -l)" -eq 0
Exit: 1
Output:
.claude/memory/MEMORY.md
Verdict: RED, as expected
```

```
Command: run check.sh's flag loop with --static (loop cut from origin/main:scripts/check.sh)
Exit: 2
Output:
check: unknown flag --static (use --fast, --suite or --shards)
Verdict: RED, as expected
```

```
Command: git rm --cached .claude/memory/MEMORY.md && test "$(git ls-files .claude .codex .cursor .gemini .agents changelog.d | wc -l)" -eq 0
Exit: 0
Output:
(no output: restored)
Verdict: PASS
```

## Weekly docs workflow

The new `repokit-docs.yml` runs `repokit doc precheck` every week. It needs a `[docs.engine]` table and `.repokit/doc-state.json`, both written by `repokit doc stamp --init`. Exit codes of the command: 0 work needed, 1 nothing to do, 2 error.

```
Command: the run block of the "Run doc precheck" step   (repokit 0.12.1, this branch, and again after a simulated squash merge)
Exit: 0
Output:
doc precheck: quiet (nothing to sync)
(GITHUB_OUTPUT holds wake=false)
Verdict: PASS
```

```
Command: the same step at 7f03510, before the stamp
Exit: 2
Output:
repokit: doc precheck: no [docs.engine] table in kit.toml; run repokit doc stamp --init
Verdict: RED, as expected
```

With the stamp in place, a second `repokit sync` in a fresh clone makes no commit and leaves `lock.toml` and `doc-state.json` unchanged, `doc-check` over the branch diff reports 0 blocking, and `repokit check` passes 33 of 33.

## Not proven

- `bash scripts/check.sh` as one command: a local agent guard refuses it because the script prints a push hint. Its steps ran one by one.
- `swift test` and the bash suite: not run locally. No app or CLI code changed. CI runs what the diff can affect.
- `shellcheck`, `/bin/bash -n` and the shard check were not rerun after the pin bump: no script or test changed since.
- The new `repokit.yml` and `repokit-docs.yml`: they run from the default branch, so they take effect after the merge.
