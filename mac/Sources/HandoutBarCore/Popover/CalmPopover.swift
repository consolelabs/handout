import Foundation

/// The calm popover's pure parts: the slice of recent links, the height budget, the one-line
/// micro-proof footer and the grouped menu rows. The views only draw what these say.
public enum CalmPopover {
    public static let width: CGFloat = 332
    /// The popover never grows past this, so its recent list never needs a scrollbar.
    public static let maxHeight: CGFloat = 480
    public static let maxRecent = 4

    /// Heights of the resting layout, in points (header, drop strip, rows, menu, footer).
    enum Metrics {
        static let header: CGFloat = 40
        static let dropStrip: CGFloat = 56
        static let divider: CGFloat = 11
        static let sectionLabel: CGFloat = 22
        static let rowHeight: CGFloat = 40
        static let listPadding: CGFloat = 8
        static let menuRow: CGFloat = 28
        static let menuPadding: CGFloat = 8
        static let footer: CGFloat = 37
        /// A failure sentence of three lines plus its next-step line and Copy button.
        static let failureFooter: CGFloat = 85
    }

    /// The popover's height with `rows` link or placeholder rows, the four menu rows and either
    /// the one-line footer or a failure footer.
    public static func height(rows: Int, tallFooter: Bool) -> CGFloat {
        Metrics.header + Metrics.dropStrip + Metrics.divider + Metrics.sectionLabel
            + CGFloat(rows) * Metrics.rowHeight + Metrics.listPadding
            + Metrics.divider + CGFloat(PopoverMenuItem.all.count) * Metrics.menuRow + Metrics.menuPadding
            + (tallFooter ? Metrics.failureFooter : Metrics.footer)
    }

    /// The tallest the popover gets in any state the slots allow: four rows under a one-line
    /// footer, or three under a failure footer.
    public static var worstCaseHeight: CGFloat {
        max(height(rows: slotCount(tallFooter: false), tallFooter: false), height(rows: slotCount(tallFooter: true), tallFooter: true))
    }

    /// Row slots: four, one fewer while a failure sentence makes the footer tall.
    static func slotCount(tallFooter: Bool) -> Int { tallFooter ? maxRecent - 1 : maxRecent }

    /// At most four links, links that answer first, the CLI's order inside each group.
    /// A General count under four still applies; one above it never raises the cap.
    public static func recent(_ rows: [RowModel], limit: Int = maxRecent) -> [RowModel] {
        let cap = max(0, min(limit, maxRecent))
        let answering = rows.filter { !$0.dimmed }
        let rest = rows.filter(\.dimmed)
        return Array((answering + rest).prefix(cap))
    }

    /// Placeholders of files being published and recent links share the slots, so a queue of
    /// uploads or a tall failure footer never makes the popover taller than the budget.
    public static func slots(uploads: Int, recents: Int, tallFooter: Bool = false) -> (uploads: Int, recents: Int) {
        let total = slotCount(tallFooter: tallFooter)
        let up = min(max(0, uploads), total)
        return (up, min(max(0, recents), total - up))
    }
}

/// Where a tenant's links live, for the footer and the header tag.
public enum PopoverStorage: Sendable, Equatable {
    case cloud, localMac, quickTunnel

    public var label: String {
        switch self {
        case .cloud: return "Cloudflare R2"
        case .localMac: return "Local Mac"
        case .quickTunnel: return "Quick tunnel"
        }
    }

    /// The short word of the header tag.
    var tagWord: String {
        switch self {
        case .cloud: return "R2"
        case .localMac: return "Local"
        case .quickTunnel: return "Tunnel"
        }
    }

    /// From the CLI's own keys: a quick role is a tunnel; an R2 profile, or an origin whose default is the bucket, is R2.
    public static func of(_ state: Snapshot?, role: Role) -> PopoverStorage {
        if role == .quick { return .quickTunnel }
        if role == .r2Profile || state?.backend == "r2" { return .cloud }
        if state?.r2 == true, state?.storageDefault == "cloud" { return .cloud }
        return .localMac
    }
}

