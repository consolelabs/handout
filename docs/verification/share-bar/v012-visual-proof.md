# Proof of done: v012-visual-proof

Date: 2026-12-08
Branch: docs/handout-bar-visual-proof-and-promo-shots
Change: added `#if DEBUG` in-process 2x Retina window and sheet capture (`-HandoutBarShotsOutput`, `SHOTS_INPROCESS=1`) to `ShotsHooks.swift`, `mac/shots.sh`, and `mac/Tests/fixtures/settings/run-shots.sh`; fixed the Settings sidebar focus ring bleeding over modal sheets in `SettingsRootView.swift`; captured and visually audited all 14 macOS Sequoia screenshots (7 targets x Light and Dark) inside a disposable APFS CoW guest VM clone of `vm-mac-golden`; generated the 14 padded promo screenshots for issue #71 under `docs/promo/handout-bar/`; and synced `docs/product/ROADMAP.md`.

## Guest VM Capture (Disposable macOS Sequoia Clone)

All GUI captures ran strictly inside an isolated, headless disposable APFS CoW clone (`hb-handout-shots`) of `vm-mac-golden` (Xcode 27.2, Swift 6.4.2, `jq` 1.7.1, active `gui/501` desktop session). The host desktop was never touched, and the disposable clone was stopped and deleted immediately after capture verification (`lume ls` verified `hb-handout-shots` absent and `vm-mac-golden` `stopped`).

```
Command: SHOTS_INPROCESS=1 bash mac/shots.sh targets   (inside hb-handout-shots gui/501 session)
Exit: 0
Output:
== calm / popover-calm (in-process)
wrote docs/verification/share-bar/handout-bar/handout-bar-popover-calm-light.png
wrote docs/verification/share-bar/handout-bar/handout-bar-popover-calm-dark.png
== admin / popover-row-menu (in-process)
wrote docs/verification/share-bar/handout-bar/handout-bar-popover-row-menu-light.png
wrote docs/verification/share-bar/handout-bar/handout-bar-popover-row-menu-dark.png
== all-links-cards
wrote docs/verification/share-bar/handout-bar/handout-bar-all-links-cards-dark.png
wrote docs/verification/share-bar/handout-bar/handout-bar-all-links-cards-light.png
== all-links-table
wrote docs/verification/share-bar/handout-bar/handout-bar-all-links-table-dark.png
wrote docs/verification/share-bar/handout-bar/handout-bar-all-links-table-light.png
== settings-general
wrote docs/verification/share-bar/handout-bar/handout-bar-settings-general-dark.png
wrote docs/verification/share-bar/handout-bar/handout-bar-settings-general-light.png
== settings-members
wrote docs/verification/share-bar/handout-bar/handout-bar-settings-members-dark.png
wrote docs/verification/share-bar/handout-bar/handout-bar-settings-members-light.png
== settings-diagnostics
wrote docs/verification/share-bar/handout-bar/handout-bar-settings-diagnostics-dark.png
wrote docs/verification/share-bar/handout-bar/handout-bar-settings-diagnostics-light.png
Verdict: PASS
```

## Visual Audit Findings

Every one of the 14 verification PNGs under `docs/verification/share-bar/handout-bar/` and 4 representative padded promo PNGs under `docs/promo/handout-bar/` was opened and inspected visually.

