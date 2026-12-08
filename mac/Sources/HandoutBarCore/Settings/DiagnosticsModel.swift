import Foundation

/// Structured diagnostic modal sheets in Settings > Diagnostics.
/// Strictly bound to shipped CLI verbs (`status`, `profiles --json`, `ls`, `prune`, `state`).
public enum DiagnosticSheetKind: String, CaseIterable, Sendable, Equatable, Identifiable {
    case tenantStatus = "tenant-status"
    case profilesShares = "profiles-shares"
    case stateJSON = "state-json"

    public var id: String { rawValue }

    /// Exact set of shipped CLI verbs invoked across all Diagnostics modals.
    public static let shippedVerbs: [String] = ["status", "profiles", "ls", "prune", "state"]

    public var title: String {
        switch self {
        case .tenantStatus: return "Tenant Status"
        case .profilesShares: return "Profiles & Shares"
        case .stateJSON: return "State JSON"
        }
    }

    public var rowTitle: String {
        switch self {
        case .tenantStatus: return "Tenant Status (handout status)"
        case .profilesShares: return "Profiles & Shares (handout profiles / ls)"
        case .stateJSON: return "State JSON snapshot (handout state)"
        }
    }

    public var subtitle: String {
        switch self {
        case .tenantStatus:
            return "Checks local origin service, active shares, and Cloudflare R2 reachability."
        case .profilesShares:
            return "Inspects configured profiles, storage modes, and expired shares ready to prune."
        case .stateJSON:
            return "Inspect or copy redacted handout state output for bug reports and agents."
        }
    }

    public var actionTitle: String {
        switch self {
        case .tenantStatus: return "Run Status Check..."
        case .profilesShares: return "Inspect Profiles..."
        case .stateJSON: return "Inspect JSON..."
        }
    }

    public var commandSummary: String {
        switch self {
        case .tenantStatus: return "handout status"
        case .profilesShares: return "handout profiles --json / handout ls / handout prune"
        case .stateJSON: return "handout state"
        }
    }

    public func primaryArgv(profile: String?) -> [String] {
        switch self {
        case .tenantStatus:
            return scoped(profile, ["status"])
        case .profilesShares:
            return ["profiles", "--json"]
        case .stateJSON:
            return scoped(profile, ["state"])
        }
    }

    public func secondaryArgv(profile: String?) -> [String]? {
        switch self {
        case .profilesShares:
            return scoped(profile, ["ls"])
        case .tenantStatus, .stateJSON:
            return nil
        }
    }

    public func pruneArgv(profile: String?) -> [String]? {
        switch self {
        case .profilesShares:
            return scoped(profile, ["prune"])
        case .tenantStatus, .stateJSON:
            return nil
        }
    }

    private func scoped(_ profile: String?, _ args: [String]) -> [String] {
        guard let profile, !profile.isEmpty else { return args }
        return ProfileArgs.argv(profile, args)
    }
}
