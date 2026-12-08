# Proof of done: release-v0-11-0

Date: 2026-12-08
Branch: chore/release-v0.11.0

This release commit updates `CHANGELOG.md` for `v0.11.0` via `bin/changelog --next v0.11.0` and sets `HANDOUT_VERSION=0.11.0` in `bin/handout`. No runtime logic or embedded Worker JS changes.

## Green run

```
Command: newest="$(sed -n 's/^## \[v\([0-9][0-9.]*\)\].*/\1/p' CHANGELOG.md | head -1)"; got="$(bash bin/handout version)"; echo "newest=$newest got=$got"; test "$newest" = "$got"
Exit: 0
Output:
newest=0.11.0 got=0.11.0
Verdict: PASS
```

```
Command: /bin/bash -n bin/handout && shellcheck bin/handout
Exit: 0
Output:
(clean, no findings)
Verdict: PASS
```

## Negative control

Temporarily revert `HANDOUT_VERSION` in `bin/handout` from `0.11.0` back to `0.10.0` while `CHANGELOG.md` has `## [v0.11.0]`, run the OT-19 version parity check, then restore `bin/handout`.

```
Command: sed -i.bak 's/^HANDOUT_VERSION=0.11.0/HANDOUT_VERSION=0.10.0/' bin/handout && rm -f bin/handout.bak; newest="$(sed -n 's/^## \[v\([0-9][0-9.]*\)\].*/\1/p' CHANGELOG.md | head -1)"; got="$(bash bin/handout version)"; echo "newest=$newest got=$got"; test "$newest" = "$got"
Exit: 1
Output:
newest=0.11.0 got=0.10.0
Verdict: RED, as expected
```

Restored with `git checkout -- bin/handout` and re-verified `newest=0.11.0 got=0.11.0` (Exit 0).

## Rollback

Revert the squash commit of this PR before tagging `v0.11.0`. No external state changes until the release tag is pushed.
