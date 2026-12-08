# Proof of done: rename-app-to-handout

Date: 2026-12-08. Branch: `refactor/rename-app-to-handout`.

The macOS app drops "Bar" from its name: `Handout.app`, the cask `handout`, the zip `Handout-<version>.zip`, and "Handout" in every UI string and live doc. Two names stay on purpose: `CFBundleIdentifier` is `foundation.d.share.bar` (macOS permissions, Keychain, open at login and notifications key on it) and `CFBundleExecutable` is `HandoutBar` (the SwiftPM target names are unchanged). The CLI Worker source is untouched.

## Green runs

```
Command: swift build --package-path mac && swift test --package-path mac
Exit: 0
Output:
Build complete! (8,94 secs)
Executed 521 tests, with 0 failures (0 unexpected) in 10.705 (10.771) seconds
Verdict: PASS
```

```
Command: bash mac/build.sh 0.0.0-dev && plutil -p mac/build/Handout.app/Contents/Info.plist
Exit: 0
Output:
== assemble Handout.app
== sign (ad-hoc)
== zip
<repo>/mac/build/Handout-0.0.0-dev.zip
  "CFBundleDisplayName" => "Handout"
  "CFBundleExecutable" => "HandoutBar"
  "CFBundleIdentifier" => "foundation.d.share.bar"
  "CFBundleName" => "Handout"
Verdict: PASS
```

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
(10 lines start with "ok", one per fixture; no other line besides the three "==" step headers)
Verdict: PASS
```

```
Command: /bin/bash -n bin/handout mac/build.sh mac/release.sh bin/release && shellcheck bin/handout mac/build.sh mac/release.sh bin/release
Exit: 0
Output:
(no output)
Verdict: PASS
```

The suite sections that guard the CLI and the Worker, including the HR-02 check that the embedded Worker source is byte-identical to main's. Only a comment line in the `bin/handout` header changed.

```
Command: HANDOUT_TEST_PORT_BASE=19600 HANDOUT_TEST_ONLY='^(profiles|names:|process leaks)' /bin/bash tests/handout.sh
Exit: 0
Output:
  ok    HR-02: Worker source SHA unchanged
855 checks, PASS (filtered by HANDOUT_TEST_ONLY: 31 sections ran, the rest skipped)
Verdict: PASS
```

The whole bash suite, run as the three CI shards (`tests/ci/shards.txt`), each on its own port base. The first attempt ran the three at once and the two members shards went red (`held` leases, "no suite serve still running: 2") because the runs share one machine; run one at a time they are green.

```
Command: HANDOUT_TEST_PORT_BASE=26500 bash tests/ci/run-shard.sh chain; HANDOUT_TEST_PORT_BASE=31000 bash tests/ci/run-shard.sh members-a; HANDOUT_TEST_PORT_BASE=31000 bash tests/ci/run-shard.sh members-b
Exit: 0 for each
Output:
1935 checks, PASS (filtered by HANDOUT_TEST_ONLY: 78 sections ran, the rest skipped)
193 checks, PASS (filtered by HANDOUT_TEST_ONLY: 7 sections ran, the rest skipped)
215 checks, PASS (filtered by HANDOUT_TEST_ONLY: 17 sections ran, the rest skipped)
Verdict: PASS
```

Running the section `state groundwork: G4` alone fails its three CF-02 checks on pristine `origin/main` too (that section reads variables set by the core group), so a standalone run of it says nothing about this change; inside the `chain` shard it passes.

The gates that `scripts/check.sh` wraps, run one by one:

```
Command: bash scripts/secret-scan.sh; bash scripts/check-no-tenant-leak.sh; bash scripts/check-features-sync.sh; bash scripts/check-owners.sh; bash tests/ci/shard-check.sh
Exit: 0 for each
Output:
secret-scan: 1082 tracked files, no secret found
check-no-tenant-leak: PASS (1072 tracked files, 0 leaks)
features-sync: PASS (37 rows, 36 shipped, 0 package reminder(s))
owners: 18 paths, all have a row
shard-check: 102 sections, 3 shards, each section in exactly one
Verdict: PASS
```

The formula caveats rewrite in `mac/release.sh` (`patch_formula_caveats`), run under `set -euo pipefail` on a formula that holds the old pair of lines: the `handout-bar` line and its description are replaced by the `handout` pair, a second run changes nothing, and a formula with neither pair gets the new one. The PR url pattern from `gh pr create` output picks only the `https://github.com/...` line out of a multi-line hint.

```
Command: bash <scratch test script that sources patch_formula_caveats from mac/release.sh>
Exit: 0
Output:
      Menu bar app: brew install --cask consolelabs/tap/handout
        Installs Handout, a menu bar app that shows shares and status.
idempotent
https://github.com/consolelabs/homebrew-tap/pull/9
Verdict: PASS
```

## Negative control

Control 1: put `Handout Bar` back in `mac/Info.plist` (`CFBundleName` and `CFBundleDisplayName`). The new `BundleIdentityTests` fail, then the file is restored and the tests pass again. Run with `bash scripts/negctl.sh`.

```
Command: swift test --package-path mac --filter BundleIdentityTests
Exit: 1
Output:
BundleIdentityTests.swift:29: error: testTheAppIsNamedHandoutWithoutBar : XCTAssertEqual failed: ("Optional("Handout Bar")") is not equal to ("Optional("Handout")")
BundleIdentityTests.swift:30: error: testTheAppIsNamedHandoutWithoutBar : XCTAssertEqual failed: ("Optional("Handout Bar")") is not equal to ("Optional("Handout")")
Executed 4 tests, with 4 failures (0 unexpected)
Verdict: RED, as expected
```

Restored with `git checkout`: the tree is clean and the same command exits 0 again (4 tests, 0 failures).

Control 2: put `Handout Bar.app` and `Handout-Bar-` back in `mac/build.sh`. The check that the last line of the build output is `.../mac/build/Handout-0.0.0-dev.zip` goes red, then green after the restore.

```
Command: bash mac/build.sh 0.0.0-dev 2>&1 | tail -1 | grep -E '/mac/build/Handout-0\.0\.0-dev\.zip$'
Exit: 1
Output:
(grep matched nothing: the zip came out as Handout-Bar-0.0.0-dev.zip)
Verdict: RED, as expected
```

Restored with `git checkout`: the tree is clean and the same command exits 0 again.

## Rollback

Revert the squash commit. Nothing outside this repo changes until a release runs `mac/release.sh`: the old cask `handout-bar` in the tap and the v0.10.0 zip `Handout-Bar-0.10.0.zip` stay as they are, so installs from the old cask keep working. The bundle id never changed, so a rollback leaves app permissions and preferences intact.

## Not proven

- `RELEASE_DRY=1 bash mac/release.sh v0.11.0` and `bash scripts/check.sh` as whole scripts: the local branch-guard hook refuses to run any script file that holds `git push`, and no bypass was added. Their parts are covered above: every gate `check.sh` wraps ran on its own, the cask text and caveats lines are covered by the `patch_formula_caveats` run, and the reviewer runs both scripts fresh against the frozen head.
- A real release against the tap: needs the signing identity and a release tag. The first release after this PR writes the `handout` cask and rewrites the formula caveats line.
- Retiring the old `Casks/handout-bar.rb` in the tap: a maintainer step, not done here.
