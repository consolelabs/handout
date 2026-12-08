# Proof of done: handout-bar-integration-wiring

Date: 2026-12-08
Branch: feat/handout-bar-router-wiring-and-polish
Change: the calm popover's routes now reach the right window on the right tab, the review caveats of the three Handout Bar redesign PRs are closed, and the screenshot hooks and step files match the new UI so a capture run can take seven targets in light and dark.

Where each entry point lands now (`PopoverRouting` in HandoutBarCore decides, `AppRouter` only runs the value):

```
 menu row / shortcut                route (AppRoute)              window it opens
 ---------------------------------  ----------------------------  ---------------------------------
 Share File or Folder...   ⌘N       .filePicker                   the popover's own file picker
 All Links...              ⌘K       .allLinks(.all)               All links, All tab, search ready
 Members & Invites...     ⇧⌘M       .settings(.members)           Settings on Members
 Settings...               ⌘,       .settings(.general)           Settings on General
 footer "N need a look"             .allLinks(.attention)         All links, Needs a look tab
```

Before this change the attention link and the Members row went through two optional handlers (`onOpenAllLinksAttention`, `onOpenMembers`) that nothing set, so the attention link always opened the unfiltered list. Both handlers are gone; the route is a value, so a test can read it.

## Green run

Run in the branch worktree on the Mac Mini at the head commit. Nothing was launched or clicked: the app was only compiled and tested.

```
Command: swift build --package-path mac
Exit: 0
Output:
Build complete! (2,87 secs)
Verdict: PASS
```

```
Command: swift test --package-path mac
Exit: 0
Output:
Executed 519 tests, with 0 failures (0 unexpected) in 10.604 (10.659) seconds
Verdict: PASS
```

