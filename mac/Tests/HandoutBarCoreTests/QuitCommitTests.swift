import XCTest
@testable import HandoutBarCore

/// F1: the quit-time undo commit must reach the CLI even while `MutationQueue` is busy;
/// pending removes chained behind an in-flight verb (a gated `add --access` can wait on
/// the server for minutes) are silently dropped when the process exits.
final class QuitCommitTests: XCTestCase {
    override func tearDown() {
        unsetenv("SHARE_BIN")
        super.tearDown()
    }

    /// A sleeping verb stands in for a gated add holding the queue. The commit writes
    /// its marker while that verb is still in flight: had the removes been queued, the
    /// marker could only land after `busy-done`.
    func testCommitRunsPendingRemovesBesideABusyQueue() async throws {
        setenv("SHARE_BIN", "/bin/sh", 1)
        let dir = try makeTempDir()
        let logPath = dir.appendingPathComponent("quit.log").path
        let queue = MutationQueue()

        let busy = Task { await queue.run(["-c", "sleep 3; echo busy-done >> \"\(logPath)\""]) }
        var token: JobToken?
        for _ in 0..<100 where token == nil {
            token = await queue.currentJob()
            if token == nil { try await Task.sleep(nanoseconds: 20_000_000) }
        }
        guard token != nil else { return XCTFail("the busy verb never reached the running state") }

        await QuitCommit.run([["-c", "echo removed >> \"\(logPath)\""]])

        let contents = (try? String(contentsOfFile: logPath, encoding: .utf8)) ?? ""
        XCTAssertTrue(contents.contains("removed"), "the pending remove must land before the busy verb ends")
        XCTAssertFalse(contents.contains("busy-done"), "the remove ran while the queued verb was still running")

        await busy.value // let the sleep end inside the test, not after it
    }

    /// Several pending removes run in order, as `.close` commits them.
    func testCommitsEveryArgvInOrder() async throws {
        setenv("SHARE_BIN", "/bin/sh", 1)
        let dir = try makeTempDir()
        let logPath = dir.appendingPathComponent("order.log").path
        await QuitCommit.run([
            ["-c", "echo first >> \"\(logPath)\""],
            ["-c", "echo second >> \"\(logPath)\""],
        ])
        let contents = try String(contentsOfFile: logPath, encoding: .utf8)
        XCTAssertEqual(contents, "first\nsecond\n")
    }
}
