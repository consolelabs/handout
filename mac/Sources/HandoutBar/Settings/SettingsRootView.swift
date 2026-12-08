import HandoutBarCore
import SwiftUI

/// The macOS Sequoia Settings window: `210pt` translucent left sidebar with tenant identity card,
/// colored rounded-square SF Symbol icon tiles, `About` pinned at bottom, and grouped inset card panes.
struct SettingsRootView: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    static let width: CGFloat = 840
    static let minWidth: CGFloat = 820
    static let defaultHeight: CGFloat = 600
    static let minHeight: CGFloat = 540
    static let sidebarWidth: CGFloat = 210

    var body: some View {
        let t = SettingsTheme(scheme)
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                sidebar(t)
                    .frame(width: Self.sidebarWidth)
                Rectangle()
                    .fill(t.separator)
                    .frame(width: 0.5)
                detailColumn(t)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            // A sheet is modal in behavior too: nothing behind it takes focus or VoiceOver.
            .disabled(store.sheet != nil)
            .accessibilityHidden(store.sheet != nil)
            if let sheet = store.sheet {
                SheetOverlay(store: store, content: sheet)
            }
        }
        .frame(minWidth: Self.minWidth, idealWidth: Self.width, minHeight: Self.minHeight, idealHeight: Self.defaultHeight)
        .ignoresSafeArea(.container, edges: .top)
        .windowSurface()
        .onExitCommand { store.escape() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Handout Bar Settings")
    }

    // MARK: - Translucent Sidebar (210pt)

    private func sidebar(_ t: SettingsTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Room for traffic lights in fullSizeContentView
            Spacer().frame(height: 36)

            tenantIdentityCard(t)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(store.primaryTabs, id: \.self) { pane in
                    SidebarRow(pane: pane, selected: store.pane == pane) {
                        store.pane = pane
                    }
                }
            }
            .padding(.horizontal, 10)
            .focusable()
            .suppressFocusRing()
            .onMoveCommand { direction in
                guard direction == .up || direction == .down || direction == .left || direction == .right else { return }
                let forward = direction == .down || direction == .right
                store.pane = SettingsTabs.moved(from: store.pane, forward: forward, in: store.visibleTabs)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Settings sections")

            Spacer(minLength: 12)

            Rectangle()
                .fill(t.separator)
                .frame(height: 0.5)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(store.bottomTabs, id: \.self) { pane in
                    SidebarRow(pane: pane, selected: store.pane == pane) {
                        store.pane = pane
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 12)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(sidebarBackground(t))
    }

    @ViewBuilder
    private func sidebarBackground(_ t: SettingsTheme) -> some View {
        if reduceTransparency {
            t.surface.ignoresSafeArea()
        } else {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(t.surface.opacity(scheme == .dark ? 0.25 : 0.35))
                .ignoresSafeArea()
        }
    }

    private func tenantIdentityCard(_ t: SettingsTheme) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: [t.color(RGB(hex: "#007aff")), t.color(RGB(hex: "#5856d6"))],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 30, height: 30)
                .overlay(
                    Text("H")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(store.identityHost)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(t.label)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(store.identitySubtitle)
                    .font(.system(size: 11))
                    .foregroundColor(t.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(t.field.opacity(scheme == .dark ? 0.55 : 0.72)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(t.separator, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings-identity")
    }

    // MARK: - Detail Column

    private func detailColumn(_ t: SettingsTheme) -> some View {
        VStack(spacing: 0) {
            detailHeader(t)
            Rectangle().fill(t.separator).frame(height: 0.5)
            paneBody
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if let notice = store.notice {
                noticeBar(notice, t)
            }
        }
        .background(t.surface)
    }

    private func detailHeader(_ t: SettingsTheme) -> some View {
        HStack(spacing: 10) {
            Text(store.pane.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(t.label)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("settings-title")
            Spacer(minLength: 8)
            if let pill = store.headerStatusPill {
                SettingsStatusPill(text: pill.text, tone: pill.tone)
                    .accessibilityIdentifier("settings-status-pill")
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var paneBody: some View {
        switch store.pane {
        case .general:
            GeneralPane(store: store)
        case .storageDomain:
            TenantsPane(store: store)
        case .members:
            MembersPane(store: store)
        case .defaultsExpiry:
            DefaultsExpiryPane(store: store)
        case .diagnostics:
            AdvancedPane(store: store)
        case .about:
            AboutPane(store: store)
        }
    }

    private func noticeBar(_ notice: Notice, _ t: SettingsTheme) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(t.separator).frame(height: 0.5)
            HStack(spacing: 6) {
                Image(systemName: notice.tone == .ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(notice.tone == .ok ? t.ok : t.attentionInk)
                Text(notice.text)
                    .font(t.bodyFont)
                    .foregroundColor(t.label)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings-notice")
        }
    }
}

private struct SidebarRow: View {
    let pane: SettingsPane
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let t = SettingsTheme(scheme)
        Button(action: action) {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(t.color(RGB(hex: pane.tileColorHex)))
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: pane.symbol)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                    )
                    .accessibilityHidden(true)
                Text(pane.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .medium))
                    .foregroundColor(selected ? t.label : t.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(selected ? t.selection : (hovered ? t.hover : .clear))
            )
            .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityIdentifier("tab-\(pane.rawValue)")
        .accessibilityLabel(pane.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct SmallText: View {
    let text: String
    init(_ text: String) { self.text = text }
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text(text).font(SettingsTheme(scheme).metaFont).foregroundColor(SettingsTheme(scheme).secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    @ViewBuilder
    func suppressFocusRing() -> some View {
        if #available(macOS 14.0, *) {
            focusEffectDisabled()
        } else {
            self
        }
    }
}
