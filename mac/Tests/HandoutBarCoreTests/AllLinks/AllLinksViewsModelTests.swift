import XCTest
@testable import HandoutBarCore

final class AllLinksViewsModelTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var nowEpoch: Int { Int(now.timeIntervalSince1970) }
    private var far: Int { nowEpoch + 7 * 86_400 }
    private var soon2h: Int { nowEpoch + 2 * 3_600 }
    private var safe7h: Int { nowEpoch + 7 * 3_600 }
    private var past: Int { nowEpoch - 86_400 }

    private func sampleEntry(role: String = "tenant_origin") -> ProfileEntry {
        let shares = [
            makeShare(
                id: "act001", name: "brief.pdf", url: "https://s.example.com/act001/brief.pdf",
                expires: far, storage: "machine", by: "Mac-mini", linkState: "live"
            ),
            makeShare(
                id: "act002", name: "assets.zip", url: "https://s.example.com/act002/assets.zip",
                expires: safe7h, storage: "cloud", by: "Linh", origin: "m-linh-5e6f7a8b", linkState: "live", views: 42
            ),
            makeShare(
                id: "soon01", name: "release-notes.md", url: "https://s.example.com/soon01/release-notes.md",
                expires: soon2h, storage: "cloud", by: "Linh", origin: "m-linh-5e6f7a8b", linkState: "live", views: 15
            ),
            makeShare(
                id: "off001", name: "demo.mp4", url: "https://s.example.com/off001/demo.mp4",
                expires: far, storage: "machine", by: "An's MacBook", origin: "m-an-1a2b3c4d", linkState: "offline"
            ),
            makeShare(
                id: "pau001", name: "build.dmg", url: "https://s.example.com/pau001/build.dmg",
                expires: far, storage: "machine", by: "Dung's iMac", origin: "m-dung-9a8b7c6d", linkState: "paused"
            ),
            makeShare(
                id: "exp001", name: "old-invoice.pdf", url: "https://s.example.com/exp001/old-invoice.pdf",
                expires: past, storage: "cloud", linkState: "expired", views: 8
            ),
        ]
        return makeEntry(
            name: "work",
            state: makeSnapshot(host: "s.example.com", shares: shares, role: role, tier: "t2")
        )
    }

    func testDisplayModeGroupByAndStatusFilterDefaults() {
        let state = AllLinksState()
        XCTAssertEqual(state.displayMode, .cards)
        XCTAssertEqual(state.groupBy, .status)
        XCTAssertEqual(state.statusFilter, .all)
        XCTAssertEqual(AllLinksDisplayMode.allCases.map(\.title), ["Cards", "Table"])
        XCTAssertEqual(AllLinksGroupBy.allCases.map(\.title), ["Status", "Owner"])
        XCTAssertEqual(AllLinksStatusFilter.allCases.map(\.title), ["All", "Active", "Attention", "Expired"])
    }

    func testAttentionClassificationStrictHierarchy() {
        let m = AllLinksModel(entry: sampleEntry(), state: AllLinksState(), now: now)
        let byID = Dictionary(uniqueKeysWithValues: m.all.map { ($0.id, $0) })

        XCTAssertFalse(byID["act001"]!.needsAttention, "healthy far-expiry machine link must not be attention")
        XCTAssertEqual(byID["act001"]!.statusFilter, .active)
        XCTAssertEqual(byID["act001"]!.statusPillLabel, "Active")
        XCTAssertNil(byID["act001"]!.attentionReason)

        XCTAssertFalse(byID["act002"]!.needsAttention, "7h expiry (> 6h) must remain healthy active")
        XCTAssertEqual(byID["act002"]!.statusFilter, .active)

        XCTAssertTrue(byID["soon01"]!.needsAttention, "2h expiry (< 6h) must be attention")
        XCTAssertEqual(byID["soon01"]!.statusFilter, .attention)
        XCTAssertNotNil(byID["soon01"]!.attentionReason)

        XCTAssertTrue(byID["off001"]!.needsAttention, "offline target must be attention")
        XCTAssertEqual(byID["off001"]!.statusFilter, .attention)
        XCTAssertNotNil(byID["off001"]!.attentionReason)

        XCTAssertTrue(byID["pau001"]!.needsAttention, "paused owner must be attention")
        XCTAssertEqual(byID["pau001"]!.statusFilter, .attention)
        XCTAssertNotNil(byID["pau001"]!.attentionReason)

        XCTAssertFalse(byID["exp001"]!.needsAttention, "expired link is dimmed expired, not attention")
        XCTAssertEqual(byID["exp001"]!.statusFilter, .expired)
        XCTAssertEqual(byID["exp001"]!.statusPillLabel, "Expired")
    }

    func testNeverAndLiveServerLinksAreNeverAttention() {
        let shares = [
            makeShare(id: "nev001", name: "handbook.pdf", url: "https://s.example.com/nev001", expires: 0, storage: "cloud", linkState: "live"),
            makeShare(id: "liv001", name: "preview", url: "https://s.example.com/liv001", kind: "live", expires: 0, storage: "machine", linkState: "live"),
        ]
        let entry = makeEntry(name: "work", state: makeSnapshot(host: "s.example.com", shares: shares, role: "origin", tier: "t0"))
        let m = AllLinksModel(entry: entry, state: AllLinksState(), now: now)
        XCTAssertTrue(m.all.allSatisfy { !$0.needsAttention && $0.statusFilter == .active })
    }

    func testStatusFilterAndSearchComposition() {
        let allModel = AllLinksModel(entry: sampleEntry(), state: AllLinksState(), now: now)
        XCTAssertEqual(allModel.filterCounts[.all], 6)
        XCTAssertEqual(allModel.filterCounts[.active], 2)
        XCTAssertEqual(allModel.filterCounts[.attention], 3)
        XCTAssertEqual(allModel.filterCounts[.expired], 1)

        var state = AllLinksState(statusFilter: .attention, query: "linh")
        let filtered = AllLinksModel(entry: sampleEntry(), state: state, now: now)
        XCTAssertEqual(filtered.rows.map(\.id), ["soon01"])

        state.query = "demo"
        let demoFiltered = AllLinksModel(entry: sampleEntry(), state: state, now: now)
        XCTAssertEqual(demoFiltered.rows.map(\.id), ["off001"])

        state.setFilter(.active)
        XCTAssertEqual(state.selection, [])
        let activeDemo = AllLinksModel(entry: sampleEntry(), state: state, now: now)
        XCTAssertEqual(activeDemo.rows, [])
        XCTAssertEqual(activeDemo.emptyText, "No links match.")
    }

    func testStatusGroupingPinsNeedsAttentionFirst() {
        let state = AllLinksState(statusFilter: .all, displayMode: .table, groupBy: .status)
        let m = AllLinksModel(entry: sampleEntry(), state: state, now: now)

        XCTAssertEqual(m.sections.map(\.title), ["Needs Attention", "Active", "Expired"])
        XCTAssertEqual(m.sections.map(\.isAttention), [true, false, false])
        XCTAssertEqual(m.sections[0].rows.map(\.id), ["soon01", "off001", "pau001"])
        XCTAssertEqual(m.sections[1].rows.map(\.id), ["act001", "act002"])
        XCTAssertEqual(m.sections[2].rows.map(\.id), ["exp001"])

        let activeOnly = AllLinksModel(entry: sampleEntry(), state: AllLinksState(statusFilter: .active, groupBy: .status), now: now)
        XCTAssertEqual(activeOnly.sections.map(\.title), ["Active"], "empty sections must be omitted")
    }

    func testOwnerGroupingIsDeterministicWithMeFirst() {
        let state = AllLinksState(statusFilter: .all, displayMode: .table, groupBy: .owner)
        let m = AllLinksModel(entry: sampleEntry(), state: state, now: now)

        XCTAssertEqual(m.sections.map(\.title), ["Me", "An", "Dung", "Linh"])
        XCTAssertTrue(m.sections.allSatisfy { !$0.isAttention })
        XCTAssertEqual(m.sections[0].rows.map(\.id), ["act001", "exp001"])
        XCTAssertEqual(m.sections[1].rows.map(\.id), ["off001"])
        XCTAssertEqual(m.sections[2].rows.map(\.id), ["pau001"])
        XCTAssertEqual(m.sections[3].rows.map(\.id), ["act002", "soon01"])
    }

    func testCLIQuickActionMappingUsesOnlyShippedVerbs() {
        let m = AllLinksModel(entry: sampleEntry(), state: AllLinksState(), now: now)
        let byID = Dictionary(uniqueKeysWithValues: m.all.map { ($0.id, $0) })

        let ownLocal = byID["act001"]!
        XCTAssertTrue(ownLocal.canCopy)
        XCTAssertTrue(ownLocal.canOpen)
        XCTAssertTrue(ownLocal.canRefresh)
        XCTAssertTrue(ownLocal.removable)
        XCTAssertEqual(AllLinksModel.cliArgv(for: .refresh, row: ownLocal), ["--profile", "work", "refresh", "act001"])
        XCTAssertEqual(AllLinksModel.cliArgv(for: .remove, row: ownLocal), ["--profile", "work", "rm", "act001"])
        XCTAssertNil(AllLinksModel.cliArgv(for: .copyURL, row: ownLocal))
        XCTAssertNil(AllLinksModel.cliArgv(for: .open, row: ownLocal))

        let otherCloud = byID["act002"]!
        XCTAssertFalse(otherCloud.canRefresh, "cloud/other-member link does not offer refresh")
        XCTAssertNil(AllLinksModel.cliArgv(for: .refresh, row: otherCloud))

        let expired = byID["exp001"]!
        XCTAssertFalse(expired.canCopy)
        XCTAssertFalse(expired.canOpen)
        XCTAssertEqual(AllLinksModel.cliArgv(for: .remove, row: expired), ["--profile", "work", "rm", "exp001"])

        let forbiddenVerbs = ["extend", "doctor", "reconcile"]
        for row in m.all {
            for action in AllLinksQuickAction.allCases {
                if let argv = AllLinksModel.cliArgv(for: action, row: row) {
                    for verb in forbiddenVerbs {
                        XCTAssertFalse(argv.contains(verb), "unbuilt verb \(verb) must never be invoked")
                    }
                }
            }
        }
    }
}

final class AllLinksLayoutTests: XCTestCase {
    func testTheMinimumWindowShowsTheWholeTableRow() {
        XCTAssertGreaterThanOrEqual(AllLinksLayout.minWindowWidth, AllLinksLayout.minContentWidth, "no column clips at the minimum width")
        XCTAssertGreaterThanOrEqual(AllLinksLayout.minWindowWidth, 840)
        XCTAssertGreaterThanOrEqual(AllLinksLayout.defaultWindowWidth, 900)
        XCTAssertGreaterThanOrEqual(AllLinksLayout.defaultWindowWidth, AllLinksLayout.minWindowWidth)
    }

    func testTheActionsColumnHoldsFourQuickActions() {
        // Copy and Open are text buttons (about 46 pt each with padding), Refresh and Remove are icons (about 21 pt).
        let four: CGFloat = 46 + 46 + 21 + 21 + 3 * 3
        XCTAssertGreaterThanOrEqual(AllLinksLayout.actionsWidth, four)
    }
}
