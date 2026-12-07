# Proof of done: fix-compat-byte-identity-r1a

Date: 2026-12-08
Branch: fix/compat-byte-identity-paths

Cause: the section `r2 backend: byte identity of existing installs (compat)` compares `origin/main` against the working tree. It seeded a share-era install (`~/.config/share/config`) for the working tree only, because `origin/main` used to predate R1a. Since R1a landed on `main`, the baseline is R1a too: on an unseeded HOME it writes under `handout/`, the working tree writes under `share/`, and the two trees differ in every path.

Fix (tests/share.sh only): seed the share-era install for both runs, apply the share-to-handout message normalizer only when the baseline predates R1a, and strip the extra `HANDOUT_*` service keys from either tree that carries them. The byte diff itself is unchanged.

## Failing first (before the fix, `origin/main` = 6c83a25)

Command: `SHARE_TEST_PORT_BASE=45100 SHARE_TEST_ONLY='^r2 backend: byte identity' bash tests/share.sh`
Exit: 1
Output:
```
  FAIL  row 1: every artifact byte-identical but the listing additions: expected '', got 'Only in .../compat-new: Caddyfile
Only in .../compat-main: Caddyfile.norm
Only in .../compat-new: config
Only in .../compat-new: index.tsv
...
< handout: the service did not start, see .../compat-home/handout/serve.log
> handout: the service did not start, see .../compat-home/share/serve.log
1/1324 FAILED
```
Verdict: RED, as found on main

## Green run, brew bash

Command: `SHARE_TEST_PORT_BASE=45100 SHARE_TEST_ONLY='^r2 backend: byte identity' bash tests/share.sh`
Exit: 0
Output:
```
  ok    row 1: every artifact byte-identical but the listing additions
1324 checks, PASS (filtered by SHARE_TEST_ONLY: 52 sections ran, the rest skipped)
```
Verdict: PASS

## Green run, macOS /bin/bash 3.2

Command: `PATH="/bin:$PATH" SHARE_TEST_PORT_BASE=46100 SHARE_TEST_ONLY='^r2 backend: byte identity' /bin/bash tests/share.sh`
Exit: 0
Output:
```
  ok    row 1: every artifact byte-identical but the listing additions
1324 checks, PASS (filtered by SHARE_TEST_ONLY: 52 sections ran, the rest skipped)
```
Verdict: PASS

The filter pulls the core and r2 section groups, so a run takes about 11 minutes, not 25 seconds. A first 3.2 run shared the machine with the brew run and tripped the suite-wide `no suite serve still running` check, which counts any suite server on the box. This is the clean rerun, alone.

## Local check

Command: `bash scripts/check.sh --fast`
Exit: 0
Output:
```
check-no-tenant-leak: PASS (990 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 100 sections, 3 shards, each section in exactly one
note  --fast: swift test skipped
check: all clear
```
Verdict: PASS

## Negative control

Break: put the old `[[ $2 == new ]] &&` guard back on the seed line, so only the working tree is seeded. The baseline then writes under `handout/` again, as on main.

Command: `SHARE_TEST_PORT_BASE=45100 SHARE_TEST_ONLY='^r2 backend: byte identity' bash tests/share.sh` (with the break applied)
Exit: 1
Output:
```
  FAIL  row 1: every artifact byte-identical but the listing additions: expected '', got 'Only in .../compat-new: Caddyfile
Only in .../compat-main: Caddyfile.norm
Only in .../compat-new: config
Only in .../compat-new: index.tsv
...
> handout: server did not start, see .../compat-home/share/serve.log
1/1324 FAILED
```
Verdict: RED, as expected

Why it proves the check: the one reverted line brings back the exact failure from main, so the row fails on the path split and nothing else. The break was undone from a saved copy (sha1 checked), and the green runs above are on that restored file. The row still diffs every artifact of both trees byte for byte, so it still catches a real artifact change.
