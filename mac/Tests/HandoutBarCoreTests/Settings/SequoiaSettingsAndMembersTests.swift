import XCTest
@testable import HandoutBarCore

/// Tests for Sequoia Settings sidebar tabs, Diagnostics command descriptors, and Reflex/Kiri Members view models.
final class SequoiaSettingsAndMembersTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func profile(_ name: String, role: String, tier: String?, r2: Bool? = nil) -> ProfileEntry {
        makeEntry(name: name, state: makeSnapshot(host: "s.\(name).test", r2: r2, role: role, tier: tier,
                                                  serve: ServeInfo(phase: "serving", reason: "ok")))
    }

    private func member(
        _ name: String,
        _ status: String,
        mode: String = "machine",
        connectors: Int = 1,
        can: [String] = [],
        expired: Bool = false,
        lease: MemberLease? = nil
    ) -> MemberRecord {
        MemberRecord(
            memberID: "m-\(name)-1a2b3c4d",
            name: name,
            mode: mode,
            status: status,
            expired: expired,
            step: nil,
            of: nil,
            stepName: nil,
            lease: lease,
            connectors: connectors,
            inviteExpires: nil,
            can: can
        )
    }

    // MARK: - G4: Sequoia Sidebar Tabs & Compatibility Aliases

    func testSequoiaSidebarTabsOrderAndAboutPinnedAtBottom() {
        let adminProfiles = makeProfiles([profile("team", role: "tenant_origin", tier: "t2")])
        let visible = SettingsTabs.visible(profiles: adminProfiles)
        XCTAssertEqual(visible, [.general, .storageDomain, .members, .defaultsExpiry, .diagnostics, .about])
        XCTAssertEqual(visible.map(\.title), [
            "General",
            "Storage & Domain",
            "Members",
            "Defaults & Expiry",
            "Diagnostics",
            "About",
        ])
        XCTAssertEqual(SettingsTabs.primaryTabs(profiles: adminProfiles), [
            .general, .storageDomain, .members, .defaultsExpiry, .diagnostics,
        ])
        XCTAssertEqual(SettingsTabs.bottomTabs(profiles: adminProfiles), [.about])
        XCTAssertTrue(SettingsPane.about.isPinnedBottom)
        for tab in SettingsTabs.primaryTabs(profiles: adminProfiles) {
            XCTAssertFalse(tab.isPinnedBottom, "\(tab.title) should stay in the primary sidebar group")
        }
    }

    func testLegacySettingsPaneAliasesAndRawValuesMapCleanly() {
        XCTAssertEqual(SettingsPane.tenants, .storageDomain)
        XCTAssertEqual(SettingsPane.advanced, .diagnostics)
        XCTAssertEqual(SettingsPane(rawValue: "general"), .general)
        XCTAssertEqual(SettingsPane(rawValue: "tenants"), .storageDomain)
        XCTAssertEqual(SettingsPane(rawValue: "storage-domain"), .storageDomain)
        XCTAssertEqual(SettingsPane(rawValue: "members"), .members)
        XCTAssertEqual(SettingsPane(rawValue: "defaults-expiry"), .defaultsExpiry)
        XCTAssertEqual(SettingsPane(rawValue: "advanced"), .diagnostics)
        XCTAssertEqual(SettingsPane(rawValue: "diagnostics"), .diagnostics)
        XCTAssertEqual(SettingsPane(rawValue: "about"), .about)
        XCTAssertNil(SettingsPane(rawValue: "nonexistent"))
    }

    // MARK: - G6: Diagnostics Sheet Command Descriptors (Strict D2=2A Shipped Verbs Only)

    func testDiagnosticsDescriptorsUseOnlyShippedCLIVerbs() {
        XCTAssertEqual(DiagnosticSheetKind.allCases, [.tenantStatus, .profilesShares, .stateJSON])

        XCTAssertEqual(DiagnosticSheetKind.tenantStatus.primaryArgv(profile: "team"), ["--profile", "team", "status"])
        XCTAssertEqual(DiagnosticSheetKind.tenantStatus.primaryArgv(profile: nil), ["status"])

        XCTAssertEqual(DiagnosticSheetKind.profilesShares.primaryArgv(profile: "team"), ["profiles", "--json"])
        XCTAssertEqual(DiagnosticSheetKind.profilesShares.secondaryArgv(profile: "team"), ["--profile", "team", "ls"])
        XCTAssertEqual(DiagnosticSheetKind.profilesShares.pruneArgv(profile: "team"), ["--profile", "team", "prune"])

        XCTAssertEqual(DiagnosticSheetKind.stateJSON.primaryArgv(profile: "team"), ["--profile", "team", "state"])
        XCTAssertEqual(DiagnosticSheetKind.stateJSON.primaryArgv(profile: nil), ["state"])

        let shipped = Set(DiagnosticSheetKind.shippedVerbs)
        XCTAssertEqual(shipped, Set(["status", "profiles", "ls", "prune", "state"]))
        for forbidden in ["doctor", "reconcile", "extend", "--stdin"] {
            XCTAssertFalse(shipped.contains(forbidden), "Unbuilt verb \(forbidden) must never appear in Diagnostics")
            for kind in DiagnosticSheetKind.allCases {
                let allTokens = kind.primaryArgv(profile: "team")
                    + (kind.secondaryArgv(profile: "team") ?? [])
                    + (kind.pruneArgv(profile: "team") ?? [])
                XCTAssertFalse(allTokens.contains(forbidden), "\(kind) must never invoke \(forbidden)")
            }
        }
    }

    // MARK: - G9: Members Reflex/Kiri Model, Filtering, Attention Classification & Section Ordering

    func testMembersDisplayModeAndStatusPillFiltering() {
        XCTAssertEqual(MemberDisplayMode.allCases, [.cards, .table])
        XCTAssertEqual(MemberDisplayMode.cards.title, "Cards")
        XCTAssertEqual(MemberDisplayMode.table.title, "Table")
        XCTAssertEqual(MemberStatusFilter.allCases, [.all, .active, .attention])
        XCTAssertEqual(MemberStatusFilter.allCases.map(\.title), ["All", "Active", "Attention"])

        let records = [
            member("an", "active", mode: "machine", connectors: 0, can: ["pause", "rm"]),
            member("bao", "active", mode: "machine", connectors: 1, can: ["pause", "rotate", "rm"]),
            member("chi", "paused", mode: "machine", connectors: 0, can: ["resume", "rotate", "rm"]),
            member("dung", "invited", mode: "cloud", connectors: 0, can: ["invite", "rm"], expired: true),
            member("linh", "active", mode: "cloud", connectors: 0, can: ["pause", "rm"]),
            member("quan", "removed", mode: "machine", connectors: 0, can: ["purge"]),
        ]
        let shares = [
            makeShare(id: "s1", url: "https://s.example.com/s1", by: "An's Mac", origin: "m-an-1a2b3c4d"),
        ]

        let allModel = MembersModel(members: records, shares: shares, statusFilter: .all, displayMode: .cards, query: "", now: now)
        XCTAssertEqual(allModel.displayMode, .cards)
        XCTAssertEqual(allModel.statusFilterCounts[.all], 5, "removed members stay excluded from All")
        XCTAssertEqual(allModel.statusFilterCounts[.active], 2, "Bao (online machine) and Linh (cloud) are healthy active")
        XCTAssertEqual(allModel.statusFilterCounts[.attention], 3, "An (offline with links), Chi (paused), Dung (expired invite)")

        // Needs Attention section must be pinned first, followed by Active.
        XCTAssertEqual(allModel.sections.map(\.title), ["Needs Attention", "Active"])
        XCTAssertTrue(allModel.sections[0].isAttention)
        XCTAssertFalse(allModel.sections[1].isAttention)
        XCTAssertEqual(allModel.sections[0].rows.map(\.name), ["An", "Chi", "Dung"])
        XCTAssertEqual(allModel.sections[1].rows.map(\.name), ["Bao", "Linh"])

        // Strict needsAttention classification: true ONLY for attention members, false for healthy active members.
        for row in allModel.sections[0].rows {
            XCTAssertTrue(row.needsAttention, "\(row.name) should require attention")
            XCTAssertNotNil(row.attentionReason, "\(row.name) should explain why attention is needed")
        }
        for row in allModel.sections[1].rows {
            XCTAssertFalse(row.needsAttention, "Healthy active member \(row.name) must not get dashed attention outline")
            XCTAssertNil(row.attentionReason)
        }

        // Status pill filtering: Active vs Attention
        let activeOnly = MembersModel(members: records, shares: shares, statusFilter: .active, displayMode: .table, query: "", now: now)
        XCTAssertEqual(activeOnly.displayMode, .table)
        XCTAssertEqual(activeOnly.rows.map(\.name), ["Bao", "Linh"])
        XCTAssertEqual(activeOnly.sections.map(\.title), ["Active"])

        let attentionOnly = MembersModel(members: records, shares: shares, statusFilter: .attention, displayMode: .table, query: "", now: now)
        XCTAssertEqual(attentionOnly.rows.map(\.name), ["An", "Chi", "Dung"])
        XCTAssertEqual(attentionOnly.sections.map(\.title), ["Needs Attention"])

        // Search combined with status filter
        let searched = MembersModel(members: records, shares: shares, statusFilter: .attention, displayMode: .cards, query: "chi", now: now)
        XCTAssertEqual(searched.rows.map(\.name), ["Chi"])
        XCTAssertEqual(searched.sections.count, 1)
    }

    func testOfflineMachineWithZeroLinksIsHealthyActiveNotAttention() {
        let records = [
            member("nam", "active", mode: "machine", connectors: 0, can: ["pause", "rm"]),
        ]
        let model = MembersModel(members: records, shares: [], statusFilter: .all, displayMode: .cards, query: "", now: now)
        XCTAssertEqual(model.rows.count, 1)
        XCTAssertFalse(model.rows[0].needsAttention)
        XCTAssertEqual(model.sections.map(\.title), ["Active"])
    }
}
