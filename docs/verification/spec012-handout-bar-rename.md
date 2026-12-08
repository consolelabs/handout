# Proof of done: Handout Bar module rename, `state.paths` and stable bundle id

Date: 2026-12-07
Branch: refactor/handout-bar-module-rename
Spec: docs/specs/SPEC-012-handout-state-rename.md, Wave R2 (rows MB-01 to MB-05)
Issue: consolelabs/handout#72 (Refs, stays open until the live cutover)
Notes: docs/implementation-notes/spec012-r2-handout-bar-rename.md

The PR moves `mac/Sources/ShareBar*` and `mac/Tests/ShareBarCoreTests` to `HandoutBar*` with `git mv` first (commit 1, pure renames), then edits the references (commit 2), then adds the app's reads of `state.paths` and the both-names sends (commit 3). `CFBundleIdentifier` stays `foundation.d.share.bar`. Every run below used a throwaway `HOME` or no home at all: nothing touched a real `~/share`, `~/.config/share`, LaunchAgent or Keychain item.

## Recorded run

```
Command: swift test --package-path mac
Exit: 0
Output:
Executed 470 tests, with 0 failures (0 unexpected) in 10.375 (10.408) seconds
Verdict: PASS (MB-01: 447 at the audit base, all still pass under HandoutBarCoreTests, plus 23 new)
```

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output (trimmed to the first 4 and last 2 lines of 12):
== build HandoutBarCore at v0.10.0
== decode 10 fixtures with the v0.10.0 decoder
ok   mac/Tests/HandoutBarCoreTests/Fixtures/profiles.json (2 profiles)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/profiles-tenant.json (3 profiles)
ok   <tmp>/live/profiles.json (3 profiles)
ok   <tmp>/live/state.json (1 profile)
Verdict: PASS (MB-05: v0.10.0 holds the core under the old folder name ShareBarCore; the script falls back to it and decodes all 10 fixtures, including the checked-out CLI's own live output, which now carries state.paths)
```

```
Command: bash mac/build.sh 0.0.1 && /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" -c "Print :CFBundleExecutable" "mac/build/Handout Bar.app/Contents/Info.plist" && ls "mac/build/Handout Bar.app/Contents/MacOS" && codesign -dv "mac/build/Handout Bar.app" 2>&1 | grep Identifier
Exit: 0
Output:
foundation.d.share.bar
HandoutBar
HandoutBar
Identifier=foundation.d.share.bar
Verdict: PASS (MB-02: the ad-hoc built app has the kept bundle id, the signed identifier is the same, and the executable is HandoutBar)
```

```
Command: bash .github/scripts/ci-changes-test.sh .github/workflows/ci.yml | grep -c FAIL
Exit: 1 (grep -c counts zero matches)
Output:
0
Verdict: PASS (the CI changes step still routes mac/Sources/HandoutBarCore/CLI.swift to the bash suite)
```

```
Command: bash scripts/check.sh
Exit: 0
Output (trimmed to the result line of each stage):
owners: 18 paths, all have a row
secret-scan: 997 tracked files, no secret found
pr-shape: 0 failed
check-no-tenant-leak: PASS (997 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 100 sections, 3 shards, each section in exactly one
swift test: Executed 470 tests, with 0 failures (0 unexpected) in 10.122 (10.155) seconds
check: all clear
Verdict: PASS (the bash 3.2 parse and both shellcheck stages printed no finding)
```

```
Command: HANDOUT_TEST_PORT_BASE=44100 HANDOUT_TEST_ONLY='^profiles$' bash tests/share.sh
Exit: 0
Output (before the one-line path change the same section printed "1/607 FAILED": sed could not open mac/Sources/ShareBarCore/CLI.swift):
  ok    the env -u list and the Swift strip list name the same overrides
607 checks, PASS (filtered: 26 sections ran, the rest skipped)
Verdict: PASS (the strip-list check reads the renamed CLI.swift)
```

MB-04 (Quick Look, Show in Finder, show log, with and without `state.paths`) is covered by `StatePathsTests`: decode with the key, without it, with five malformed shapes, a non-home absolute root, a named profile, and Quick Look reading the file under the state root and not under the share-era folder. The show-log site runs the same `ProfileRoot.resolve` the tests cover; its only app-side code is the call. Drag out carries the link URL, not a file path (`DragPayload`), so it reads no folder and has no row to prove.

## Failing first

Before the production code, the new tests were added and the package run. It failed to build, because `StatePaths`, `Snapshot.paths` and the `paths:` argument did not exist:

```
Command: swift test --package-path mac
Exit: 1
Output:
mac/Tests/HandoutBarCoreTests/TestSupport.swift:48:12: error: cannot find type 'StatePaths' in scope
mac/Tests/HandoutBarCoreTests/TestSupport.swift:55:110: error: extra argument 'paths' in call
error: Build failed
Verdict: RED, as expected (the tests came first)
```

The `BothNamesTests` and `EnvNamesTests` files were added the same way (`type 'CLI' has no member 'bothNames'` before the helper existed).

## Negative control

Four breaks, each committed first, run with `scripts/negctl.sh`, each restored with `git checkout` and green again.

**1. MB-02, the bundle id.** Break: `sed -i '' 's/foundation\.d\.share\.bar/foundation.d.handout.bar/' mac/Info.plist`

```
Command: swift test --package-path mac --filter BundleIdentityTests
Exit: 1
Output:
BundleIdentityTests.swift:19: error: testTheBundleIdentifierIsTheShareEraOneInPlistAndConstant : XCTAssertEqual failed: ("Optional("foundation.d.handout.bar")") is not equal to ("Optional("foundation.d.share.bar")")
Executed 2 tests, with 1 failure (0 unexpected)
Verdict: RED, as expected
```

Why it proves the check: the test reads the real `mac/Info.plist` through `#filePath`, so an id change in the file the build copies cannot pass.

**2. MB-04, the `state.paths` lookup.** Break: in `ProfileRoot.resolve`, `if let root = stateRoot {` becomes `if let root = Optional<String>.none {`, so the app ignores the key.

```
Command: swift test --package-path mac --filter StatePathsTests
Exit: 1
Output:
StatePathsTests.swift:36: error: testTheRootFromStateWinsAndExpandsTheTilde : XCTAssertEqual failed: ("/Users/h/share") is not equal to ("/Users/h/handout")
StatePathsTests.swift:37: error: testTheRootFromStateWinsAndExpandsTheTilde : XCTAssertEqual failed: ("/Users/h/share/profiles/work") is not equal to ("/Users/h/handout/profiles/work")
Verdict: RED, as expected
```

Why it proves the check: with the lookup gone the app falls back to the share-era folder, which is the bug the row names ("the path is fixed in Swift").

**3. The empty `HANDOUT_BIN` caveat.** Break: `env["HANDOUT_BIN"] ?? env["SHARE_BIN"]` becomes `env["HANDOUT_BIN"].flatMap { $0.isEmpty ? nil : $0 } ?? env["SHARE_BIN"]`, the old fall-through.

```
Command: swift test --package-path mac --filter LocateTests
Exit: 1
Output:
Executed 11 tests, with 2 failures (0 unexpected)
Verdict: RED, as expected
```

Why it proves the check: an empty `HANDOUT_BIN` with a set `SHARE_BIN` returns the stale `SHARE_BIN` path instead of probing.

**4. Both names to the CLI.** Break: in `CLI.bothNames`, `out["HANDOUT_\(suffix)"] = value` becomes `_ = value`, so only the share name is sent.

```
Command: swift test --package-path mac --filter BothNamesTests
Exit: 1
Output:
BothNamesTests.swift:41: error: testASpawnedVerbSeesBothNamesEvenOverAnEmptyInheritedOne : XCTAssertEqual failed: ("unset|1||1") is not equal to ("1|1|1|1")
Verdict: RED, as expected
```

Why it proves the check: a stub CLI run through `spawnCancellable` prints the four variables it received; the handout names must arrive, and the inherited empty `HANDOUT_PROGRESS` must not shadow the value.

## Not proven

- MB-03: a signed build before and after, `codesign -d -r-` designated requirement, an in-place upgrade that asks for no permission. It needs the Developer ID identity and a release candidate, so it stays the by-hand check before release.
- The built app above is ad-hoc signed. It proves the bundle id and executable names, not the signed designated requirement.
- The screenshot scripts under `mac/Tests/fixtures/` and `mac/shots.sh` were renamed to the new executable and launch-argument names but not run (they need a GUI session).

## Rollback

Revert the squash commit. Nothing it changes is stored: the bundle id, the `UserDefaults` domain and the CLI wire format are unchanged.
