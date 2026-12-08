import HandoutBarCore
import SwiftUI

/// The Members tab's own state: the last `member ls --json` read, Reflex/Kiri status filter
/// pills, display mode (`Cards` | `Table`), search query, and open row menu.
/// `SettingsStore` loads it when the tab opens and after each member action (DEC-54), never on
/// the 60 s poll.
@MainActor
final class MembersStore: ObservableObject {
    @Published private(set) var list: MemberList?
    /// The CLI's sentence when `member ls` failed; shown in place of the list.
    @Published private(set) var failure: String?
    @Published private(set) var loading = false
    /// Legacy filter kept for compatibility with screenshot hooks; syncs `statusFilter`.
    @Published var filter: MemberFilter = .all {
        didSet {
            switch filter {
            case .all: if statusFilter == .attention { statusFilter = .all }
            case .needsLook: statusFilter = .attention
            case .removed: break
            }
        }
    }
    @Published var statusFilter: MemberStatusFilter = .all
    @Published var displayMode: MemberDisplayMode = .cards
    @Published var query = ""
    /// The member id whose row menu is open.
    @Published var menuMember: String?
    /// The row Needs a look pointed at ("Open Members").
    @Published var highlighted: String?
    /// The profile the list was read for.
    @Published private(set) var profile: String?
    private var pointedName: String?
    private var requestCounter = 0
    /// True while the ask opened for the roster is on screen.
    var askPending = false

    /// Each read takes a number; only the newest read may write its answer.
    func newRequest() -> Int {
        requestCounter += 1
        return requestCounter
    }

    func isCurrent(_ request: Int) -> Bool { request == requestCounter }
    private var lastRequest = Date.distantPast

    /// A tab open and the refresh behind it can both ask; one read per second is enough.
    func shouldRequest(now: Date = Date()) -> Bool {
        defer { lastRequest = now }
        return now.timeIntervalSince(lastRequest) > 1
    }

    func begin(profile: String) {
        self.profile = profile
        loading = list == nil
    }

    func loaded(_ list: MemberList, profile: String) {
        self.profile = profile
        self.list = list
        failure = nil
        loading = false
        if let pointedName { point(at: pointedName) }
    }

    func failed(_ sentence: String, profile: String) {
        self.profile = profile
        failure = sentence
        loading = false
    }

    func model(shares: [Share], now: Date = Date()) -> MembersModel {
        if filter == .removed {
            return MembersModel(members: list?.members ?? [], shares: shares, filter: .removed, query: query, now: now)
        }
        return MembersModel(
            members: list?.members ?? [],
            shares: shares,
            statusFilter: statusFilter,
            displayMode: displayMode,
            query: query,
            now: now
        )
    }

    func setStatusFilter(_ next: MemberStatusFilter) {
        filter = next == .attention ? .needsLook : .all
        statusFilter = next
    }

    func record(_ id: String) -> MemberRecord? { list?.members.first { $0.memberID == id } }

    /// A member named by Needs a look: show it in a filter that holds it, with the row marked.
    func point(at name: String) {
        pointedName = name
        guard let found = list?.members.first(where: { $0.name == name }) else { highlighted = nil; return }
        highlighted = found.memberID
        if found.status == "removed" {
            filter = .removed
        } else {
            filter = .all
            statusFilter = .all
        }
    }

    func toggleMenu(_ id: String) { menuMember = menuMember == id ? nil : id }
    func closeMenu() { menuMember = nil }
}
