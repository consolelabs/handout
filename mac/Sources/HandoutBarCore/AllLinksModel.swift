import Foundation

/// The tabs of the All links window (`share-bar-interactions.md` 3a): every link of the
/// current tenant, expired ones included.
public enum AllLinksTab: String, CaseIterable, Sendable {
    case all, live, needsLook, expired

    public var title: String {
        switch self {
        case .all: return "All"
        case .live: return "Live"
        case .needsLook: return "Needs a look"
        case .expired: return "Expired"
        }
    }
}

/// Display mode toggle for the All Links workspace: Reflex airy cards or Kiri compact grouped table.
public enum AllLinksDisplayMode: String, CaseIterable, Sendable {
    case cards, table

    public var title: String {
        switch self {
        case .cards: return "Cards"
        case .table: return "Table"
        }
    }
}

/// Grouping axis for the All Links workspace.
public enum AllLinksGroupBy: String, CaseIterable, Sendable {
    case status, owner

    public var title: String {
        switch self {
        case .status: return "Status"
        case .owner: return "Owner"
        }
    }
}

/// Lightweight status filter pills in the All Links top bar.
public enum AllLinksStatusFilter: String, CaseIterable, Sendable {
    case all, active, attention, expired

    public var title: String {
        switch self {
        case .all: return "All"
        case .active: return "Active"
        case .attention: return "Attention"
        case .expired: return "Expired"
        }
    }

    public var tab: AllLinksTab {
        switch self {
        case .all: return .all
        case .active: return .live
        case .attention: return .needsLook
        case .expired: return .expired
        }
    }

    public init(tab: AllLinksTab) {
        switch tab {
        case .all: self = .all
        case .live: self = .active
        case .needsLook: self = .attention
        case .expired: self = .expired
        }
    }
}

/// Shipped quick actions available on a link card or table row.
public enum AllLinksQuickAction: String, CaseIterable, Sendable {
    case copyURL, open, refresh, remove

    public var title: String {
        switch self {
        case .copyURL: return "Copy URL"
        case .open: return "Open"
        case .refresh: return "Refresh"
        case .remove: return "Remove"
        }
    }

    public var shortTitle: String {
        switch self {
        case .copyURL: return "Copy"
        case .open: return "Open"
        case .refresh: return "Refresh"
        case .remove: return "Remove"
        }
    }

    public var systemImage: String {
        switch self {
        case .copyURL: return "doc.on.doc"
        case .open: return "arrow.up.right.square"
        case .refresh: return "arrow.clockwise"
        case .remove: return "trash"
        }
    }

    public var isDestructive: Bool { self == .remove }
}

/// One grouped section in Kiri Table mode (or grouped Cards mode).
public struct AllLinksSection: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let isAttention: Bool
    public let rows: [AllLinksRow]

    public var count: Int { rows.count }

    public init(id: String, title: String, isAttention: Bool, rows: [AllLinksRow]) {
        self.id = id
        self.title = title
        self.isAttention = isAttention
        self.rows = rows
    }
}

/// One table or card row: the popover's `RowModel` plus the fields the window adds.
public struct AllLinksRow: Sendable, Equatable, Identifiable {
    public var id: String { row.id }
    public let row: RowModel
    public let tab: AllLinksTab
    public let statusFilter: AllLinksStatusFilter
    public let needsAttention: Bool
    public let attentionReason: String?
    public let statusPillLabel: String
    public let owner: String
    public let livesOn: String
    public let expires: String
    /// Cloud rows only; blank for every other row.
    public let views: Int?
    /// Formatted size when available; nil when the CLI did not report a byte size.
    public let sizeText: String?
    /// `created today`, `created yesterday`, `created 3d ago`; nil when the CLI gave no day.
    public let created: String?
    /// The state word when the link does not answer (`Owner offline`, `Paused`, `Expired`).
    public let stateWord: String?

    public var dimmed: Bool { tab == .expired }
    /// Copy is off for an expired or removed link (DEC-52).
    public var canCopy: Bool { tab != .expired && row.canCopy }
    public var canOpen: Bool { canCopy }
    public var canRefresh: Bool { RowMenu.items(for: row).contains(.refresh) }
    public var removable: Bool { LinkRemoval.allowed(for: row) }

    /// Owner section header title (`Me` for the viewer's own links, member name otherwise).
    public var ownerGroupTitle: String {
        if row.own { return "Me" }
        return owner.isEmpty ? "Unknown" : owner
    }

