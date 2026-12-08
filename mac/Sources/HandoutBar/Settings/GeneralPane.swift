import HandoutBarCore
import SwiftUI

/// Settings > General: grouped Sequoia inset cards (`12pt` radius, bold section headings,
/// hairline dividers, 1 control per row, right-aligned switches and pickers).
struct GeneralPane: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Startup & Menu Bar")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "Open Handout Bar at login",
                            subtitle: "Starts quietly in the menu bar with no Dock icon."
                        ) {
                            Toggle("", isOn: Binding(get: { store.openAtLogin }, set: store.setOpenAtLogin))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(t.info)
                                .accessibilityLabel("Open Handout Bar at login")
                                .accessibilityIdentifier("g-login")
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Global popover shortcut",
                            subtitle: store.hotkeyMessage() ?? "Opens the menu-bar popover from any space."
                        ) {
                            HStack(spacing: 6) {
                                if store.hotkeyMessage() != nil {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(t.attentionInk)
                                        .accessibilityIdentifier("g-shortcut-status")
                                }
                                Text("⌃⌥S")
                                    .font(t.monoFont)
                                    .foregroundColor(t.label)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(t.surface))
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(t.border, lineWidth: 0.5))
                                    .accessibilityIdentifier("g-shortcut")
                            }
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Menu shows",
                            subtitle: "Default scope when opening the menu. Switch anytime in the popover."
                        ) {
                            SBSegmented(
                                options: [(LinkScope.mine, "My links"), (LinkScope.team, "Team links")],
                                selection: Binding(get: { store.menuShows }, set: store.setMenuShows),
                                small: true,
                                idPrefix: "g-scope"
                            )
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Recent links in popover",
                            subtitle: "Keeps the menu-bar popover compact and easy to scan."
                        ) {
                            SBPopup(
                                options: PopoverPrefs.recentChoices.map { ($0, "\($0)") },
                                selection: Binding(get: { store.recentCount }, set: store.setRecent),
                                id: "g-count",
                                label: "Recent links"
                            )
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "After Publishing")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "Copy link to clipboard",
                            subtitle: "Copies the published URL immediately after sharing."
                        ) {
                            Toggle("", isOn: Binding(get: { store.copyAfter }, set: store.setCopyAfter))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(t.info)
                                .accessibilityLabel("Copy link to clipboard")
                                .accessibilityIdentifier("g-copy")
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Show a notification",
                            subtitle: "Displays a macOS banner when a new share is ready."
                        ) {
                            Toggle("", isOn: Binding(get: { store.notifyAfter }, set: store.setNotifyAfter))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(t.info)
                                .accessibilityLabel("Show a notification")
                                .accessibilityIdentifier("g-notify")
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Notifications")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "Machine serving links goes offline",
                            subtitle: "Alerts when a local origin stops answering."
                        ) {
                            Toggle("", isOn: Binding(get: { store.notifyOffline }, set: store.setNotifyOffline))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(t.info)
                                .accessibilityLabel("Notify when a machine goes offline")
                                .accessibilityIdentifier("g-n1")
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Link is about to expire",
                            subtitle: "Alerts before an active link expires."
                        ) {
                            Toggle("", isOn: Binding(get: { store.notifyExpiry }, set: store.setNotifyExpiry))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(t.info)
                                .accessibilityLabel("Notify when a link is about to expire")
                                .accessibilityIdentifier("g-n2")
                        }
                        if SettingsTabs.showsMembers(store.profiles) {
                            SettingsInsetDivider()
                            SettingsInsetRow(
                                title: "Member needs a look",
                                subtitle: "Alerts when a member is paused, offline with live links, or expired."
                            ) {
                                Toggle("", isOn: Binding(get: { store.notifyMember }, set: store.setNotifyMember))
                                    .toggleStyle(.switch)
                                    .labelsHidden()
                                    .tint(t.info)
                                    .accessibilityLabel("Notify when a member needs a look")
                                    .accessibilityIdentifier("g-n3")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }
}
