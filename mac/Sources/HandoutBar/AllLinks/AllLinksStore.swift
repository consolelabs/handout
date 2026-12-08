import AppKit
import Combine
import HandoutBarCore
import SwiftUI

/// The All links window's state: filter, display mode, grouping, query and selection over the
/// popover's last `profiles` read. It holds no CLI state of its own: a Remove or bulk Remove
/// joins the popover's one `pending` list (DEC-70), so its Undo, its clock and its `rm <id>...`
/// are the popover's.
@MainActor
final class AllLinksStore: ObservableObject {
    @Published var state = AllLinksState()
    /// A short confirmation that replaces the footer line (Copied 3 links).
    @Published private(set) var toast: String?
    /// The row that just copied a URL, for brief inline "Copied" feedback.
    @Published private(set) var copiedRowID: String?
    /// Incremented whenever the window or Cmd+K asks to focus the search field.
    @Published private(set) var focusSearchToken: Int = 0
    let popover: PopoverStore
    private var cancellable: AnyCancellable?
    private var toastTask: Task<Void, Never>?
    private var copiedTask: Task<Void, Never>?

    init(popover: PopoverStore) {
        self.popover = popover
        cancellable = popover.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    var entry: ProfileEntry? {
        let profiles = popover.profiles?.profiles ?? []
        return profiles.first { $0.name == popover.currentProfile } ?? profiles.first
    }

    var model: AllLinksModel { AllLinksModel(entry: entry, state: state, now: Date()) }

    /// The window opened: reset query and selection, apply initial filter, focus search.
    func opened(initialFilter: AllLinksStatusFilter = .all) {
        state = AllLinksState(
            statusFilter: initialFilter,
            displayMode: state.displayMode,
            groupBy: state.groupBy
        )
        toast = nil
        copiedRowID = nil
        focusSearchToken += 1
    }

    func focusSearch() {
        focusSearchToken += 1
    }

    func setQuery(_ text: String) { state.query = text }

    func setFilter(_ filter: AllLinksStatusFilter) { state.setFilter(filter) }

    func setDisplayMode(_ mode: AllLinksDisplayMode) { state.displayMode = mode }

    func setGroupBy(_ groupBy: AllLinksGroupBy) { state.groupBy = groupBy }

    func perform(_ action: AllLinksQuickAction, on row: AllLinksRow) {
        switch action {
        case .copyURL: copy(row)
        case .open: open(row)
        case .refresh: refresh(row)
        case .remove: remove(row)
        }
    }

    /// One row's Copy button; the sentence is the popover's own for that link state.
    func copy(_ row: AllLinksRow) {
        let outcome = LinkClick.outcome(for: row.row)
        if outcome.copies, row.canCopy {
            write(row.row.url)
            flashCopied(row.id)
        }
        say(outcome.message)
    }

    func open(_ row: AllLinksRow) {
        guard row.canOpen, let url = URL(string: row.row.url) else { return }
        NSWorkspace.shared.open(url)
        say("Opened \(row.row.title) in browser.")
    }

    func refresh(_ row: AllLinksRow) {
        guard row.canRefresh else { return }
        popover.choose(.refresh, for: row.row)
        say("Refreshing \(row.row.title)...")
    }

    func remove(_ row: AllLinksRow) {
        guard row.removable else { return }
        popover.remove(row.row)
        state.selection.remove(row.id)
    }

    func bulkCopy() {
        let model = self.model
        let count = model.bulkCopyCount
        guard count > 0 else { return }
        write(model.bulkCopyText)
        say(AllLinksModel.copiedSentence(count))
        state.clear()
    }

    func bulkRemove() {
        let model = self.model
        guard let argv = model.bulkRemoveArgv else { return }
        popover.removeBulk(ids: model.bulkRemovable.map(\.id), argv: argv, message: model.bulkRemoveSentence)
        state.clear()
    }

    func undo() { popover.undo() }

    /// The Undo toast of a pending removal, when one is open: its text and whether Undo shows.
    var pendingToast: String? { popover.undoVisible ? popover.state.footer?.text : nil }

    func tick() { if popover.needsClock { popover.tick() } }

    private func write(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func flashCopied(_ id: String) {
        copiedRowID = id
        copiedTask?.cancel()
        copiedTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            if !Task.isCancelled, self?.copiedRowID == id {
                self?.copiedRowID = nil
            }
        }
    }

    private func say(_ text: String) {
        toast = text
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(PopoverState.toastSeconds * 1_000_000_000))
            if !Task.isCancelled { self?.toast = nil }
        }
    }
}