| Target | Verification PNGs (`docs/verification/share-bar/handout-bar/`) | Promo PNGs (`docs/promo/handout-bar/`) | Audit result |
|---|---|---|---|
| Calm popover | `handout-bar-popover-calm-{light,dark}.png` | `popover-calm-{light,dark}.png` | PASS. Compact <=480pt height, zero vertical scrollbar, clean drop strip, 3 recent links, right-aligned shortcuts (`⌘N`, `⌘K`, `⇧⌘M`, `⌘,`), calm 1-line footer, readable contrast in Light and Dark. |
| Popover row menu | `handout-bar-popover-row-menu-{light,dark}.png` | `popover-row-menu-{light,dark}.png` | PASS. Floating row menu (`Copy link`, `Open in browser`, `Show in Finder`, `Refresh from source`, `3 hits`, `Remove link...`) unclipped; footer shows `2 active · Cloudflare R2` and amber `2 need a look`. |
| All Links (Cards) | `handout-bar-all-links-cards-{light,dark}.png` | `all-links-cards-{light,dark}.png` | PASS. Search-first bar with `⌘K`, filter pills (`All 13`, `Active 9`, `Attention 3`, `Expired 1`), `Status | Owner` and `Cards | Table` toggles, 2-column Reflex cards with dashed amber border strictly on attention items. |
| All Links (Table) | `handout-bar-all-links-table-{light,dark}.png` | `all-links-table-{light,dark}.png` | PASS. Kiri grouped table (`Needs Attention (3)` and `Active (9)`), aligned tabular numerals, unclipped trailing Quick Actions (`Copy`, `Open`, refresh, trash). |
| Settings: General | `handout-bar-settings-general-{light,dark}.png` | `settings-general-{light,dark}.png` | PASS after fix. 210pt Sequoia translucent sidebar with colored SF Symbol tiles, `About` pinned at bottom, 12pt grouped inset cards, clean Light and Dark contrast. |
| Settings: Members | `handout-bar-settings-members-{light,dark}.png` | `settings-members-{light,dark}.png` | PASS after fix. Reflex/Kiri Members view with search, status pills, attention cards, `+ Invite Member`, and clean sidebar. |
| Settings: Diagnostics | `handout-bar-settings-diagnostics-{light,dark}.png` | `settings-diagnostics-{light,dark}.png` | PASS after fix. `Tenant Status` modal sheet floats cleanly over dimmed Diagnostics pane with crisp shadow and `handout status` output. |

### UI Defect Caught and Fixed During Inspection

- **Defect:** On the first guest capture pass, the Settings sidebar's `.focusable()` container drew a thick macOS blue focus ring rectangle around the 5 sidebar rows in `settings-general` and `settings-members`, and AppKit's focus-ring overlay bled directly over the `Tenant Status` modal sheet in `settings-diagnostics` (Light and Dark).
- **Fix:** Added an `@available(macOS 14.0, *)` `.focusEffectDisabled()` view modifier (`suppressFocusRing()`) to the sidebar nav container in `mac/Sources/HandoutBar/Settings/SettingsRootView.swift`, preserving keyboard Up/Down/Left/Right arrow navigation (`onMoveCommand`) while removing the focus box.
- **Verification:** Re-captured all 14 PNGs inside `hb-handout-shots` and visually re-inspected `settings-general`, `settings-members`, and `settings-diagnostics` in Light and Dark: the blue focus ring is completely gone and the `Tenant Status` modal sheet renders cleanly.

## Green run

```
Command: swift build --package-path mac
Exit: 0
Output:
Build complete! (7,57 secs)
Verdict: PASS
```

```
Command: swift test --package-path mac
Exit: 0
Output:
Executed 519 tests, with 0 failures (0 unexpected) in 10.405 (10.456) seconds
Verdict: PASS
```

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
== build HandoutBarCore at v0.10.0
== decode 10 fixtures with the v0.10.0 decoder
10/10 fixtures decoded ok
Verdict: PASS
```

```
Command: bash scripts/check.sh
Exit: 0
Output:
owners: 18 paths, all have a row
secret-scan: 1018 tracked files, no secret found
pr-shape: 0 failed
check-no-tenant-leak: PASS (1018 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 102 sections, 3 shards, each section in exactly one
swift test: Executed 519 tests, with 0 failures (0 unexpected) in 9.689 (9.734) seconds
check: all clear
Verdict: PASS
```

## Negative control

Temporarily renamed `case "diag":` to `case "diag_broken":` in `mac/Sources/HandoutBar/Settings/ShotsHooks.swift`, ran `swift test --package-path mac --filter ShotsFixtureTests`, confirmed it went red, restored the line, and confirmed green again.

```
Command: swift test --package-path mac --filter ShotsFixtureTests   (with case "diag": broken)
Exit: 1
Output:
Test Suite 'ShotsFixtureTests' failed
Executed 6 tests, with 2 failures (0 unexpected) in 2.445 (2.445) seconds
Verdict: RED, as expected
```

Restoring `case "diag":` returned `ShotsFixtureTests` to `Executed 6 tests, with 0 failures (0 unexpected)`. This proves `ShotsFixtureTests` catches any drift between `.shot` capture scripts and `ShotsHooks.swift`.

## Rollback

Revert this PR commit. The in-process capture code lives strictly behind `#if DEBUG` and `SHOTS_INPROCESS=1` (never compiled in Release builds and never altering default `mac/shots.sh` behavior), and the sidebar focus-ring suppression is a 1-line modifier in `SettingsRootView.swift`.
