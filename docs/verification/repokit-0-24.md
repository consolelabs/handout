# Proof of Done, Repokit 0.24.0 with short files

The scripts and hooks of Repokit are short files that run the released Repokit 0.24.0. `repokit.yml` and `repokit-docs.yml` call the shared actions in [consolelabs/releases](https://github.com/consolelabs/releases/tree/main/repokit), pinned to one commit. `scripts/check.sh` is a file of this repo and stays as it is.

## Green run

```
Command: bash scripts/check.sh --static
Exit: 0
Output:
owners: 23 paths, all have a row
pr-shape: 0 failed
shard-check: 103 sections, 6 shards, each section in exactly one
check: all clear
Command: repokit check
Exit: 0
Output:
Your repo is 35 of 35 ready
Command: .repokit/run --or-stop version, a machine with an empty cache
Exit: 0
Output:
repokit v0.24.0
Verdict: PASS
```

The commit before and this one gave the same exit codes in two fresh clones. Each command ran on `main` and on a branch:

| Case | On `main`, before and after | On a branch, before and after |
|---|---|---|
| Guard: push to `main` | 2, 2 | 2, 2 |
| Guard: force push to `main` | 2, 2 | 2, 2 |
| Guard: force push of the own branch | 2, 2 | 0, 0 |
| Guard: push of the own branch | 2, 2 | 0, 0 |
| Guard: commit | 2, 2 | 0, 0 |
| Guard: commit with `--no-verify` | 2, 2 | 0, 0 |
| Guard: merge with the GitHub command | 2, 2 | 2, 2 |
| Guard: `git status` | 0, 0 | 0, 0 |

The owners table, the secret scan, the private data scan and `repokit check` ended with 0 before and after. A wrong title ended with 2 before and after. A second `repokit sync --thin` changes nothing.

## Negative control

Broke, one at a time: the row of `repokit-docs.yml` taken out of `docs/team/OWNERS.md`, and a machine with no Repokit and no network.

```
Command: bash scripts/check-owners.sh
Exit: 1
Output:
  no owner row: .github/workflows/repokit-docs.yml
Command: .repokit/run --or-stop version, no Repokit and no network
Exit: 2
Output:
repokit: no engine: 0.24.0 is not on this machine, and no copy with the right checksum could be downloaded.
repokit: stopped: nothing was checked. Fix: go online and run .repokit/run --or-stop version
Verdict: RED, as expected
```

## On GitHub

The short `repokit.yml` judges the first pull request after this one, because `pr-checks` always runs the file of `main`. `ci.yml` runs all shards and the Swift tests from this pull request.
