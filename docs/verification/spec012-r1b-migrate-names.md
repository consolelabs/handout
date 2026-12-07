# Proof of done: spec012-r1b-migrate-names

2026-12-07, branch `feat/spec012-r1b-migrate-names`.

This PR implements `handout migrate --names` (SPEC-012 Wave R1b, refs #72): an eight-step rename of a share-era install to handout names with a plan journal, `--dry-run`, `--rollback`, `--cleanup`, refusal codes for every unsafe state, auto-rollback on a failed verify, and the MG-10 serve guard. The suite's `names: SPEC-012 R1b` sections cover MG-01 through MG-11; this file holds the green runs and the negative controls.

## Green runs

Command: `HANDOUT_TEST_PORT_BASE=19200 HANDOUT_TEST_ONLY='^(names:|process leaks)' bash tests/share.sh`
Exit: 0
Output:
261 checks, PASS (filtered by SHARE_TEST_ONLY: 5 sections ran, the rest skipped)
Verdict: PASS

Command: `HANDOUT_TEST_PORT_BASE=19600 HANDOUT_TEST_ONLY='^(names:|process leaks)' /bin/bash tests/share.sh`
Exit: 0
Output:
261 checks, PASS (filtered by SHARE_TEST_ONLY: 5 sections ran, the rest skipped)
Verdict: PASS

The 261 checks include every MG-01..MG-11 check, the R1a `names:` sections and the `=== process leaks ===` sweep: zero serves or caddies leaked (the sweep's own checks passed under both bashes).

Command: `/bin/bash -n bin/handout && shellcheck bin/handout`
Exit: 0
Output:
(no output; parse and lint clean)
Verdict: PASS

Command: `bash scripts/check.sh --fast`
Exit: 0
Output:
parse, shellcheck, shard-check (102 sections, 3 shards), owners, secret-scan, pr-shape, tenant-leak gate, features-sync: all ok; --fast skips swift test
Verdict: PASS

Command: `bash mac/compat-check.sh v0.10.0`
Exit: 0
Output:
all state and profiles --json fixtures ok against the last tag
Verdict: PASS

HR-02 (Worker JS byte-identity with origin/main): the embedded Worker source block in `bin/handout` hashes to sha256 `84d2d06b...` on both this branch and `origin/main`; identical, no wire-name or Worker JS touched.

## Negative control

Six controls run through `scripts/negctl.sh` (green run, break one thing, red run, restore, green again). The test scripts live outside the repo and seed a share-era install in a throwaway HOME with the suite's launchctl/security stubs.

```
Command: bash /tmp/negctl/n1-dispatch.sh
Exit: 1
Output:
migrate --names rc=1 handout-dir=no share-link=no
Verdict: RED, as expected

Broke: sed -i.bak 's/cmd_migrate_names "\$@"/cmd_migrate "\$@"/' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```
Without the dispatcher route, `migrate --names` hits the old `cmd_migrate`, exits 1 and renames nothing. The check sees the break.

```
Command: bash /tmp/negctl/n2-rollback.sh
Exit: 1
Output:
rc=1 share-dir=broken handout=left
Verdict: RED, as expected

Broke: sed -i.bak 's/{ mn_undo; die_code/{ true; die_code/g' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```
With auto-rollback skipped, a verify failure leaves the half-renamed tree in place. The check proves the rollback restores `~/share` and removes `~/handout`.

```
Command: bash /tmp/negctl/n3-serveguard.sh
Exit: 1
Output:
serve code=not_in_hosts
Verdict: RED, as expected

Broke: sed -i.bak 's/( ! -e \$config_dir || ! -e \$root )/""/' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```
With the MG-10 guard off, a serve fired mid-rename proceeds past the guard and dies later with `not_in_hosts` instead of `names_migrating`. The check sees the break.

```
Command: bash /tmp/negctl/n4-norollback.sh
Exit: 1
Output:
rollback-after-cleanup code=none
Verdict: RED, as expected

Broke: sed -i.bak 's/-f \$mn_cleaned/-f \$mn_dir\/absent-cleaned/' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```
With the cleaned-marker check off, `--rollback` after `--cleanup` proceeds and prints `nothing to roll back to` instead of refusing with `names_no_rollback`. The check sees the break.

```
Command: bash /tmp/negctl/n5-envoverride.sh
Exit: 1
Output:
env-override code=none
Verdict: RED, as expected

Broke: sed -i.bak 's/die_code names_env_override/true/' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```
With the preflight refusal off, a run under `HANDOUT_PORT=9` migrates instead of refusing. The check sees the break.

```
Command: bash /tmp/negctl/n6-mixed.sh
Exit: 1
Output:
mixed code=names_verify_failed
Verdict: RED, as expected

Broke: sed -i.bak 's/mixed) die_code names_mixed "\$names_mixed_msg" "\$names_mixed_next" ;;/mixed) ;;/' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```
With the mixed-install refusal off, a run over two installs falls through to the steps and dies with `names_verify_failed` instead of refusing cleanly with `names_mixed`. The check sees the break.

## Not proven

The live legs (`tests/e2e*.sh`) need a Cloudflare zone and token and were not run; the suite stubs the tunnel end to end instead. The macOS Handout Bar side (`swift test`) is skipped by `--fast` locally and runs in CI; the CLI JSON it reads is unchanged (`state` schema and `codes_v` untouched, compat-check green).

## Rollback

`handout migrate --names --rollback` restores the share-era names from the plan or done journal any time before `--cleanup`; after cleanup the compat links and old Keychain items are gone and rollback refuses with `names_no_rollback`. To back out this PR's code, revert the merge commit; installs already migrated stay on handout names, which the shipped CLI serves natively.
