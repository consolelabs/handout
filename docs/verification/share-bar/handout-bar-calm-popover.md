# Proof of done: handout-bar-calm-popover

Date: 2026-12-08
Branch: feat/handout-bar-calm-popover
Change: the Handout Bar menu-bar popover (`mac/Sources/HandoutBar/Popover/`, `mac/Sources/HandoutBarCore/Popover/`) becomes a calm single column, 332 pt wide, under 480 pt tall, with no scroll view.

What the popover now holds, top to bottom:

```
 o s.example.com                Admin · R2     header: status dot, host, role and storage tag
 +--------------------------------------+
 | v  Drop a file or folder to share    |      always-visible drop strip, click opens the picker
 +--------------------------------------+
 Recent
   report.pdf            this Mac  1d          at most 4 rows, click copies, "Copied" flash
   ...
 Share File or Folder...            ⌘N         grouped menu rows, shortcut right-aligned
 All Links...                       ⌘K
 Members & Invites...              ⇧⌘M
 Settings...                        ⌘,
 ----------------------------------------
 Ready · 12 active · Cloudflare R2             one footer line; with attention:
                                               "12 active · Cloudflare R2     * 2 need a look"
```

Only shipped CLI verbs are bound: `handout state` (read), `handout add <path>` (publish), `handout refresh <id>`, `handout rm <id>` (row menu, unchanged). No `doctor`, `reconcile`, `extend` or `add --stdin`.

## Green run

Run in the branch worktree on the Mac Mini at the final commit. Nothing was clicked on the desktop: the visual checks use the app's own offscreen render hook (no pointer or key input).

```
Command: swift build --package-path mac --scratch-path <fresh scratch dir>
Exit: 0
Output (warnings and the last line; the scratch dir was empty, so every file compiled):
PopoverController.swift:211:23: warning: conformance of 'NSEvent' to 'Sendable' is unavailable
PopoverController.swift:214:23: warning: conformance of 'NSEvent' to 'Sendable' is unavailable
Settings/MembersPane.swift:155:13: warning: initialization of immutable value 'height' was never used
Build complete! (11,60 secs)
Verdict: PASS
```

The three warnings are in `PopoverController.swift` and `Settings/MembersPane.swift`. This change does not touch either file: `git diff main` on both is empty. It adds no warning.

```
Command: swift test --package-path mac
Exit: 0
Output:
Executed 494 tests, with 0 failures (0 unexpected) in 9.447 (9.480) seconds
Verdict: PASS
```

