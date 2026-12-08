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

Run in the branch worktree on the Mac Mini. Nothing was clicked on the desktop: the one visual check is the app's own offscreen render hook (no pointer or key input).

```
Command: swift build --package-path mac
Exit: 0
Output:
Build complete!
Verdict: PASS
```

Two compiler warnings print in that build and neither is in a file this change touches: `PopoverController.swift:211` and `:214` (`NSEvent` is not `Sendable`) and `Settings/MembersPane.swift:155` (an unused `height`). They are on `main` too. This change adds none.

```
Command: swift test --package-path mac
Exit: 0
Output:
Executed 489 tests, with 0 failures (0 unexpected) in 9.859 (9.910) seconds
Verdict: PASS
```

470 tests existed before; 19 are new (`CalmPopoverTests`), 489 total, 0 failures.

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 0
Output:
Executed 19 tests, with 0 failures (0 unexpected) in 0.003 (0.005) seconds
Verdict: PASS
```

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
== build HandoutBarCore at v0.10.0
== decode 10 fixtures with the v0.10.0 decoder
10 lines read "ok ..." (4 scenario fixtures, 4 state fixtures, the live profiles.json and state.json)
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
swift test: Executed 489 tests, with 0 failures (0 unexpected)
check: all clear
Verdict: PASS
```

### What the new tests pin

| Area | Tests |
|---|---|
| Cap and height | `maxRecent == 4`, `maxHeight <= 480`, `worstCaseHeight <= maxHeight` (465 pt), slice of 0, 1, 4 and 10 links, a General count of 5, 8 or 12 still shows 4, a smaller count still applies, links that answer sort before ones that do not |
| Slots | uploads and recents share four slots; nine uploads never grow the popover |
| Footer | `Ready · 12 active · Cloudflare R2`, `Ready · 3 active · Local Mac`, `Ready · 1 active · Quick tunnel`, 0 links, attention drops `Ready` and adds `N need a look`, negative count is no attention, storage derived from the CLI's own keys |
| Header | `Admin · R2`, `Owner · Local`, `Member · Local`, `Quick link · Tunnel` |
| Menu | titles, `⌘N` `⌘K` `⇧⌘M` `⌘,`, no collision, no unshipped verb in a title |
| Routing | `Members & Invites` falls back to Settings > Members and the attention link to the needs-a-look screen when the optional handlers are `nil`; each goes to its dedicated handler when set |

### Existing assertions updated (every one)

These asserted the old scrolling list, the old region order or the old footer words. The rest of the 470 are untouched.

| Test | Was | Now |
|---|---|---|
| `PopoverViewModelTests.testTheViewModelListsHeader...` (renamed `...HeaderDropStripListMenuFooterInOrder`) | regions `[header, search, scope, list, showAll, footer]`, `showAllTitle == "Show all 7 links…"`, `footer.text == "All links answer"` | regions `[header, dropStrip, list, menu, footer]`, `footer.text == "Ready"`, `proof.attention == 0` |
| `testScopeIsHiddenWhenEveryLinkIsOwn` | asserted the old region list without `scope` | that line removed; the "hidden control never filters" assertion stays |
| `testNoMatchSaysSoAndAnEmptyTenantHasItsOwnSentence` | `showAllTitle == nil`, old regions for an empty tenant | `proof.activeCount == 0` |
| `testCapFollowsGeneral` (renamed `testTheCalmPopoverShowsFourWhateverGeneralHolds`) | 8, 5 and 12 rows for General's 8, 5 and 12; `Show all 14 links…` | 4 rows for all three; `proof.activeCount == 14` |
| `testExpiredNeverInTheMenu` | `showAllTitle == "Show all 3 links…"` | `proof.activeCount == 1` (an expired link is not active) |
| `ScenarioFixtureTests.testAdminScenarioShowsTeamAndTheOthersLinks` | 5 rows in Team scope | `proof.activeCount == 5` and 4 rows |

### Look and height, measured

One offscreen render per theme through the DEBUG hook, `mac/Tests/fixtures/popover/popover-b-shots.sh`, which takes no pointer or key input. Rendered size in points (pixels divided by 2):

| Scene | Size |
|---|---|
| 3 recent links, nothing to look at | 332 x 402 |
| 1 upload placeholder and 3 recent links (the four slots full) | 332 x 442 |
| 1 link, 4 need a look (amber dot and link in the footer) | 332 x 322 |

All three are under 480 pt with no scroll view. Light and dark both rendered. The images are not committed (this change may touch only the proof note).

