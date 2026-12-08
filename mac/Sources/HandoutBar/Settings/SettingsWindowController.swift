import AppKit
import HandoutBarCore
import SwiftUI

/// Owns the one Settings window: macOS Sequoia `840pt` default width (`>= 820pt` min),
/// `210pt` translucent sidebar, grouped inset cards, and modal sheets. `AppRouter` opens it.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    let store = SettingsStore()
    private var window: NSWindow?
    private var refreshTimer: Timer?

    var isShown: Bool { window?.isVisible ?? false }

    func show(pane: SettingsPane, member: String? = nil) {
        let window = ensureWindow()
        store.show(pane: pane)
        if let member { store.pointAtMember(member) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        startRefreshing()
    }

    func showAdd(_ kind: AddSheetKind) {
        show(pane: .storageDomain)
        store.presentAdd(kind)
    }

    private func ensureWindow() -> NSWindow {
        if let window { return window }
        let hosting = NSHostingController(rootView: SettingsRootView(store: store))
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "Handout Bar Settings"
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: SettingsRootView.minWidth, height: SettingsRootView.minHeight)
        window.setContentSize(NSSize(width: SettingsRootView.width, height: SettingsRootView.defaultHeight))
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

    private func startRefreshing() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isShown, !(self.store.flow?.isActive ?? false) else { return }
                Task { await self.store.refresh() }
            }
        }
    }

    func windowWillClose(_ notification: Notification) {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    /// The window number for the screenshot harness.
    var windowNumber: Int { window?.windowNumber ?? 0 }

    #if DEBUG
    var debugWindow: NSWindow? { window }
    #endif
}