470 tests existed before; 24 are new (`CalmPopoverTests`), 494 in all, 0 failures.

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
== build HandoutBarCore at v0.10.0
== decode 10 fixtures with the v0.10.0 decoder
ok   Tests/HandoutBarCoreTests/Fixtures/profiles.json (2 profiles)
ok   Tests/HandoutBarCoreTests/Fixtures/profiles-tenant.json (3 profiles)
ok   Tests/HandoutBarCoreTests/Fixtures/state.json (1 profile)
ok   Tests/HandoutBarCoreTests/Fixtures/state-full.json (1 profile)
ok   Tests/fixtures/scenarios/admin/profiles.json (3 profiles)
ok   Tests/fixtures/scenarios/calm/profiles.json (1 profile)
ok   Tests/fixtures/scenarios/firstrun/profiles.json (1 profile)
ok   Tests/fixtures/scenarios/member/profiles.json (1 profile)
ok   <tmp>/live/profiles.json (3 profiles)
ok   <tmp>/live/state.json (1 profile)
Verdict: PASS
```

```
Command: bash scripts/check.sh
Exit: 0
Output (trimmed to the closing lines of each gate):
owners: 18 paths, all have a row
secret-scan: 1005 tracked files, no secret found
pr-shape: 0 failed
check-no-tenant-leak: PASS (1005 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 102 sections, 3 shards, each section in exactly one
swift test: Executed 494 tests, with 0 failures (0 unexpected)
check: all clear
Verdict: PASS
```

### What the new tests pin

| Area | Tests |
|---|---|
| Cap and height | `maxRecent == 4`, `maxHeight <= 480`, `worstCaseHeight <= maxHeight`; every state the slots allow fits (4 rows under the one-line footer, 3 under a failure footer); 5 rows, or 4 under a failure footer, would not fit; the budget row height equals the token row the view draws; slice of 0, 1, 4 and 10 links; a General count of 5, 8 or 12 still shows 4; a smaller count still applies; links that answer sort before ones that do not |
| Slots | uploads and recents share the slots; nine uploads never grow the popover; a failure footer takes one slot |
| Footer | `Ready · 12 active · Cloudflare R2`, `Ready · 3 active · Local Mac`, `Ready · 1 active · Quick tunnel`, 0 links; attention drops `Ready` and adds `N need a look`; negative count is no attention; storage derived from the CLI's own keys; a down tunnel or stopped service never reads `Ready`; `active` counts only links that answer (revoked, paused, offline and expired do not) |
| Header | `Admin · R2`, `Owner · Local`, `Member · Local`, `Quick link · Tunnel` |
| Menu | titles, `⌘N` `⌘K` `⇧⌘M` `⌘,`, no collision, no unshipped verb in a title |
| Routing | `Members & Invites` falls back to Settings > Members and the attention link to All Links when the optional handlers are `nil`; each goes to its dedicated handler when set |

### Existing assertions updated (every one)

These asserted the old scrolling list, the old region order or the old footer words. The rest of the 470 are untouched.

| Test | Was | Now |
|---|---|---|
| `PopoverViewModelTests.testTheViewModelListsHeader...` (renamed `...HeaderDropStripListMenuFooterInOrder`) | regions `[header, search, scope, list, showAll, footer]`, `showAllTitle == "Show all 7 links…"`, `footer.text == "All links answer"` | regions `[header, dropStrip, list, menu, footer]`, `footer.text == "Ready"`, `proof.attention == 0` |
| `testScopeIsHiddenWhenEveryLinkIsOwn` | asserted the old region list without `scope` | that line removed; the "hidden control never filters" assertion stays |
| `testNoMatchSaysSoAndAnEmptyTenantHasItsOwnSentence` | `showAllTitle == nil`, old regions for an empty tenant | `proof.activeCount == 0` |
| `testCapFollowsGeneral` (renamed `testTheCalmPopoverShowsFourWhateverGeneralHolds`) | 8, 5 and 12 rows for General's 8, 5 and 12; `Show all 14 links…` | 4 rows for all three; `proof.activeCount == 14` |
| `testExpiredNeverInTheMenu` | `showAllTitle == "Show all 3 links…"` | `proof.activeCount == 1` (an expired link is not active) |
| `ScenarioFixtureTests.testAdminScenarioShowsTeamAndTheOthersLinks` | 5 rows in Team scope | 4 rows (the cap) and `proof.activeCount == 2` (only links that answer count) |

### Look and height, measured

One offscreen render per theme through the DEBUG hook with `popover-b-shots.sh`, which takes no pointer or key input. Two scratch copies of that script (not committed) swapped the scenario fixture and passed `-HandoutBarShotsMenuRow`; the repo script is unchanged. Rendered size in points (pixels divided by 2), light and dark both rendered:

| Scene | Size |
|---|---|
| 3 recent links, nothing to look at | 332 x 402 |
| 4 recent links (the full popover) | 332 x 442 |
| 1 upload placeholder and 3 recent links (four slots full) | 332 x 442 |
| a failed publish: failure footer with its next step, 3 recent links | 332 x 422 |
| the row menu open on the 4th (last) row | 332 x 467.5 |
| 1 link, 4 need a look (amber dot, `4 need a look` link) | 332 x 322 |

All are under 480 pt with no scroll view. The four Quick Look scenes (`ql-pdf`, `ql-folder`, `ql-port`, `ql-cloud`) also render, so the screenshot helper still reaches every row. The images are not committed (this change may touch only the proof note).

## Negative control

The work is committed first, one thing is broken, the tests run, then `git checkout -- <file>` restores it and the tests run again. All three break `mac/Sources/HandoutBarCore/Popover/CalmPopover.swift`.

Control A: raise the recent cap from 4 to 5 (`public static let maxRecent = 5`).

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 1
Output (5 of the 14 failure lines, paths trimmed):
CalmPopoverTests.swift:54: error: testAGeneralCountAboveFourNeverRaisesTheCapAndASmallerOneStillApplies: XCTAssertEqual failed: ("5") is not equal to ("4")
CalmPopoverTests.swift:88: error: testATallFailureFooterTakesOneSlot: XCTAssertEqual failed: ("[0, 4]") is not equal to ("[0, 3]")
CalmPopoverTests.swift:31: error: testTheCapIsFourAndTheBudgetIsUnder480: XCTAssertEqual failed: ("5") is not equal to ("4")
CalmPopoverTests.swift:34: error: testTheCapIsFourAndTheBudgetIsUnder480: XCTAssertLessThanOrEqual failed: ("513.0") is greater than ("480.0")
CalmPopoverTests.swift:68: error: testTheViewModelShowsFourRowsWhateverGeneralSays: XCTAssertEqual failed
Executed 24 tests, with 14 failures (0 unexpected) in 0.095 (0.097) seconds
Verdict: RED, as expected
```

Why this proves the check: a fifth row takes the height to 513 pt, over the 480 pt contract, and the slice, view model and slot tests all see five rows.

Control B: suppress the attention escalation (`attentionText` returns `nil` always).

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 1
Output (all 3 failure lines, paths trimmed):
CalmPopoverTests.swift:118: error: testAttentionEscalatesWithACountAndDropsReady: XCTAssertEqual failed: ("nil") is not equal to ("Optional("3 need a look")")
CalmPopoverTests.swift:120: error: testAttentionEscalatesWithACountAndDropsReady: XCTAssertEqual failed: ("nil") is not equal to ("Optional("1 need a look")")
CalmPopoverTests.swift:161: error: testTheViewModelBuildsTheProofFromTheTenant: XCTAssertEqual failed: ("nil") is not equal to ("Optional("2 need a look")")
Executed 24 tests, with 3 failures (0 unexpected) in 0.097 (0.099) seconds
Verdict: RED, as expected
```

Why this proves the check: with the link suppressed, a tenant with attention items shows only the quiet line, the failure the footer exists to prevent. The formatter test and the view-model test both catch it.

Control C: a failure footer no longer takes a slot (`slotCount` returns `maxRecent` always).

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 1
Output (all 4 failure lines, paths trimmed):
CalmPopoverTests.swift:88: error: testATallFailureFooterTakesOneSlot: XCTAssertEqual failed: ("[0, 4]") is not equal to ("[0, 3]")
CalmPopoverTests.swift:90: error: testATallFailureFooterTakesOneSlot: XCTAssertEqual failed: ("[2, 2]") is not equal to ("[2, 1]")
CalmPopoverTests.swift:92: error: testATallFailureFooterTakesOneSlot: XCTAssertEqual failed: ("[4, 0]") is not equal to ("[3, 0]")
CalmPopoverTests.swift:34: error: testTheCapIsFourAndTheBudgetIsUnder480: XCTAssertLessThanOrEqual failed: ("513.0") is greater than ("480.0")
Executed 24 tests, with 4 failures (0 unexpected) in 0.133 (0.136) seconds
Verdict: RED, as expected
```

Why this proves the check: a failed publish with four rows would be 513 pt tall; the render above shows it at 422 pt with three.

After each `git checkout -- mac/Sources/HandoutBarCore/Popover/CalmPopover.swift`, the same command read:

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 0
Output:
Executed 24 tests, with 0 failures (0 unexpected) in 0.004 (0.005) seconds
Verdict: PASS
```

## Not proven

- The `⌘N`, `⌘K`, `⇧⌘M` and `⌘,` shortcuts fire from inside the open popover. They are SwiftUI `.keyboardShortcut` modifiers on the menu rows; the model that holds them is tested, the key delivery inside an `NSPopover` is not (no live click or key run on the desktop).
- The footer's attention link opens All Links when no `onOpenAllLinksAttention` handler is set, as specified. The in-popover needs-a-look screen (`IssuesView`, with Open, Remove and Copy request per line) is then no longer reachable from the footer, and All Links has no Attention filter yet. Until the dedicated route is wired, those per-line actions have no entry point. `PopoverRouting.attention` is the one place to flip that.
- General's "Recent links" (5, 8, 12) no longer changes the popover, which now always shows at most 4. The control lives in Settings, which this change may not touch.
- While files are being published or a failure footer is up, recents give way to fill the slots, so arrow-key focus can reach a recent row that is hidden at that moment.
- The scripted fixtures `mac/Tests/fixtures/popover/steps/calm-popover.steps` and `search.steps` look for `show-all` and `search`, which the calm popover no longer has. They drive a live desktop and are not part of `swift test` or CI; they need a follow-up in `mac/Tests/fixtures/`.
- The design parity compare (`popover-b-parity.sh`) targets the older 340 pt popover and was not re-run.

## Rollback

Revert the squash commit. No CLI verb, state key, wire format or stored preference changes: `RecentLinkCount` and `PopoverScope.<profile>` are still read the same way, and the popover just stops using the count above 4.