## Negative control

The work is committed first, one thing is broken, the tests run, then `git checkout -- <file>` restores it and the tests run again.

Control A: raise the recent cap from 4 to 5 in `mac/Sources/HandoutBarCore/Popover/CalmPopover.swift` (`public static let maxRecent = 5`).

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 1
Output (trimmed, 5 of 11 failure lines shown):
CalmPopoverTests.swift:31: error: testTheCapIsFourAndTheBudgetIsUnder480 : XCTAssertEqual failed: ("5") is not equal to ("4")
CalmPopoverTests.swift:34: error: testTheCapIsFourAndTheBudgetIsUnder480 : XCTAssertLessThanOrEqual failed: ("505.0") is greater than ("480.0")
CalmPopoverTests.swift:41: error: testRecentSliceCapsEmptyOneFourAndTen : XCTAssertEqual failed
CalmPopoverTests.swift:60: error: testTheViewModelShowsFourRowsWhateverGeneralSays : XCTAssertEqual failed
CalmPopoverTests.swift:73: error: testPlaceholdersAndRecentsShareTheFourSlots : XCTAssertEqual failed: ("[5, 0]") is not equal to ("[4, 0]")
Executed 19 tests, with 11 failures (0 unexpected) in 0.104 (0.106) seconds
Verdict: RED, as expected
```

Why this proves the check: a fifth row takes the height budget to 505 pt, over the 480 pt contract, and the slice, view model and slot tests all see five rows.

After `git checkout -- mac/Sources/HandoutBarCore/Popover/CalmPopover.swift`:

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 0
Output:
Executed 19 tests, with 0 failures (0 unexpected) in 0.003 (0.005) seconds
Verdict: PASS
```

Control B: suppress the attention escalation (`attentionText` returns `nil` always).

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 1
Output (trimmed):
CalmPopoverTests.swift:101: error: testAttentionEscalatesWithACountAndDropsReady : XCTAssertEqual failed: ("nil") is not equal to ("Optional("3 need a look")")
CalmPopoverTests.swift:103: error: testAttentionEscalatesWithACountAndDropsReady : XCTAssertEqual failed: ("nil") is not equal to ("Optional("1 need a look")")
CalmPopoverTests.swift:118: error: testTheViewModelBuildsTheProofFromTheTenant : XCTAssertEqual failed: ("nil") is not equal to ("Optional("2 need a look")")
Executed 19 tests, with 3 failures (0 unexpected) in 0.092 (0.093) seconds
Verdict: RED, as expected
```

Why this proves the check: with the link suppressed, a tenant with attention items shows only the quiet line, which is the failure the footer exists to prevent. Both the formatter test and the view-model test catch it.

After `git checkout -- mac/Sources/HandoutBarCore/Popover/CalmPopover.swift`:

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 0
Output:
Executed 19 tests, with 0 failures (0 unexpected) in 0.003 (0.005) seconds
Verdict: PASS
```

## Not proven

- The `⌘N`, `⌘K`, `⇧⌘M` and `⌘,` shortcuts fire from inside the open popover. They are SwiftUI `.keyboardShortcut` modifiers on the menu rows; the model that holds them is tested, the key delivery inside an `NSPopover` is not (no live click or key run on the desktop).
- Two behavior notes a reviewer should know:
  - The footer's attention link opens the existing needs-a-look screen when no `onOpenAllLinksAttention` handler is set, not All Links. That screen carries each line's action (Open, Remove, Copy request) and All Links has no Attention filter yet. Setting the handler switches it with no other change.
  - General's "Recent links" (5, 8, 12) no longer changes the popover, which now always shows at most 4. The control lives in Settings, which this change may not touch.
- While files are being published, the placeholders and the recents share the four slots, so arrow-key focus can reach a recent row that is hidden for that moment.
- A failure sentence with its next-step line grows the footer past 480 pt until the next toast. The resting layout and the upload state stay under it.
- The scripted fixtures `mac/Tests/fixtures/popover/steps/calm-popover.steps` and `search.steps` look for `show-all` and `search`, which the calm popover no longer has. They drive a live desktop and are not part of `swift test` or CI; they need a follow-up in `mac/Tests/fixtures/`.
- The design parity compare (`popover-b-parity.sh`) targets the older 340 pt popover and was not re-run.

## Rollback

Revert the squash commit. No CLI verb, state key, wire format or stored preference changes: `RecentLinkCount` and `PopoverScope.<profile>` are still read the same way, and the popover just stops using the count above 4.
