import AppKit
import HandoutBarCore
import SwiftUI

/// Owns the one All links window: resizable (>= 860 pt wide, default 920 x 600; `AllLinksLayout` holds the numbers), the surface
/// painted on its root like Settings. `AppRouter.openAllLinks()` opens it; the status item
/// controller hands it the popover's store.
@MainActor
final class AllLinksWindowController: NSObject, NSWindowDelegate {
    static let shared = AllLinksWindowController()

    static let defaultSize = NSSize(width: AllLinksLayout.defaultWindowWidth, height: AllLinksLayout.defaultWindowHeight)
    static let minSize = NSSize(width: AllLinksLayout.minWindowWidth, height: AllLinksLayout.minWindowHeight)

    private(set) var store: AllLinksStore?
    private var window: NSWindow?
    private var clock: Timer?

    var isShown: Bool { window?.isVisible ?? false }
    var windowNumber: Int { window?.windowNumber ?? 0 }

    #if DEBUG
    var debugWindow: NSWindow? { window }
    #endif

    /// Called once by the status item controller, with the store the popover reads.
    func attach(_ popover: PopoverStore) {
        guard store == nil else { return }
        store = AllLinksStore(popover: popover)
    }

    func show() {
        show(initialFilter: .all)
    }

    func show(initialFilter: AllLinksStatusFilter) {
        guard let store else { return }
        store.opened(initialFilter: initialFilter)
        let window = ensureWindow(store)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        clock?.invalidate()
        clock = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak store] _ in
            MainActor.assumeIsolated { store?.tick() }
        }
    }

    private func ensureWindow(_ store: AllLinksStore) -> NSWindow {
        if let window { return window }
        let hosting = NSHostingController(rootView: AllLinksView(store: store))
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "All links"
        window.minSize = Self.minSize
        window.setContentSize(Self.defaultSize)
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = dark ? SettingsTheme.surfaceDark : SettingsTheme.surfaceLight
            return NSColor(srgbRed: rgb.red / 255, green: rgb.green / 255, blue: rgb.blue / 255, alpha: 1)
        }
        window.delegate = self
        window.center()
        self.window = window
        return window
    }

    func windowWillClose(_ notification: Notification) {
        clock?.invalidate()
        clock = nil
        // A pending bulk removal commits when its window closes; the popover keeps its own mode.
        store?.popover.send(.commitBulk)
    }
}