/// The one quiet line under the menu: `Ready · 12 active · Cloudflare R2`, or the same facts
/// without `Ready` beside an amber `N need a look` when something wants attention. `Ready`
/// also needs the CLI to call the tenant healthy: a stopped service or a down tunnel drops it.
public struct MicroProof: Sendable, Equatable {
    /// Links that answer a visitor now (`link_state` live), not every row the CLI lists.
    public let activeCount: Int
    public let storage: PopoverStorage
    public let attention: Int
    public let ready: Bool

    public init(activeCount: Int, storage: PopoverStorage, attention: Int, ready: Bool = true) {
        self.activeCount = max(0, activeCount)
        self.storage = storage
        self.attention = max(0, attention)
        self.ready = ready
    }

    /// True when the footer may say `Ready` and the header dot may stay green.
    public var isCalm: Bool { ready && attention == 0 }

    public var text: String {
        let facts = "\(activeCount) active · \(storage.label)"
        return isCalm ? "Ready · \(facts)" : facts
    }

    /// Nil when nothing needs a look.
    public var attentionText: String? { attention > 0 ? "\(attention) need a look" : nil }
}

/// One grouped menu row with its right-aligned shortcut.
public struct PopoverMenuItem: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable, Equatable { case shareFile, allLinks, members, settings }

    public var id: String { kind.rawValue }
    public let kind: Kind
    public let title: String
    /// The key of the shortcut, for `.keyboardShortcut`.
    public let key: Character
    public let usesShift: Bool
    public var usesCommand: Bool { true }

    public var shortcutDisplay: String { (usesShift ? "⇧" : "") + "⌘" + String(key).uppercased() }

    public static let all: [PopoverMenuItem] = [
        PopoverMenuItem(kind: .shareFile, title: "Share File or Folder…", key: "n", usesShift: false),
        PopoverMenuItem(kind: .allLinks, title: "All Links…", key: "k", usesShift: false),
        PopoverMenuItem(kind: .members, title: "Members & Invites…", key: "m", usesShift: true),
        PopoverMenuItem(kind: .settings, title: "Settings…", key: ",", usesShift: false),
    ]
}

/// Where a menu row, the attention link or a menu shortcut lands. The app's router runs this
/// value; nothing outside `PopoverRouting` decides which filter or pane a route opens.
public enum AppRoute: Sendable, Equatable, Hashable {
    case filePicker
    /// The All links window, opened on this status filter.
    case allLinks(AllLinksStatusFilter)
    /// The Settings window, opened on this pane.
    case settings(SettingsPane)
}

public enum PopoverRouting {
    public static func route(for kind: PopoverMenuItem.Kind) -> AppRoute {
        switch kind {
        case .shareFile: return .filePicker
        case .allLinks: return .allLinks(.all)
        case .members: return .settings(.members)
        case .settings: return .settings(.general)
        }
    }

    /// The footer's amber `N need a look`: All links, already filtered to what needs a look.
    public static let attention: AppRoute = .allLinks(.attention)

    /// The menu row a key press belongs to: Command plus the row's key, Shift only where the row
    /// uses it, no Option or Control. `key` is the typed character, any case.
    public static func item(forKey key: String, command: Bool, shift: Bool, option: Bool, control: Bool) -> PopoverMenuItem? {
        guard command, !option, !control else { return nil }
        let typed = key.lowercased()
        return PopoverMenuItem.all.first { String($0.key) == typed && $0.usesShift == shift }
    }

    /// The route of a key press, or nil when it is not one of the four menu shortcuts.
    public static func route(forKey key: String, command: Bool, shift: Bool, option: Bool, control: Bool) -> AppRoute? {
        item(forKey: key, command: command, shift: shift, option: option, control: control).map { route(for: $0.kind) }
    }
}
