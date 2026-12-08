# Proof of done: handout-bar-sequoia-settings

Date: 2026-12-08
Branch: `feat/handout-bar-sequoia-settings`

## Summary of changes

- Replaced the legacy top icon tab bar in `SettingsRootView.swift` with a macOS Sequoia `840pt` window (`>= 820pt` resizable) and `210pt` translucent `.ultraThinMaterial` sidebar (with solid fallback under `accessibilityReduceTransparency`), tenant identity card at top, colored rounded-square (`6pt` radius) SF Symbol icon tiles (`General`, `Storage & Domain`, `Members`, `Defaults & Expiry`, `Diagnostics`), and `About` pinned at the bottom.
- Preserved source compatibility with `AppRouter.swift` and `ShotsHooks.swift` via `SettingsPane.tenants` -> `.storageDomain`, `SettingsPane.advanced` -> `.diagnostics`, and raw-value mapping in `SettingsPane.init?(rawValue:)`.
- Added reusable Sequoia grouped inset card primitives (`SettingsSectionHeader`, `SettingsInsetCard`, `SettingsInsetRow`, `SettingsInsetDivider`, `SettingsStatusPill`) in `Controls.swift` and refactored `GeneralPane.swift`, `TenantsPane.swift` (`Storage & Domain` + `Defaults & Expiry`), and `AdvancedPane.swift` (`Diagnostics` + `About`) to use `12pt` inset cards with hairline dividers and right-aligned controls.
- Added `DiagnosticsModel.swift` and `DiagnosticSheetView` in `Sheets.swift` for structured modal sheets backed strictly by shipped CLI verbs: Tenant Status (`handout status`), Profiles & Shares (`handout profiles --json`, `handout ls`, `handout prune`), and State JSON (`handout state` with Copy JSON). Zero unbuilt verbs (`doctor`, `reconcile`, `extend`, `--stdin`).
- Upgraded `MembersPane.swift`, `MembersStore.swift`, and `MembersModel.swift` to Reflex/Kiri parity: search-first `Cmd+K` bar, lightweight status filter pills (`All`, `Active`, `Attention`), `Cards | Table` toggle, primary `+ Invite Member` button, 2-column Reflex cards with `1.5pt dashed` amber outline (`StrokeStyle(lineWidth: 1.5, dash: [5, 4])`) strictly on attention members, and Kiri compact grouped table (`Needs Attention` pinned first, then `Active`) with tabular digits and hover quick-actions bound strictly to `can[]`.
- Updated legacy 3-tab order assertions in `SettingsTabsAndGeneralTests.swift` from `[.general, .tenants, .advanced]` to the new 5-tab Sequoia sidebar order `[.general, .storageDomain, .defaultsExpiry, .diagnostics, .about]`, while keeping all compatibility alias assertions covered in `SequoiaSettingsAndMembersTests.swift`.

## Green runs

### 1. Build and full Swift test suite

Command: `swift build --package-path mac && swift test --package-path mac`
Exit: 0
Output:
```text
Build complete!
Test Suite 'All tests' passed
Executed 482 tests, with 0 failures (0 unexpected) in 9.628 (9.656) seconds
```
Verdict: PASS

### 2. Decoder compatibility against v0.10.0

Command: `bash mac/compat-check.sh v0.10.0`
Exit: 0
Output:
```text
== build HandoutBarCore at v0.10.0
== decode 10 fixtures with the v0.10.0 decoder
ok   mac/Tests/HandoutBarCoreTests/Fixtures/profiles.json (2 profiles)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/profiles-tenant.json (3 profiles)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/state.json (1 profile)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/state-full.json (1 profile)
ok   mac/Tests/fixtures/scenarios/admin/profiles.json (3 profiles)
ok   mac/Tests/fixtures/scenarios/calm/profiles.json (1 profile)
ok   mac/Tests/fixtures/scenarios/firstrun/profiles.json (1 profile)
ok   mac/Tests/fixtures/scenarios/member/profiles.json (1 profile)
ok   live/profiles.json (3 profiles)
ok   live/state.json (1 profile)
```
Verdict: PASS

### 3. Full repository check gate

Command: `bash scripts/check.sh`
Exit: 0
Output:
```text
owners: 18 paths, all have a row
secret-scan: 1004 tracked files, no secret found
pr-shape: 0 failed
check-no-tenant-leak: PASS (1004 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 102 sections, 3 shards, each section in exactly one
swift test: Executed 482 tests, with 0 failures (0 unexpected)
check: all clear
```
Verdict: PASS

## Negative control

### Negative control A: Break `needsAttention` classification for healthy active members

Command: `swift test --package-path mac --filter SequoiaSettingsAndMembersTests`
Exit: 1
Output:
```text
SequoiaSettingsAndMembersTests.swift:128: error: XCTAssertEqual failed: ("Optional(0)") is not equal to ("Optional(2)") - Bao (online machine) and Linh (cloud) are healthy active
SequoiaSettingsAndMembersTests.swift:129: error: XCTAssertEqual failed: ("Optional(5)") is not equal to ("Optional(3)") - An (offline with links), Chi (paused), Dung (expired invite)
SequoiaSettingsAndMembersTests.swift:132: error: XCTAssertEqual failed: ("["Needs Attention"]") is not equal to ("["Needs Attention", "Active"]")
Note: Some test targets reported failures:
  - HandoutBarCoreTests (XCTest)
```
Verdict: RED, as expected

Broke `mac/Sources/HandoutBarCore/Settings/MembersModel.swift` by forcing `let attention = true` instead of `needsLook(member, links: links)`. Restored with `git checkout`; tree is clean and the test returned exit 0. This proves the unit test catches any regression that marks healthy active members as needing attention or breaks the `Needs Attention` / `Active` section split.

### Negative control B: Inject unbuilt CLI verb (`doctor`) into Diagnostics descriptors

Command: `swift test --package-path mac --filter SequoiaSettingsAndMembersTests`
Exit: 1
Output:
```text
Test Suite 'SequoiaSettingsAndMembersTests' failed
Executed 5 tests, with 2 failures (0 unexpected)
Note: Some test targets reported failures:
  - HandoutBarCoreTests (XCTest)
```
Verdict: RED, as expected

Broke `mac/Sources/HandoutBarCore/Settings/DiagnosticsModel.swift` by appending `"doctor"` to `DiagnosticSheetKind.shippedVerbs`. Restored with `git checkout`; tree is clean and the test returned exit 0. This proves the test enforces the shipped-CLI-verbs-only contract in Diagnostics.

## Rollback

Revert the squash-merge commit on `main` (`git revert <sha>`). All changes are confined to `mac/Sources/HandoutBar/Settings/`, `mac/Sources/HandoutBarCore/Settings/`, `mac/Tests/HandoutBarCoreTests/Settings/`, and this proof file, with zero CLI, schema, or external router changes.