    public var accessibilityLabel: String {
        var parts = [row.title, owner, livesOn, "expires \(expires)"]
        if let stateWord { parts.insert(stateWord, at: 1) }
        else if let attentionReason { parts.insert(attentionReason, at: 1) }
        if let views { parts.append(views == 1 ? "1 view" : "\(views) views") }
        return parts.joined(separator: ", ")
    }
}

/// The window's own state: a filter/tab, display mode, grouping, query and selection. Pure, so
/// unit tests cover every move.
public struct AllLinksState: Sendable, Equatable {
    public var tab: AllLinksTab = .all
    public var query = ""
    public var selection: Set<String> = []
    public var displayMode: AllLinksDisplayMode = .cards
    public var groupBy: AllLinksGroupBy = .status

    public var statusFilter: AllLinksStatusFilter {
        get { AllLinksStatusFilter(tab: tab) }
        set { tab = newValue.tab }
    }

    public init(
        tab: AllLinksTab = .all,
        query: String = "",
        selection: Set<String> = [],
        displayMode: AllLinksDisplayMode = .cards,
        groupBy: AllLinksGroupBy = .status
    ) {
        self.tab = tab
        self.query = query
        self.selection = selection
        self.displayMode = displayMode
        self.groupBy = groupBy
    }

    public init(
        statusFilter: AllLinksStatusFilter,
        displayMode: AllLinksDisplayMode = .cards,
        groupBy: AllLinksGroupBy = .status,
        query: String = "",
        selection: Set<String> = []
    ) {
        self.tab = statusFilter.tab
        self.query = query
        self.selection = selection
        self.displayMode = displayMode
        self.groupBy = groupBy
    }

    /// A tab change clears the selection, as the design does.
    public mutating func show(_ next: AllLinksTab) {
        tab = next
        selection = []
    }

    /// A status pill change clears the selection, keeping tab and filter in sync.
    public mutating func setFilter(_ next: AllLinksStatusFilter) {
        tab = next.tab
        selection = []
    }

    public mutating func toggle(_ id: String) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    /// Select all: selects every visible row, or clears them when all are already selected.
    public mutating func selectAll(_ visible: [AllLinksRow]) {
        let ids = Set(visible.map(\.id))
        if !ids.isEmpty, ids.isSubset(of: selection) { selection.subtract(ids) } else { selection.formUnion(ids) }
    }

    public mutating func clear() { selection = [] }
}

/// What the All links window shows for the current tenant. Pure: the CLI's `link_state` and
/// expiry decide every bucket; the window never fabricates unbuilt verbs.
public struct AllLinksModel: Sendable, Equatable {
    /// Active links expiring within 6 hours surface in the Attention bucket.
    public static let expiringSoonSeconds: Int = 6 * 3_600

    public let profile: String
    public let host: String
    public let all: [AllLinksRow]
    public let rows: [AllLinksRow]
    public let sections: [AllLinksSection]
    public let counts: [AllLinksTab: Int]
    public let filterCounts: [AllLinksStatusFilter: Int]
    public let state: AllLinksState
    public let emptyText: String?

    public static let columns = ["Name", "Owner", "Lives on", "Expires", "Views"]

    public init(entry: ProfileEntry?, state: AllLinksState, now: Date = Date()) {
        self.state = state
        profile = entry?.name ?? ""
        host = entry?.state?.host ?? entry?.name ?? ""
        let snapshot = entry?.state
        let role = entry.map { ProfileView(entry: $0).role } ?? .unset
        let built = (snapshot?.shares ?? []).map { share in
            Self.row(for: share, profile: entry?.name ?? "", snapshot: snapshot, role: role, now: now)
        }
        all = built
        let tabCounts = Dictionary(uniqueKeysWithValues: AllLinksTab.allCases.map { tab in
            (tab, tab == .all ? built.count : built.filter { $0.tab == tab }.count)
        })
        counts = tabCounts
        filterCounts = Dictionary(uniqueKeysWithValues: AllLinksStatusFilter.allCases.map { filter in
            (filter, tabCounts[filter.tab] ?? 0)
        })
        let needle = state.query.trimmingCharacters(in: .whitespaces).lowercased()
        var shown = state.tab == .all ? built : built.filter { $0.tab == state.tab }
        if !needle.isEmpty {
            shown = shown.filter {
                "\($0.row.title) \($0.owner) \($0.livesOn) \($0.row.url)".lowercased().contains(needle)
            }
        }
        rows = shown
        sections = Self.group(shown, by: state.groupBy)
        emptyText = shown.isEmpty ? (needle.isEmpty ? "Nothing here." : "No links match.") : nil
    }

