import XCTest
@testable import HandoutBarCore

/// The app reads where a profile lives from `state.paths` and falls back to the share-era
/// layout when the CLI does not say (an older CLI, or a value it cannot trust).
final class StatePathsTests: XCTestCase {
    private func decode(_ pathsJSON: String?) throws -> Snapshot {
        var json = #"{"schema":1,"state":"serving","ready":true,"mode":"named","host":"s.test","hosts":"m","serves_here":true,"service":true,"shares":[]"#
        if let pathsJSON { json += #","paths":\#(pathsJSON)"# }
        json += "}"
        return try JSONDecoder().decode(Snapshot.self, from: Data(json.utf8))
    }

    // MARK: decoding

    func testPathsDecodeWhenPresent() throws {
        let snapshot = try decode(#"{"names":"handout","root":"~/handout/profiles/work","config_dir":"~/.config/handout/profiles/work"}"#)
        XCTAssertEqual(snapshot.paths?.names, "handout")
        XCTAssertEqual(snapshot.paths?.root, "~/handout/profiles/work")
        XCTAssertEqual(snapshot.paths?.configDir, "~/.config/handout/profiles/work")
    }

    func testPathsAreNilFromAnOlderCLI() throws {
        XCTAssertNil(try decode(nil).paths)
    }

    func testMalformedPathsNeverFailTheSnapshot() throws {
        for bad in [#""~/handout""#, "42", #"{"root":5}"#, #"{"names":"handout"}"#, "null"] {
            XCTAssertNil(try decode(bad).paths?.root, "paths \(bad) reads as absent")
        }
    }

    // MARK: resolving

    func testTheRootFromStateWinsAndExpandsTheTilde() {
        XCTAssertEqual(ProfileRoot.resolve(profile: "default", stateRoot: "~/handout", home: "/Users/h"), "/Users/h/handout")
        XCTAssertEqual(ProfileRoot.resolve(profile: "work", stateRoot: "~/handout/profiles/work", home: "/Users/h"), "/Users/h/handout/profiles/work")
        XCTAssertEqual(ProfileRoot.resolve(profile: "default", stateRoot: "~", home: "/Users/h"), "/Users/h")
    }

    func testAnAbsoluteRootOutsideHomeIsUsedAsIs() {
        XCTAssertEqual(ProfileRoot.resolve(profile: "default", stateRoot: "/Volumes/data/links", home: "/Users/h"), "/Volumes/data/links")
    }

    func testWithoutPathsTheShareEraLayoutHolds() {
        XCTAssertEqual(ProfileRoot.resolve(profile: "default", stateRoot: nil, home: "/Users/h"), "/Users/h/share")
        XCTAssertEqual(ProfileRoot.resolve(profile: "work", stateRoot: nil, home: "/Users/h"), "/Users/h/share/profiles/work")
    }

    func testAnUntrustworthyRootFallsBack() {
        for bad in ["", "relative/dir", "~other/x", "handout"] {
            XCTAssertEqual(ProfileRoot.resolve(profile: "work", stateRoot: bad, home: "/Users/h"), "/Users/h/share/profiles/work", bad)
        }
    }

    // MARK: Show in Finder, Quick Look

    func testShowInFinderUsesTheStateRootAndFallsBack() {
        XCTAssertEqual(FinderPath.pub(profile: "work", id: "c4c2a0", home: "/Users/h", root: "~/handout/profiles/work"),
                       "/Users/h/handout/profiles/work/pub/c4c2a0")
        XCTAssertEqual(FinderPath.pub(profile: "work", id: "c4c2a0", home: "/Users/h", root: nil),
                       "/Users/h/share/profiles/work/pub/c4c2a0")
    }

    private func rowAndModel(paths: StatePaths?) -> RowModel {
        let share = makeShare(id: "c4c2a0", name: "plan.pdf", url: "https://s.test/c4c2a0/plan.pdf", expires: 4_102_444_800, storage: "machine",
                              type: "pdf", by: "Mac-mini", linkState: "live")
        let snapshot = makeSnapshot(host: "s.test", servesHere: true, shares: [share], role: "tenant_origin", paths: paths)
        return PopoverViewModel.row(for: share, profile: "work", state: snapshot, role: .tenantOrigin, scope: .mine, now: Date(timeIntervalSince1970: 1_800_000_000))
    }

    func testQuickLookReadsTheFileUnderTheStateRoot() {
        let row = rowAndModel(paths: StatePaths(names: "handout", root: "~/handout/profiles/work", configDir: nil))
        let handout = "/Users/h/handout/profiles/work/pub/c4c2a0/plan.pdf"
        let legacy = "/Users/h/share/profiles/work/pub/c4c2a0/plan.pdf"
        let model = QuickLookModel(row: row, home: "/Users/h", exists: { $0 == handout }, isDirectory: { _ in false })
        XCTAssertEqual(model.source, .file(path: handout))
        let miss = QuickLookModel(row: row, home: "/Users/h", exists: { $0 == legacy }, isDirectory: { _ in false })
        XCTAssertEqual(miss.source, .glyph("doc.text"), "the share-era folder is not guessed when state names the root")
    }

    func testQuickLookFallsBackToTheShareEraFolderWithoutPaths() {
        let row = rowAndModel(paths: nil)
        let legacy = "/Users/h/share/profiles/work/pub/c4c2a0/plan.pdf"
        let model = QuickLookModel(row: row, home: "/Users/h", exists: { $0 == legacy }, isDirectory: { _ in false })
        XCTAssertEqual(model.source, .file(path: legacy))
    }
}
