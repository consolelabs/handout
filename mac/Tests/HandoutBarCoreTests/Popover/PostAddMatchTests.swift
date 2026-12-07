import XCTest
@testable import HandoutBarCore

/// F4: the post-add URL diff must pick the row the `add` created and never another
/// member's link, and the poll must outlast the 20 s `profiles` read a `fresh` refresh
/// can take (the 3 s window gave up first and copied nothing).
final class PostAddMatchTests: XCTestCase {
    private let memberState = makeSnapshot(
        host: "s.test",
        role: "member",
        member: MemberInfo(id: "m-me-1a2b3c4d", name: nil, status: nil)
    )

    /// The added row with the file's name is picked over a member's row added in the
    /// same window.
    func testPicksTheAddedRowWithTheFilesName() {
        let before = makeShare(id: "a1", name: "old.txt")
        let member = makeShare(id: "m9", name: "theirs.pdf", by: "Mai", origin: "m-mai-55667788")
        let own = makeShare(id: "o1", name: "notes.txt")
        let pick = PostAddMatch.pick(before: ["a1"], after: [before, member, own], title: "notes.txt", state: nil, role: .tenantOrigin)
        XCTAssertEqual(pick?.id, "o1")
        XCTAssertEqual(pick?.url, own.url)
    }

    /// The audit's failure (b): a member publishes in the same window and `added.first`
    /// copies THEIR link onto the user's pasteboard. With no title match there is no pick.
    func testNeverPicksAnOnlyAddedMemberRow() {
        let member = makeShare(id: "m9", name: "theirs.pdf", by: "Mai", origin: "m-mai-55667788")
        XCTAssertNil(PostAddMatch.pick(before: [], after: [member], title: "notes.txt", state: nil, role: .tenantOrigin))
    }

    /// A name collision: two rows with the file's name were added in the window; the
    /// viewer's own row wins over a member's.
    func testSameNameCollisionPrefersTheOwnRow() {
        let theirs = makeShare(id: "m9", name: "notes.txt", by: "Mai", origin: "m-mai-55667788")
        let ours = makeShare(id: "o1", name: "notes.txt")
        let pick = PostAddMatch.pick(before: [], after: [theirs, ours], title: "notes.txt", state: nil, role: .tenantOrigin)
        XCTAssertEqual(pick?.id, "o1")
    }

    /// On a member profile the viewer's own new row carries the viewer's `origin`; a
    /// same-window add by another member is not theirs.
    func testMemberProfileMatchesByOrigin() {
        let theirs = makeShare(id: "m9", name: "notes.txt", origin: "m-mai-55667788")
        let ours = makeShare(id: "o1", name: "notes.txt", origin: "m-me-1a2b3c4d")
        let pick = PostAddMatch.pick(before: [], after: [theirs, ours], title: "notes.txt", state: memberState, role: .member)
        XCTAssertEqual(pick?.id, "o1")
        let stray = PostAddMatch.pick(before: [], after: [theirs], title: "other.txt", state: memberState, role: .member)
        XCTAssertNil(stray)
    }

    /// Rows that were already there before the add are never the answer, name match or not.
    func testPreexistingRowsAreNotPicked() {
        let old = makeShare(id: "a1", name: "notes.txt")
        XCTAssertNil(PostAddMatch.pick(before: ["a1"], after: [old], title: "notes.txt", state: nil, role: .tenantOrigin))
    }

    /// The audit's failure (a): the `fresh` post-add refresh can hold `profiles` for its
    /// whole 20 s timeout; the poll must cover it, not stop at 3 s.
    func testPollWindowCoversTheProfilesTimeout() {
        let window = TimeInterval(PostAddMatch.pollAttempts) * TimeInterval(PostAddMatch.pollIntervalNanos) / 1_000_000_000
        XCTAssertGreaterThanOrEqual(window, 20, "the poll must outlast the 20 s profiles timeout")
    }
}