This change adds 13 tests: 3 for the dedupe, 4 for the routes and shortcuts (two older route tests were replaced), 2 for the window width and 6 for the fixture cross-check.

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
== decode 10 fixtures with the v0.10.0 decoder
ok   mac/Tests/HandoutBarCoreTests/Fixtures/profiles.json (2 profiles)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/profiles-tenant.json (3 profiles)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/state.json (1 profile)
ok   mac/Tests/HandoutBarCoreTests/Fixtures/state-full.json (1 profile)
ok   mac/Tests/fixtures/scenarios/admin/profiles.json (3 profiles)
ok   mac/Tests/fixtures/scenarios/calm/profiles.json (1 profile)
ok   mac/Tests/fixtures/scenarios/firstrun/profiles.json (1 profile)
ok   mac/Tests/fixtures/scenarios/member/profiles.json (1 profile)
ok   <tmp>/live/profiles.json (3 profiles)
ok   <tmp>/live/state.json (1 profile)
Verdict: PASS
```

```
Command: /bin/bash -n mac/shots.sh && shellcheck mac/shots.sh mac/Tests/fixtures/settings/run-shots.sh mac/Tests/fixtures/settings/bin/share
Exit: 0
Output: (empty)
Verdict: PASS
```

```
Command: bash scripts/check.sh
Exit: 0
Output:
secret-scan: 1010 tracked files, no secret found
check-no-tenant-leak: PASS (1010 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 102 sections, 3 shards, each section in exactly one
swift test: Executed 519 tests, with 0 failures (0 unexpected) in 9.773 (9.809) seconds
check: all clear
Verdict: PASS
```

The gap-ID tags are out of `mac/Sources/` (22 comment lines, nine of them outside the Popover, Settings and AllLinks folders):

```
Command: git grep -nE '(^|[^A-Za-z0-9_])G[1-9]([^A-Za-z0-9_]|$)' mac/Sources/ ; git grep -c -P '\bG[1-9]\b' mac/Sources/
Exit: 1 and 1 (git grep exits 1 when nothing matches)
Output: (empty, both)
Verdict: PASS
```

The `\b` form with `-E` (the one in the task text) prints nothing on macOS even when tags exist, because the system regex has no `\b`. Before the edit it still printed nothing while the portable form listed 22 lines, so the check above uses the portable form and `-P`.

### Failing first

The double-click test was written before the guard. It compiled against the old API and failed on the assertion:

```
Command: swift test --package-path mac --filter RowActionsTests   (before the guard)
Exit: 1
Output:
RowActionsTests.swift:142: error: testADoubleClickOnRemoveKeepsOneUndoAndOneRmCall : XCTAssertNil failed: "PopoverState(... pending: [Undo(action: remove, ids: ["aaaaaa"], ...), Undo(action: remove, ids: ["aaaaaa"], ...)] ..." - the second click of a double click adds nothing
RowActionsTests.swift:159: error: testARowInAPendingBulkRemoveIsNotQueuedASecondTime : XCTAssertNil failed
Verdict: RED, as expected
```

### Fixtures against the app

`ShotsFixtureTests` reads the step files as text. It checks every `click` and `find` control against the string literals of `mac/Sources/HandoutBar` (an interpolation such as `\(row.id)` matches any text), every in-app hook step of the `.shot` files against `ShotsHooks`, the seven capture targets, and the rewritten search flow on the `admin` scenario (the query `design` leaves row `9d10aa`, `zz` leaves none).

```
Command: swift test --package-path mac --filter ShotsFixtureTests
Exit: 0
Output:
testEveryControlOfALivePopoverStepFileExistsInTheApp passed
testEveryHookStepOfAShotFileIsKnownToShotsHooks passed
testTheAdminScenarioSearchFlowFindsOneRowThenNone passed
testThePopoverFilesNoLongerLookForTheOldSearchAndShowAll passed
testTheRetiredStepFilesAreExactlyTheOnesNeedingTheMineTeamSwitch passed
testTheSevenCaptureTargetsExistAndDriveTheNewSurfaces passed
Executed 6 tests, with 0 failures (0 unexpected)
Verdict: PASS
```

The seven capture targets and the one command for each (light and dark both run; `mac/shots.sh targets` runs all seven):

| Target | Command | Driven by |
|---|---|---|
| popover-calm | `mac/Tests/fixtures/popover/run-shots.sh calm-popover` | real clicks on `status-item` |
| popover-row-menu | `mac/Tests/fixtures/popover/run-shots.sh row-menu-own` | real clicks on `more-c4c2a0` |
| all-links-cards | `mac/Tests/fixtures/settings/run-shots.sh all-links-cards` | hook `links,lmode:cards` |
| all-links-table | `mac/Tests/fixtures/settings/run-shots.sh all-links-table` | hook `links,lmode:table` |
| settings-general | `mac/Tests/fixtures/settings/run-shots.sh settings-general` | hook `tab:general` |
| settings-members | `mac/Tests/fixtures/settings/run-shots.sh settings-members` | hook `tab:members,mload` |
| settings-diagnostics | `mac/Tests/fixtures/settings/run-shots.sh settings-diagnostics` | hook `diag:tenant-status`, expects `status` in argv |

Files land as `<task>-<target>-<light|dark>.png`. `mac/shots.sh targets` sets the task to `handout-bar` and the folder to `docs/verification/share-bar/handout-bar`; `SHOTS_TASK` and `SHOTS_OUT` override both.

## Negative control

Each control commits first, breaks one thing with `scripts/negctl.sh`, shows the check red, restores with `git checkout`, and shows it green again.

Dedupe guard removed (the `pending.contains` line of `PopoverState.removing`):

```
Command: swift test --package-path mac --filter RowActionsTests
Exit: 1
Output:
Test Suite 'RowActionsTests' failed
Executed 14 tests, with 2 failures (0 unexpected)
Verdict: RED, as expected
```

Attention link routed to `.all` instead of `.attention` (`PopoverRouting.attention`):

```
Command: swift test --package-path mac --filter CalmPopoverTests
Exit: 1
Output:
Test Suite 'CalmPopoverTests' failed
Executed 26 tests, with 2 failures (0 unexpected)
Verdict: RED, as expected
```

Minimum window width put back to 780 (`AllLinksLayout.minWindowWidth`):

```
Command: swift test --package-path mac --filter AllLinksLayoutTests
Exit: 1
Output:
testTheMinimumWindowShowsTheWholeTableRow : XCTAssertGreaterThanOrEqual failed: ("780.0") is less than ("814.0") - no column clips at the minimum width
testTheMinimumWindowShowsTheWholeTableRow : XCTAssertGreaterThanOrEqual failed: ("780.0") is less than ("840.0")
Verdict: RED, as expected
```

A step file put back to a control the app lost (`find lq` changed to `find search` in `search.steps`):

```
Command: swift test --package-path mac --filter ShotsFixtureTests
Exit: 1
Output:
ShotsFixtureTests.swift:116: error: testThePopoverFilesNoLongerLookForTheOldSearchAndShowAll : XCTAssertFalse failed - search
Executed 6 tests, with 1 failure (0 unexpected)
Verdict: RED, as expected
```

Each of the four runs ended with the same line from `negctl.sh`: restored with `git checkout`, the tree is clean and the test is green again (exit 0). Each proves its check: the first two show the tests read the production code that routes and dedupes, the third shows the width test follows the real column widths, the fourth shows a stale control in a step file fails in `swift test` and not in a capture run.

## Not proven

- The shortcuts at runtime. ⌘N, ⌘K, ⇧⌘M and ⌘, are matched by `PopoverRouting.item(forKey:...)` (tested) and taken by the popover's key monitor, which only runs on a live desktop. The VM capture run is the first time a key reaches it. The app has no main menu (`LSUIElement`, no `NSMenu` of its own beyond the status item), so there is nothing to wire there.
- The look of the width fix and the footer. The Kiri row needs 814 pt (computed from the column widths); the window is at least 860 pt. No screenshot was taken here.
- The three step files that click `scope-team` or `scope-mine` (`admin-mine-team`, `copy-warning`, `row-menu-other`). The calm popover has no Mine and Team switch, so another member's link is not reachable in it. They are left as they were and `ShotsFixtureTests` pins them as the retired set; retiring or rewriting them is a decision for the owner.
- `docs/design/handout-bar-prototype.html` still shows a "Recent links in popover" row. It is the design source and is checked by the suite, so it is not edited here.
- General's "Menu shows" (My links or Team links) picks a scope the calm popover no longer shows. It is not changed here.

## Rollback

Revert the squash commit. The `RecentLinkCount` defaults key is untouched, so an older build reads it as before. Nothing else on disk or in the CLI changed.
