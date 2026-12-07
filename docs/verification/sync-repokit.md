# Proof of done: sync-repokit

Date: 2026-12-07. Branch: `chore/sync-repokit`.

The harness is synced to Repokit v0.2.0: dual-mode `agent-guard.sh`, `secret-scan.sh` and `pr-merge.sh`, the one-job `repokit.yml` (public-app, GitHub-hosted runner), compressed skills and hooks, a trimmed `AGENTS.md` with a re-rendered `.cursor/rules/repokit.mdc`, and `.repokit/lock.toml` plus `.repokit/base/` at v0.2.0. The stricter v0.2.0 gates needed two repo-side fixes: lowercase statuses in `docs/FEATURES.md`, and `.repokit/tenant-allowlist.txt` for fake test fixtures (placeholder addresses and home paths).

## Green run

Command: bash scripts/check-features-sync.sh && bash scripts/check-no-tenant-leak.sh && bash scripts/check-owners.sh && bash scripts/secret-scan.sh
Exit: 0
Output:
features-sync: PASS (37 rows, 36 shipped, 0 package reminder(s))
check-no-tenant-leak: PASS (1005 tracked files, 0 leaks)
owners: 18 paths, all have a row
secret-scan: 1013 tracked files, no secret found
Verdict: PASS

## Repokit check

Command: repokit check --json .
Exit: 0
Output:
level M2, 32 of 32 controls pass (profile public-app); BLD-08 pass; agent_text_budget before: agents_bytes 17321, always_loaded_bytes 36016; after: agents_bytes 12493, always_loaded_bytes 26360
Verdict: PASS

## Negative control

Break one thing: put a capitalised status back on the first registry row. The registry check must go red, then green after the restore.

Command: bash scripts/check-features-sync.sh && bash scripts/check-no-tenant-leak.sh && bash scripts/check-owners.sh && bash scripts/secret-scan.sh
Exit: 1
Output:
features-sync: line 34: 'Machine-readable state (`state`, codes, the step journal, the serve exit record, the `.health` marker)' has unknown Status 'Shipped' (want one of: shipped planned experimental deprecated)
features-sync: FAILED (1 problem(s) in docs/FEATURES.md)
Verdict: RED, as expected

Broke: `perl -pi -e 's/\| shipped \|/| Shipped |/ if $. == 34' docs/FEATURES.md` (changed: docs/FEATURES.md). Restored with git checkout; the tree is clean and the test is green again (exit 0). This proves the v0.2.0 registry check reads the lowercase status contract that this PR migrated the registry to.
