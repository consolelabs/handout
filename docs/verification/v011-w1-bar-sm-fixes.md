# Proof of done: v011-w1-bar-sm-fixes

2026-12-07, branch `fix/v011-bar-sm-and-hits`.

The PR fixes the four P1 Handout Bar state-machine races from the Phase 2B audit (`docs/research/2026-12-07-handout-bar-sm-audit.md`): F1 quit-time undo commits no longer chain behind a busy `MutationQueue` (new `QuitCommit`), F2 `SetupWindowModel` tickets each run with `RunCounter` so a stale completion cannot clobber a rerun, F3 `MutationTracker` reference-counts in-flight mutations so the first finisher cannot clear Working or Stop Waiting state, and F4 `PostAddMatch` picks the post-add row by name preferring the viewer's own row across a poll window that covers the 20 s `profiles` read. It also surfaces the `handout hits` line in the popover row menu for own machine links via `HitsLine` (#92). Each defect has failing-first Swift tests in `mac/Tests/ShareBarCoreTests/` (they went RED as build failures before the types existed, then GREEN).

## Recorded run

Command: `bash scripts/check.sh`
Exit: 0
Output: (trimmed to the summary lines; the run covers owners, secret-scan, pr-shape, check-no-tenant-leak, features-sync, bash 3.2 parse, shellcheck, shard-check and swift test)
check-no-tenant-leak: PASS (972 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 87 sections, 3 shards, each section in exactly one
Executed 447 tests, with 0 failures (0 unexpected) in 9.446 (9.471) seconds
swift test: Executed 447 tests, with 0 failures (0 unexpected) in 9.446 (9.471) seconds
check: all clear
Verdict: PASS

## Negative control

The thing broken: `MutationTracker.end(_:)` was reverted from removing only its own flight (`flights.removeAll { $0.id == id }`) to clearing every flight (`flights.removeAll()`), the F3 bug the audit reported. The run below fails because the new `MutationTrackerTests` pin the per-flight guard: overlapping mutations lose their Working header and Stop Waiting state early. (`pr-shape` also fails on this run only because this proof file was not committed yet; the swift test failure is the proof.)

Command: `bash scripts/check.sh` (after `sed -i '' 's/flights.removeAll { \$0.id == id }/flights.removeAll()/' mac/Sources/ShareBarCore/MutationTracker.swift`)
Exit: 1
Output: (trimmed to the failure lines)
Test Case '-[ShareBarCoreTests.MutationTrackerTests testEndingRemovesOnlyItsOwnFlight]' failed (0.115 seconds).
Test Case '-[ShareBarCoreTests.MutationTrackerTests testGatedHeaderWhileAnyGatedAddIsInFlight]' failed (0.000 seconds).
Test Case '-[ShareBarCoreTests.MutationTrackerTests testRunningIsAddFollowsTheJobTheQueueIsRunning]' failed (0.000 seconds).
Test Case '-[ShareBarCoreTests.MutationTrackerTests testWorkingSurvivesTheFirstOfTwoOverlappingMutationsEnding]' failed (0.000 seconds).
Executed 447 tests, with 6 failures (0 unexpected) in 10.146 (10.171) seconds
== Handout Bar (swift test): FAILED
check: 2 failed
Verdict: RED, as expected

This proves the check: reverting the per-flight guard makes the new F3 tests fail inside `bash scripts/check.sh`, so the green run above is not vacuous.

Restored with `git checkout -- mac/Sources/ShareBarCore/MutationTracker.swift`, then:

Command: `bash scripts/check.sh`
Exit: 0
Output:
Executed 447 tests, with 0 failures (0 unexpected)
check: all clear
Verdict: PASS

## Not proven

- The hits line's placement in the row menu is covered by `HitsLine` unit tests and the store/view wiring, not by a rendered screenshot.
- F4's multi-member ordering is proven by `PostAddMatch` unit cases, not against a live multi-member tenant.
- F1's quit bound is proven by `QuitCommit` running argvs directly off the queue; a real `applicationWillTerminate` race window was not replayed in the app.

## Rollback

Nothing deployed or stateful: this is app code and tests behind a PR, so no rollback section applies.
