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
    }

    /// The tallest the resting popover gets: four rows, the four menu rows and a one-line footer.
    /// A failure sentence with its next step grows the footer past this for a moment; a toast does not.
    public static var worstCaseHeight: CGFloat {
        Metrics.header + Metrics.dropStrip + Metrics.divider + Metrics.sectionLabel
            + CGFloat(maxRecent) * Metrics.rowHeight + Metrics.listPadding
            + Metrics.divider + CGFloat(PopoverMenuItem.all.count) * Metrics.menuRow + Metrics.menuPadding
            + Metrics.footer
    }

    /// At most four links, links that answer first, the CLI's order inside each group.
    /// A General count under four still applies; one above it never raises the cap.
    public static func recent(_ rows: [RowModel], limit: Int = maxRecent) -> [RowModel] {
        let cap = max(0, min(limit, maxRecent))
        let answering = rows.filter { !$0.dimmed }
        let rest = rows.filter(\.dimmed)
        return Array((answering + rest).prefix(cap))
    }

    /// Placeholders of files being published and recent links share the four slots, so a
    /// queue of uploads never makes the popover taller.
    public static func slots(uploads: Int, recents: Int) -> (uploads: Int, recents: Int) {
        let up = min(max(0, uploads), maxRecent)
        return (up, min(max(0, recents), maxRecent - up))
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
/// without `Ready` beside an amber `N need a look` when something wants attention.
public struct MicroProof: Sendable, Equatable {
    public let activeCount: Int
    public let storage: PopoverStorage
    public let attention: Int

    public init(activeCount: Int, storage: PopoverStorage, attention: Int) {
        self.activeCount = max(0, activeCount)
        self.storage = storage
        self.attention = max(0, attention)
    }

    public var text: String {
        let facts = "\(activeCount) active · \(storage.label)"
        return attention > 0 ? facts : "Ready · \(facts)"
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

/// Where a menu row or the attention link lands. The dedicated routes are optional handlers
/// the app wires later; without one the row falls back to a surface that exists today.
public enum PopoverDestination: Sendable, Equatable {
    case filePicker, allLinks, allLinksAttention, issues, membersWindow, settingsGeneral, settingsMembers
}

public enum PopoverRouting {
    public static func destination(for kind: PopoverMenuItem.Kind, hasMembersHandler: Bool) -> PopoverDestination {
        switch kind {
        case .shareFile: return .filePicker
        case .allLinks: return .allLinks
        case .members: return hasMembersHandler ? .membersWindow : .settingsMembers
        case .settings: return .settingsGeneral
        }
    }

    /// The footer's amber link. Without a dedicated All Links route the needs-a-look screen opens,
    /// since it carries each line's action (Open, Remove, Copy request) and All Links does not yet.
    public static func attention(hasHandler: Bool) -> PopoverDestination {
        hasHandler ? .allLinksAttention : .issues
    }
}
