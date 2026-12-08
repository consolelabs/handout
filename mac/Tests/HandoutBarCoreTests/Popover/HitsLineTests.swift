import XCTest
@testable import HandoutBarCore

/// #92: the popover's row menu shows `handout hits <id>` for an own machine link, the
/// same answer the classic menu's hits item gave.
final class HitsLineTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func row(
        _ linkState: String?, own: Bool = true, role: String = "tenant_origin", servesHere: Bool = true,
        storage: String = "machine", origin: String? = nil
    ) -> RowModel {
        let share = makeShare(id: "c4c2a0", name: "notes.txt", url: "https://s.test/c4c2a0/notes.txt",
                              expires: 4_102_444_800, storage: storage, by: "Mac-mini", origin: origin, linkState: linkState)
        let snapshot = makeSnapshot(host: "s.test", servesHere: servesHere, shares: [share], role: role)
        return PopoverViewModel.row(for: share, profile: "console", state: snapshot, role: Role(raw: role), scope: .mine, now: now)
            .with(own: own)
    }

    /// An own link on this Mac gets the line; member links (SPEC-009 DEC-5), cloud links
    /// (they already carry `views`), links on a Mac that does not serve, and revoked
    /// links do not.
    func testOfferedOnlyForAnOwnMachineLink() {
        XCTAssertTrue(HitsLine.offered(for: row("live")), "own machine link")
        XCTAssertTrue(HitsLine.offered(for: row("offline")), "offline still counts visits")
        XCTAssertFalse(HitsLine.offered(for: row("live", own: false, origin: "m-an-55667788")), "a member's link stays out")
        XCTAssertFalse(HitsLine.offered(for: row("live", storage: "cloud")), "cloud links already carry views")
        XCTAssertFalse(HitsLine.offered(for: row("live", servesHere: false)), "the file is not on this Mac")
        XCTAssertFalse(HitsLine.offered(for: row("revoked")), "a revoked link has nothing to count")
    }

    /// Exit 0 shows the CLI's own line; a refusal shows its sentence, not a raw code.
    func testTextIsTheHitsLineOrTheRefusalSentence() {
        let ok = CLIResult(status: 0, stdout: "3 hits, 1 visitor, last 2026-12-07 09:12\n", stderr: "", timedOut: false)
        XCTAssertEqual(HitsLine.text(for: ok), "3 hits, 1 visitor, last 2026-12-07 09:12")
        let refused = CLIResult(status: 1, stdout: "", stderr: "handout: no share with id 'c4c2a0'\n", timedOut: false)
        XCTAssertEqual(HitsLine.text(for: refused), "handout: no share with id 'c4c2a0'")
    }

    /// While the call runs the menu shows a quiet placeholder, never an empty line.
    func testLoadingPlaceholderExists() {
        XCTAssertFalse(HitsLine.loading.isEmpty)
    }
}
