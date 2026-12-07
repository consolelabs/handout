import XCTest
@testable import HandoutBarCore

/// F2: a cancelled or superseded run's late async result must never write state over a
/// live run (`SetupWindowModel` reruns Set Up before the old job's block lands).
final class RunCounterTests: XCTestCase {
    /// A run that was never abandoned answers its own completion.
    func testLiveRunAcceptsItsResult() {
        var runs = RunCounter()
        let ticket = runs.begin()
        XCTAssertTrue(runs.current(ticket))
    }

    /// Cancel with no rerun: the killed job's late result is dropped, so it cannot
    /// overwrite the cancelled-state message or fire `onFinished`.
    func testAbandonedRunRejectsItsLateResult() {
        var runs = RunCounter()
        let ticket = runs.begin()
        runs.abandon()
        XCTAssertFalse(runs.current(ticket))
    }

    /// The audit's sequence: cancel, Set Up again, then the old job's block lands. The
    /// old ticket is stale while the new run's still applies.
    func testStaleResultDoesNotClobberARerun() {
        var runs = RunCounter()
        let first = runs.begin()
        runs.abandon()
        let second = runs.begin()
        XCTAssertFalse(runs.current(first), "run 1's late result must not write over run 2")
        XCTAssertTrue(runs.current(second))
    }

    /// Two abandoned runs in a row leave only the newest ticket live.
    func testEachBeginSupersedesThePreviousRun() {
        var runs = RunCounter()
        let first = runs.begin()
        let second = runs.begin()
        XCTAssertFalse(runs.current(first))
        XCTAssertTrue(runs.current(second))
    }
}
