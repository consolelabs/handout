import XCTest
@testable import HandoutBarCore

/// The calm popover: at most four recent links, a height budget under 480 pt, a one-line
/// micro-proof footer, and the grouped menu rows with their shortcuts.
final class CalmPopoverTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let far = 4_102_444_800

    private func share(_ id: String, linkState: String? = nil) -> Share {
        makeShare(id: id, name: "f\(id).txt", url: "https://s.test/\(id)/f\(id).txt", expires: far, storage: "machine", by: "Mac-mini", linkState: linkState)
    }

    private func row(_ id: String, linkState: String? = nil) -> RowModel {
        PopoverViewModel.row(
            for: share(id, linkState: linkState), profile: "p", state: nil, role: .tenantOrigin, scope: .mine, now: now
        )
    }

    private func profiles(_ shares: [Share], role: String = "tenant_origin", backend: String? = nil, r2: Bool? = nil, storageDefault: String? = nil) -> ProfilesSnapshot {
        makeProfiles([("p", makeSnapshot(host: "s.example.com", shares: shares, backend: backend, r2: r2, storageDefault: storageDefault, role: role, tier: "t2"))])
    }

    private func model(_ profiles: ProfilesSnapshot, count: Int = 8, need: Int = 0) -> PopoverViewModel {
        PopoverViewModel(profiles: profiles, current: "p", scope: .mine, query: "", recentCount: count, needCount: need, now: now)
    }

    // MARK: recent slice

    func testTheCapIsFourAndTheBudgetIsUnder480() {
        XCTAssertEqual(CalmPopover.maxRecent, 4)
        XCTAssertEqual(CalmPopover.width, 332)
        XCTAssertLessThanOrEqual(CalmPopover.maxHeight, 480)
        XCTAssertLessThanOrEqual(CalmPopover.worstCaseHeight, CalmPopover.maxHeight)
    }

    func testEveryStateTheSlotsAllowFitsAndTheLayoutRowMatchesTheTokenRow() {
        XCTAssertLessThanOrEqual(CalmPopover.height(rows: 4, tallFooter: false), CalmPopover.maxHeight)
        XCTAssertLessThanOrEqual(CalmPopover.height(rows: 3, tallFooter: true), CalmPopover.maxHeight)
        XCTAssertGreaterThan(CalmPopover.height(rows: 4, tallFooter: true), CalmPopover.maxHeight, "why a failure footer takes a slot")
        XCTAssertGreaterThan(CalmPopover.height(rows: 5, tallFooter: false), CalmPopover.maxHeight, "why the cap is four")
        XCTAssertEqual(Double(CalmPopover.Metrics.rowHeight), Tokens.palette(.light).primitive.minRowHeight, "the budget uses the row the view draws")
    }

    func testRecentSliceCapsEmptyOneFourAndTen() {
        XCTAssertEqual(CalmPopover.recent([]).map(\.id), [])
        XCTAssertEqual(CalmPopover.recent([row("a")]).map(\.id), ["a"])
        XCTAssertEqual(CalmPopover.recent((1...4).map { row("a\($0)") }).count, 4)
        XCTAssertEqual(CalmPopover.recent((1...10).map { row("a\($0)") }).map(\.id), ["a1", "a2", "a3", "a4"])
    }

    func testAGeneralCountAboveFourNeverRaisesTheCapAndASmallerOneStillApplies() {
        let rows = (1...10).map { row("a\($0)") }
        XCTAssertEqual(CalmPopover.recent(rows, limit: 12).count, 4)
        XCTAssertEqual(CalmPopover.recent(rows, limit: 2).map(\.id), ["a1", "a2"])
        XCTAssertEqual(CalmPopover.recent(rows, limit: 0).count, 0)
    }

    func testLinksThatAnswerComeBeforeOnesThatDoNotAndTheOrderIsKept() {
        let rows = [row("off1", linkState: "offline"), row("ok1"), row("off2", linkState: "offline"), row("ok2"), row("ok3")]
        XCTAssertEqual(rows.map(\.dimmed), [true, false, true, false, false], "the fixture mixes both kinds")
        XCTAssertEqual(CalmPopover.recent(rows).map(\.id), ["ok1", "ok2", "ok3", "off1"])
    }

    func testTheViewModelShowsFourRowsWhateverGeneralSays() {
        let shares = (1...10).map { share("a\($0)") }
        for count in PopoverPrefs.recentChoices {
            XCTAssertEqual(model(profiles(shares), count: count).rows.map(\.id), ["a1", "a2", "a3", "a4"], "count \(count)")
        }
        XCTAssertEqual(model(profiles([share("a1")])).rows.count, 1)
        XCTAssertEqual(model(profiles([])).rows.count, 0)
    }

    func testPlaceholdersAndRecentsShareTheFourSlots() {
        XCTAssertEqual(CalmPopover.slots(uploads: 0, recents: 4).recents, 4)
        let one = CalmPopover.slots(uploads: 1, recents: 4)
        XCTAssertEqual([one.uploads, one.recents], [1, 3])
        let four = CalmPopover.slots(uploads: 4, recents: 4)
        XCTAssertEqual([four.uploads, four.recents], [4, 0])
        let nine = CalmPopover.slots(uploads: 9, recents: 4)
        XCTAssertEqual([nine.uploads, nine.recents], [4, 0], "a long queue never grows the popover")
        let few = CalmPopover.slots(uploads: 1, recents: 1)
        XCTAssertEqual([few.uploads, few.recents], [1, 1])
    }

    func testATallFailureFooterTakesOneSlot() {
        let tall = CalmPopover.slots(uploads: 0, recents: 4, tallFooter: true)
        XCTAssertEqual([tall.uploads, tall.recents], [0, 3])
        let both = CalmPopover.slots(uploads: 2, recents: 4, tallFooter: true)
        XCTAssertEqual([both.uploads, both.recents], [2, 1])
        let flood = CalmPopover.slots(uploads: 9, recents: 4, tallFooter: true)
        XCTAssertEqual([flood.uploads, flood.recents], [3, 0])
    }

    func testTheRegionsAreTheCalmOnes() {
        XCTAssertEqual(model(profiles([share("a1")])).regions, [.header, .dropStrip, .list, .menu, .footer])
        XCTAssertEqual(model(profiles([])).regions, [.header, .dropStrip, .list, .menu, .footer], "an empty tenant keeps every region")
    }

    // MARK: micro-proof footer

    func testTheProofReadsReadyActiveAndStorage() {
        let cloud = MicroProof(activeCount: 12, storage: .cloud, attention: 0)
        XCTAssertEqual(cloud.text, "Ready · 12 active · Cloudflare R2")
        XCTAssertNil(cloud.attentionText)
        XCTAssertEqual(MicroProof(activeCount: 3, storage: .localMac, attention: 0).text, "Ready · 3 active · Local Mac")
        XCTAssertEqual(MicroProof(activeCount: 1, storage: .quickTunnel, attention: 0).text, "Ready · 1 active · Quick tunnel")
    }

    func testZeroLinksStillReadsOnOneLine() {
        let proof = MicroProof(activeCount: 0, storage: .localMac, attention: 0)
        XCTAssertEqual(proof.text, "Ready · 0 active · Local Mac")
        XCTAssertFalse(proof.text.contains("\n"))
    }

    func testAttentionEscalatesWithACountAndDropsReady() {
        let proof = MicroProof(activeCount: 12, storage: .cloud, attention: 3)
        XCTAssertEqual(proof.attentionText, "3 need a look")
        XCTAssertEqual(proof.text, "12 active · Cloudflare R2", "Ready would contradict the amber link")
        XCTAssertEqual(MicroProof(activeCount: 2, storage: .localMac, attention: 1).attentionText, "1 need a look")
    }

    func testAnUnreadyTenantNeverReadsReady() {
        let proof = MicroProof(activeCount: 3, storage: .localMac, attention: 0, ready: false)
        XCTAssertEqual(proof.text, "3 active · Local Mac")
        XCTAssertNil(proof.attentionText)
        XCTAssertFalse(proof.isCalm)
        XCTAssertTrue(MicroProof(activeCount: 3, storage: .localMac, attention: 0).isCalm)
        XCTAssertFalse(MicroProof(activeCount: 3, storage: .localMac, attention: 1).isCalm)
    }

    func testActiveCountsOnlyLinksThatAnswer() {
        let shares = [share("a1"), share("a2", linkState: "revoked"), share("a3", linkState: "paused"), share("a4", linkState: "offline"), share("a5", linkState: "expired")]
        let vm = model(profiles(shares))
        XCTAssertEqual(vm.proof.activeCount, 1)
        XCTAssertEqual(vm.proof.text, "Ready · 1 active · Local Mac")
    }

    func testATunnelThatIsDownDropsReadyEvenWithNothingToLookAt() {
        let down = makeProfiles([("p", makeSnapshot(ready: false, host: "s.example.com", shares: [share("a1")], role: "tenant_origin", tier: "t2"))])
        let vm = model(down)
        XCTAssertFalse(vm.proof.isCalm)
        XCTAssertEqual(vm.proof.text, "1 active · Local Mac")
        let stopped = makeProfiles([("p", makeSnapshot(state: "stopped", ready: false, host: "s.example.com", shares: [share("a1")], role: "tenant_origin", tier: "t2"))])
        XCTAssertFalse(model(stopped).proof.isCalm)
    }

    func testANegativeAttentionCountIsNoAttention() {
        XCTAssertNil(MicroProof(activeCount: 2, storage: .localMac, attention: -1).attentionText)
    }

    func testTheViewModelBuildsTheProofFromTheTenant() throws {
        let shares = [share("a1"), share("a2"), share("x1", linkState: "expired")]
        XCTAssertEqual(model(profiles(shares, backend: "r2", r2: true)).proof.text, "Ready · 2 active · Cloudflare R2")
        XCTAssertEqual(model(profiles(shares, backend: "r2", r2: true), need: 1).proof.text, "2 active · Cloudflare R2")
        XCTAssertEqual(model(profiles(shares, r2: true, storageDefault: "cloud")).proof.text, "Ready · 2 active · Cloudflare R2")
        XCTAssertEqual(model(profiles(shares, r2: true, storageDefault: "local")).proof.text, "Ready · 2 active · Local Mac")
        XCTAssertEqual(model(profiles(shares)).proof.text, "Ready · 2 active · Local Mac")
        XCTAssertEqual(model(profiles(shares, role: "quick")).proof.text, "Ready · 2 active · Quick tunnel")
        XCTAssertEqual(model(profiles(shares, role: "r2_profile")).proof.text, "Ready · 2 active · Cloudflare R2")
        XCTAssertEqual(model(profiles(shares), need: 2).proof.attentionText, "2 need a look")
        XCTAssertEqual(model(profiles(shares), need: 2).proof.text, "2 active · Local Mac")
        XCTAssertEqual(model(profiles([]), need: 0).proof.text, "Ready · 0 active · Local Mac")
    }

    func testTheProofSaysNothingBeforeATenantExists() {
        XCTAssertEqual(model(ProfilesSnapshot(schema: 1, profiles: [])).proof.text, "Ready · 0 active · Local Mac")
    }

    // MARK: header

    func testTheHeaderCarriesTheRoleAndStorageTag() {
        XCTAssertEqual(model(profiles([], role: "tenant_origin", backend: "r2", r2: true)).header.tag, "Admin · R2")
        XCTAssertEqual(model(profiles([], role: "origin")).header.tag, "Owner · Local")
        XCTAssertEqual(model(profiles([], role: "member")).header.tag, "Member · Local")
        XCTAssertEqual(model(profiles([], role: "quick")).header.tag, "Quick link · Tunnel")
    }

    // MARK: grouped menu rows

    func testTheMenuRowsAndTheirShortcutsAreFixed() {
        let items = PopoverMenuItem.all
        XCTAssertEqual(items.map(\.kind), [.shareFile, .allLinks, .members, .settings])
        XCTAssertEqual(items.map(\.title), ["Share File or Folder…", "All Links…", "Members & Invites…", "Settings…"])
        XCTAssertEqual(items.map(\.shortcutDisplay), ["⌘N", "⌘K", "⇧⌘M", "⌘,"])
        XCTAssertEqual(items.map(\.key), ["n", "k", "m", ","])
        XCTAssertEqual(items.map(\.usesShift), [false, false, true, false])
        XCTAssertTrue(items.allSatisfy(\.usesCommand))
    }

    func testTheShortcutsNeverCollide() {
        let signatures = PopoverMenuItem.all.map { "\($0.usesShift)-\($0.key)" }
        XCTAssertEqual(Set(signatures).count, signatures.count)
    }

    func testNoMenuRowNamesAVerbTheCLIDoesNotShip() {
        for item in PopoverMenuItem.all {
            for word in ["doctor", "reconcile", "extend", "--stdin"] { XCTAssertFalse(item.title.contains(word)) }
        }
    }

    func testEveryMenuRowRoutesToItsOwnSurface() {
        XCTAssertEqual(PopoverRouting.route(for: .shareFile), .filePicker)
        XCTAssertEqual(PopoverRouting.route(for: .allLinks), .allLinks(.all), "All Links opens unfiltered, search ready")
        XCTAssertEqual(PopoverRouting.route(for: .members), .settings(.members), "Members & Invites opens Settings on Members")
        XCTAssertEqual(PopoverRouting.route(for: .settings), .settings(.general))
        XCTAssertEqual(Set(PopoverMenuItem.all.map { PopoverRouting.route(for: $0.kind) }).count, PopoverMenuItem.all.count)
    }

    func testTheAttentionLinkOpensAllLinksOnTheAttentionFilter() {
        XCTAssertEqual(PopoverRouting.attention, .allLinks(.attention))
        XCTAssertNotEqual(PopoverRouting.attention, PopoverRouting.route(for: .allLinks))
        XCTAssertEqual(AllLinksState(statusFilter: .attention).tab, .needsLook, "the window shows the Needs a look tab")
    }

    func testTheFourShortcutsReachTheirRoutes() {
        func route(_ key: String, shift: Bool = false) -> AppRoute? {
            PopoverRouting.route(forKey: key, command: true, shift: shift, option: false, control: false)
        }
        XCTAssertEqual(route("n"), .filePicker)
        XCTAssertEqual(route("k"), .allLinks(.all))
        XCTAssertEqual(route("m", shift: true), .settings(.members))
        XCTAssertEqual(route("M", shift: true), .settings(.members), "Shift upper-cases the typed character")
        XCTAssertEqual(route(","), .settings(.general))
    }

    func testOtherKeyChordsAreNotMenuShortcuts() {
        func route(_ key: String, command: Bool = true, shift: Bool = false, option: Bool = false, control: Bool = false) -> AppRoute? {
            PopoverRouting.route(forKey: key, command: command, shift: shift, option: option, control: control)
        }
        XCTAssertNil(route("n", command: false), "a plain letter types into a field")
        XCTAssertNil(route("m"), "Members needs Shift")
        XCTAssertNil(route("k", shift: true))
        XCTAssertNil(route("n", option: true))
        XCTAssertNil(route("k", control: true))
        XCTAssertNil(route("z"), "Command-Z stays Undo")
        XCTAssertNil(route(""))
    }
}
