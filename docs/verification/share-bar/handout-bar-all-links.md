# Proof of done: handout-bar-all-links

- Date: 2026-12-08
- Branch: `feat/handout-bar-all-links-views`

Adds Reflex airy 2-column cards and Kiri compact grouped table views to the Handout Bar All Links window, along with a search-first Cmd+K bar, lightweight status filter pills (`All`, `Active`, `Attention`, `Expired`), a `Group by` (`Status | Owner`) segmented control, a `Cards | Table` segmented toggle, strict dashed amber attention outlines (`StrokeStyle(lineWidth: 1.5, dash: [5, 4])`) reserved for attention rows, and inline/hover quick-actions backed strictly by real shipped CLI verbs (`refresh`, `rm`).

## Green runs

### 1. Full Swift build (`HandoutBar` + `HandoutBarCore`)

```
Command: swift build --package-path mac
Exit: 0
Output:
Building for debugging...
Build complete! (2,77 secs)
Verdict: PASS
```

### 2. Full Swift test suite (`HandoutBarCoreTests`)

```
Command: swift test --package-path mac
Exit: 0
Output:
Test Suite 'AllLinksModelTests' passed at 2026-12-08 08:06:05.482.
	 Executed 10 tests, with 0 failures (0 unexpected) in 0.003 (0.003) seconds
Test Suite 'AllLinksReviewFixTests' passed at 2026-12-08 08:06:05.483.
	 Executed 1 test, with 0 failures (0 unexpected) in 0.000 (0.000) seconds
Test Suite 'AllLinksViewsModelTests' passed at 2026-12-08 08:06:05.483.
	 Executed 7 tests, with 0 failures (0 unexpected) in 0.001 (0.002) seconds
(trimmed 459 other passing test cases)
Test Suite 'All tests' passed at 2026-12-08 08:06:15.024.
	 Executed 477 tests, with 0 failures (0 unexpected) in 9.515 (9.545) seconds
Verdict: PASS
```

### 3. v0.10.0 compatibility fixtures

```
Command: bash mac/compat-check.sh v0.10.0
Exit: 0
Output:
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
ok   <temp>/live/profiles.json (3 profiles)
ok   <temp>/live/state.json (1 profile)
Verdict: PASS
```

### 4. Repository check suite

```
Command: bash scripts/check.sh
Exit: 0
Output:
owners: 18 paths, all have a row
secret-scan: 1004 tracked files, no secret found
pr-shape: all checks passed
check-no-tenant-leak: PASS (1004 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 102 sections, 3 shards, each section in exactly one
swift test: Executed 477 tests, with 0 failures (0 unexpected)
Verdict: PASS
```

## Negative control

### Negative control A: Break strict attention classification

Broke `needsAttention` in `mac/Sources/HandoutBarCore/AllLinksModel.swift` so every non-expired link (including healthy active links) was marked as attention (`let needsAttention = !expired`).

```
Command: swift test --package-path mac --filter AllLinksViewsModelTests
Exit: 1
Output:
Test Case '-[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition]' started.
mac/Tests/HandoutBarCoreTests/AllLinks/AllLinksViewsModelTests.swift:97: error: -[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition] : XCTAssertEqual failed: ("Optional(0)") is not equal to ("Optional(2)")
mac/Tests/HandoutBarCoreTests/AllLinks/AllLinksViewsModelTests.swift:98: error: -[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition] : XCTAssertEqual failed: ("Optional(5)") is not equal to ("Optional(3)")
mac/Tests/HandoutBarCoreTests/AllLinks/AllLinksViewsModelTests.swift:120: error: -[HandoutBarCoreTests.AllLinksViewsModelTests testStatusGroupingPinsNeedsAttentionFirst] : XCTAssertEqual failed: ("["Needs Attention", "Expired"]") is not equal to ("["Needs Attention", "Active", "Expired"]")
Note: Some test targets reported failures:
  - HandoutBarCoreTests (XCTest)
Verdict: RED, as expected
```

Why this proves the check: marking a healthy active link as attention immediately fails the filter count and status-grouping tests. Restored with `git checkout` via `scripts/negctl.sh`; `swift test --package-path mac --filter AllLinksViewsModelTests` returned exit 0.

### Negative control B: Break status and search filter composition

Disabled query filtering in `mac/Sources/HandoutBarCore/AllLinksModel.swift` (`if false && !needle.isEmpty {`).

```
Command: swift test --package-path mac --filter AllLinksViewsModelTests/testStatusFilterAndSearchComposition
Exit: 1
Output:
Test Case '-[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition]' started.
mac/Tests/HandoutBarCoreTests/AllLinks/AllLinksViewsModelTests.swift:103: error: -[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition] : XCTAssertEqual failed: ("["soon01", "off001", "pau001"]") is not equal to ("["soon01"]")
mac/Tests/HandoutBarCoreTests/AllLinks/AllLinksViewsModelTests.swift:107: error: -[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition] : XCTAssertEqual failed: ("["soon01", "off001", "pau001"]") is not equal to ("["off001"]")
mac/Tests/HandoutBarCoreTests/AllLinks/AllLinksViewsModelTests.swift:113: error: -[HandoutBarCoreTests.AllLinksViewsModelTests testStatusFilterAndSearchComposition] : XCTAssertEqual failed: ("nil") is not equal to ("Optional("No links match.")")
Test Suite 'AllLinksViewsModelTests' failed: Executed 1 test, with 4 failures (0 unexpected)
Verdict: RED, as expected
```

Why this proves the check: dropping the search predicate fails all three query-composition assertions and the empty-state assertion. Restored with `git checkout` via `scripts/negctl.sh`; the test returned exit 0.

## Not proven

- Live GUI window rendering and pointer clicks on the host desktop were intentionally skipped (non-interactive headless verification only).
- Full live Cloudflare R2 / multi-member CLI end-to-end legs (`tests/e2e*.sh`) were not run because this PR only changes `mac/` SwiftUI views and `HandoutBarCore` pure models.

## Rollback

This change is purely client-side macOS UI and model code with no persistent state or schema migration. Revert the PR merge commit with `git revert <merge-sha>` to restore the previous flat All Links table view cleanly.
