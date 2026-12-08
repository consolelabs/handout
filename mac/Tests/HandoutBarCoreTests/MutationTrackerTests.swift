import XCTest
@testable import HandoutBarCore

/// F3: overlapping `performMutation` calls share one Working header and one Stop
/// Waiting timer; the first finisher must not clear either while another mutation is
/// still queued or running.
final class MutationTrackerTests: XCTestCase {
    /// The audit's bug: the first of two overlapping mutations ending cleared `working`
    /// and killed the second's Stop Waiting timer.
    func testWorkingSurvivesTheFirstOfTwoOverlappingMutationsEnding() {
        var tracker = MutationTracker()
        let a = tracker.begin(isAdd: false, gated: false)
        let b = tracker.begin(isAdd: true, gated: false)
        XCTAssertTrue(tracker.inFlight)
        XCTAssertEqual(tracker.working, .plain)

        tracker.end(a)
        XCTAssertTrue(tracker.inFlight, "B is still in flight")
        XCTAssertNotNil(tracker.working, "Working must stay while a mutation runs")

        tracker.end(b)
        XCTAssertFalse(tracker.inFlight)
        XCTAssertNil(tracker.working)
    }

    /// Stop Waiting's confirm names the verb the queue is running: the oldest flight
    /// whose `run` has not returned yet, even after the earlier flight's post-read begins.
    func testRunningIsAddFollowsTheJobTheQueueIsRunning() {
        var tracker = MutationTracker()
        let a = tracker.begin(isAdd: false, gated: false)
        let b = tracker.begin(isAdd: true, gated: false)
        XCTAssertFalse(tracker.runningIsAdd, "A (not an add) is the running verb")

        tracker.runReturned(a)
        XCTAssertTrue(tracker.runningIsAdd, "A's verb exited; B's is the running job")

        tracker.end(a)
        XCTAssertTrue(tracker.runningIsAdd, "B still runs while A's post-read ends")
    }

    /// The gated header wins while any gated `add --access` is in flight and falls back
    /// to plain Working for the rest.
    func testGatedHeaderWhileAnyGatedAddIsInFlight() {
        var tracker = MutationTracker()
        _ = tracker.begin(isAdd: false, gated: false)
        let gated = tracker.begin(isAdd: true, gated: true)
        XCTAssertEqual(tracker.working, .gatedAdd)
        tracker.end(gated)
        XCTAssertEqual(tracker.working, .plain)
    }

    /// Mutations can end out of order (post-reads race); ending one removes only itself.
    func testEndingRemovesOnlyItsOwnFlight() {
        var tracker = MutationTracker()
        let a = tracker.begin(isAdd: false, gated: false)
        let b = tracker.begin(isAdd: true, gated: true)
        tracker.end(b)
        XCTAssertTrue(tracker.inFlight)
        XCTAssertEqual(tracker.working, .plain, "only the gated flight ended")
        tracker.end(a)
        XCTAssertFalse(tracker.inFlight)
    }
}