    // MARK: grouping

    static func group(_ rows: [AllLinksRow], by axis: AllLinksGroupBy) -> [AllLinksSection] {
        switch axis {
        case .status:
            let attention = rows.filter(\.needsAttention)
            let active = rows.filter { !$0.needsAttention && !$0.dimmed }
            let expired = rows.filter(\.dimmed)
            var result: [AllLinksSection] = []
            if !attention.isEmpty {
                result.append(AllLinksSection(id: "status:attention", title: "Needs Attention", isAttention: true, rows: attention))
            }
            if !active.isEmpty {
                result.append(AllLinksSection(id: "status:active", title: "Active", isAttention: false, rows: active))
            }
            if !expired.isEmpty {
                result.append(AllLinksSection(id: "status:expired", title: "Expired", isAttention: false, rows: expired))
            }
            return result
        case .owner:
            var buckets: [String: [AllLinksRow]] = [:]
            for row in rows {
                buckets[row.ownerGroupTitle, default: []].append(row)
            }
            let orderedKeys = buckets.keys.sorted { lhs, rhs in
                if lhs == "Me" { return rhs != "Me" }
                if rhs == "Me" { return false }
                let cmp = lhs.localizedCaseInsensitiveCompare(rhs)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return lhs < rhs
            }
            return orderedKeys.compactMap { key in
                guard let groupRows = buckets[key], !groupRows.isEmpty else { return nil }
                return AllLinksSection(id: "owner:\(key)", title: key, isAttention: false, rows: groupRows)
            }
        }
    }

    // MARK: rows

    static func isExpiringSoon(_ share: Share, expired: Bool, now: Date) -> Bool {
        guard !expired, share.kind != "live", share.expires != 0 else { return false }
        let remaining = share.expires - Int(now.timeIntervalSince1970)
        return remaining > 0 && remaining <= expiringSoonSeconds
    }

    static func row(for share: Share, profile: String, snapshot: Snapshot?, role: Role, now: Date) -> AllLinksRow {
        let model = PopoverViewModel.row(for: share, profile: profile, state: snapshot, role: role, scope: .team, now: now)
        let expired = PopoverViewModel.isExpired(share, now: now)
        let expiringSoon = isExpiringSoon(share, expired: expired, now: now)
        let needsAttention = !expired && (model.state != .live || expiringSoon)
        let tab: AllLinksTab = expired ? .expired : (needsAttention ? .needsLook : .live)
        let statusFilter = AllLinksStatusFilter(tab: tab)
        let owner = PopoverViewModel.ownerName(of: share, state: snapshot, role: role) ?? ""
        let place = share.storage == "cloud" ? "cloud" : (model.own ? "this Mac" : model.machine)
        let expires = expiresText(share, expired: expired, now: now)
        let pill = statusPill(state: model.state, expired: expired, expiringSoon: expiringSoon, expires: expires)
        let reason = attentionReason(state: model.state, expired: expired, expiringSoon: expiringSoon, expires: expires, owner: owner, machine: model.machine)
        return AllLinksRow(
            row: model,
            tab: tab,
            statusFilter: statusFilter,
            needsAttention: needsAttention,
            attentionReason: reason,
            statusPillLabel: pill,
            owner: owner,
            livesOn: place,
            expires: expires,
            views: share.storage == "cloud" ? share.views : nil,
            sizeText: nil,
            created: createdText(model.age),
            stateWord: stateWord(model.state, expired: expired)
        )
    }

    static func statusPill(state: LinkState, expired: Bool, expiringSoon: Bool, expires: String) -> String {
        if expired { return "Expired" }
        switch state {
        case .live:
            return expiringSoon ? "Expiring in \(expires)" : "Active"
        case .offline: return "Target offline"
        case .paused: return "Owner paused"
        case .revoked: return "Removed by admin"
        case .expired: return "Expired"
        case .gateMissing: return "No login gate"
        case .shadowed: return "Replaced"
        }
    }

