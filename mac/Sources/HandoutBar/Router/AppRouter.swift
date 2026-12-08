import AppKit
import HandoutBarCore
import os

private let routerLogger = Logger(subsystem: "so.console.handout-bar", category: "router")

/// Where the popover's buttons land: the Settings window, its add sheet and the All links window.
enum SettingsTab: String {
    case general, tenants, members, advanced

    var pane: SettingsPane { SettingsPane(rawValue: rawValue) ?? .general }
}

enum AddSheetKind: String {
    /// Join a team with a code.
    case join
    /// Set up a hostname.
    case setup
}

final class AppRouter {
    static let shared = AppRouter()

    private init() {
        #if DEBUG
        MainActor.assumeIsolated { ShotsHooks.installIfRequested() }
        #endif
    }

    /// The header gear, "Manage tenants…", "Open" and "Open log" of a needs-a-look line.
    /// `member` selects a row of Settings > Members.
    func openSettings(tab: SettingsTab, member: String? = nil) {
        routerLogger.log("openSettings tab=\(tab.rawValue, privacy: .public) member=\(member ?? "-", privacy: .public)")
        MainActor.assumeIsolated { SettingsWindowController.shared.show(pane: tab.pane, member: member) }
    }

    /// "Show all N links…", the All Links row and the footer's attention link, which opens it on
    /// the Needs a look tab.
    func openAllLinks(filter: AllLinksStatusFilter = .all) {
        routerLogger.log("openAllLinks filter=\(filter.rawValue, privacy: .public)")
        MainActor.assumeIsolated { AllLinksWindowController.shared.show(initialFilter: filter) }
    }

    /// Runs a window route of `PopoverRouting`. The file picker is the popover's own, so it
    /// is not routed here and returns false.
    @discardableResult
    func open(_ route: AppRoute) -> Bool {
        switch route {
        case .filePicker:
            return false
        case .allLinks(let filter):
            openAllLinks(filter: filter)
        case .settings(let pane):
            routerLogger.log("openSettings pane=\(pane.rawValue, privacy: .public)")
            MainActor.assumeIsolated { SettingsWindowController.shared.show(pane: pane) }
        }
        return true
    }

    /// The two first-run buttons.
    func openAddSheet(kind: AddSheetKind) {
        routerLogger.log("openAddSheet kind=\(kind.rawValue, privacy: .public)")
        MainActor.assumeIsolated { SettingsWindowController.shared.showAdd(kind) }
    }
}
