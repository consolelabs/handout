import Foundation

/// The sidebar panes of the macOS Sequoia Settings window, in drawing order.
/// Keeps compatibility aliases (`.tenants`, `.advanced`) and raw-value mapping so
/// `AppRouter` and screenshot hooks stay source-compatible with zero edits.
public enum SettingsPane: CaseIterable, Sendable, Equatable, Hashable, RawRepresentable {
    case general
    case storageDomain
    case members
    case defaultsExpiry
    case diagnostics
    case about

    /// Compatibility aliases for legacy callers (`AppRouter`, `ShotsHooks`).
    public static let tenants: SettingsPane = .storageDomain
    public static let advanced: SettingsPane = .diagnostics

    public var rawValue: String {
        switch self {
        case .general: return "general"
        case .storageDomain: return "storage-domain"
        case .members: return "members"
        case .defaultsExpiry: return "defaults-expiry"
        case .diagnostics: return "diagnostics"
        case .about: return "about"
        }
    }

    public init?(rawValue: String) {
        switch rawValue {
        case "general": self = .general
        case "storage-domain", "storage", "tenants": self = .storageDomain
        case "members": self = .members
        case "defaults-expiry", "defaults": self = .defaultsExpiry
        case "diagnostics", "advanced": self = .diagnostics
        case "about": self = .about
        default: return nil
        }
    }

    public var title: String {
        switch self {
        case .general: return "General"
        case .storageDomain: return "Storage & Domain"
        case .members: return "Members"
        case .defaultsExpiry: return "Defaults & Expiry"
        case .diagnostics: return "Diagnostics"
        case .about: return "About"
        }
    }

    /// SF Symbol rendered inside the colored rounded-square sidebar icon tile.
    public var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .storageDomain: return "cloud.fill"
        case .members: return "person.2.fill"
        case .defaultsExpiry: return "clock.fill"
        case .diagnostics: return "waveform.path.ecg"
        case .about: return "info.circle.fill"
        }
    }

    /// Hex color for the rounded-square (`6pt` radius) sidebar icon tile.
    public var tileColorHex: String {
        switch self {
        case .general: return "#007aff"
        case .storageDomain: return "#0d9488"
        case .members: return "#5856d6"
        case .defaultsExpiry: return "#f59e0b"
        case .diagnostics: return "#64748b"
        case .about: return "#8b5cf6"
        }
    }

    /// `About` stays pinned at the bottom of the Sequoia sidebar.
    public var isPinnedBottom: Bool { self == .about }
}

public enum SettingsTabs {
    /// Members shows when any profile is a T2 tenant whose role is not `member`. The tab
    /// only decides to show; `member ls` itself proves the admin token, and its refusal
    /// reads as a sentence inside the tab.
    public static func showsMembers(_ profiles: ProfilesSnapshot?) -> Bool {
        guard let profiles else { return false }
        return profiles.profiles.contains { entry in
            guard entry.error == nil, let state = entry.state, state.tier == "t2" else { return false }
            let role = Role(raw: state.role)
            return role != .member && role != .unset && role != .unknown && role != .migrated
        }
    }

    public static func visible(profiles: ProfilesSnapshot?) -> [SettingsPane] {
        SettingsPane.allCases.filter { $0 != .members || showsMembers(profiles) }
    }

    /// Primary sidebar navigation items (top group above the spacer).
    public static func primaryTabs(profiles: ProfilesSnapshot?) -> [SettingsPane] {
        visible(profiles: profiles).filter { !$0.isPinnedBottom }
    }

    /// Sidebar navigation items pinned to the bottom (`About`).
    public static func bottomTabs(profiles: ProfilesSnapshot?) -> [SettingsPane] {
        visible(profiles: profiles).filter(\.isPinnedBottom)
    }

    /// Up/down or left/right arrows move the selected tab, wrapping at the ends.
    public static func moved(from pane: SettingsPane, forward: Bool, in visible: [SettingsPane]) -> SettingsPane {
        guard let index = visible.firstIndex(of: pane), !visible.isEmpty else { return visible.first ?? .general }
        let count = visible.count
        return visible[(index + (forward ? 1 : count - 1)) % count]
    }
}