    static func attentionReason(
        state: LinkState,
        expired: Bool,
        expiringSoon: Bool,
        expires: String,
        owner: String,
        machine: String
    ) -> String? {
        if expired { return nil }
        switch state {
        case .live:
            return expiringSoon ? "Expiring in \(expires)" : nil
        case .offline:
            return machine.isEmpty ? "Host offline (visitors get 503)" : "Host \(machine) offline (visitors get 503)"
        case .paused:
            return owner.isEmpty ? "Owner is paused (visitors get 503)" : "Owner \(owner) is paused (visitors get 503)"
        case .revoked:
            return "Removed by admin"
        case .gateMissing:
            return "Login gate is missing"
        case .shadowed:
            return "Replaced by a newer link"
        case .expired:
            return nil
        }
    }

    static func expiresText(_ share: Share, expired: Bool, now: Date) -> String {
        if expired { return "Expired" }
        if share.kind == "live" { return "Live" }
        if share.expires == 0 { return "Never" }
        let left = LinkView.timeLeft(of: share, now: now) ?? "Never"
        return left.replacingOccurrences(of: " left", with: "")
    }

    static func createdText(_ age: String?) -> String? {
        guard let age else { return nil }
        if age == "today" { return "created today" }
        if age == "1d" { return "created yesterday" }
        return "created \(age) ago"
    }

    static func stateWord(_ state: LinkState, expired: Bool) -> String? {
        if expired { return "Expired" }
        switch state {
        case .live, .shadowed: return nil
        case .offline: return "Owner offline"
        case .paused: return "Paused"
        case .revoked: return "Removed by admin"
        case .expired: return "Expired"
        case .gateMissing: return "No login gate"
        }
    }

    // MARK: quick-action CLI argv mapping (shipped verbs only)

    public static func cliArgv(for action: AllLinksQuickAction, row: AllLinksRow) -> [String]? {
        switch action {
        case .copyURL, .open:
            return nil
        case .refresh:
            guard row.canRefresh, !row.row.profile.isEmpty else { return nil }
            return ProfileArgs.refresh(row.row.profile, id: row.id)
        case .remove:
            guard row.removable, !row.row.profile.isEmpty else { return nil }
            return LinkRemoval.argv(for: row.row)
        }
    }

    // MARK: footer and bulk bar

    public var footer: String {
        let mine = all.filter(\.row.own).count
        return "\(all.count) \(all.count == 1 ? "link" : "links") · \(mine) yours · Views are counted for cloud links only"
    }

    /// Only rows on screen count: a search that hides a selected row also takes it out of every bulk action.
    public var selectedRows: [AllLinksRow] { rows.filter { state.selection.contains($0.id) } }
    public var selectedText: String { "\(selectedRows.count) selected" }

    // MARK: bulk actions

    /// One URL per line, in table order; an expired or removed link is skipped (its Copy is off).
    public var bulkCopyText: String { selectedRows.filter(\.canCopy).map(\.row.url).joined(separator: "\n") }

    public var bulkCopyCount: Int { selectedRows.filter(\.canCopy).count }

    public static func copiedSentence(_ count: Int) -> String {
        count == 1 ? "Copied 1 link." : "Copied \(count) links, one per line."
    }

    /// The links a bulk Remove acts on: own links, and another member's link when the viewer is
    /// an admin (that one is revoked, not removed).
    public var bulkRemovable: [AllLinksRow] { selectedRows.filter(\.removable) }

    /// One `rm <id>...` for every removable id: another member's link is revoked by the same verb.
    public var bulkRemoveArgv: [String]? {
        let ids = bulkRemovable.map(\.id)
        guard !ids.isEmpty, !profile.isEmpty else { return nil }
        return ProfileArgs.argv(profile, ["rm"] + ids)
    }

    public var bulkRemoveSentence: String {
        let rows = bulkRemovable
        let revoked = rows.filter { !$0.row.own }.count
        let removed = rows.count - revoked
        if revoked == 0 { return "Removed \(removed) \(removed == 1 ? "link" : "links"). \(removed == 1 ? "It stops" : "They stop") answering." }
        if removed == 0 { return "Revoked \(revoked) \(revoked == 1 ? "link" : "links"). \(revoked == 1 ? "It stops" : "They stop") answering now; the files stay on their machines." }
        return "Removed \(removed) and revoked \(revoked). They stop answering."
    }
}
