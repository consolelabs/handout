import HandoutBarCore
import SwiftUI

/// Settings > Diagnostics: structured modal sheet launchers (`handout status`, `handout profiles --json` /
/// `ls` / `prune`, `handout state`), CLI runtime & serve log (`state.paths`), and Cloudflare key sources.
struct AdvancedPane: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Status & Inspection")
                    SettingsInsetCard {
                        ForEach(Array(DiagnosticSheetKind.allCases.enumerated()), id: \.element.id) { index, kind in
                            SettingsInsetRow(title: kind.rowTitle, subtitle: kind.subtitle) {
                                Button(kind.actionTitle) { store.openDiagnostic(kind) }
                                    .sbButton(kind == .tenantStatus ? .primary : .normal)
                                    .accessibilityIdentifier("diag-\(kind.rawValue)")
                            }
                            if index < DiagnosticSheetKind.allCases.count - 1 {
                                SettingsInsetDivider()
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "CLI Runtime & Logs")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "handout CLI binary",
                            subtitle: "\(store.cliVersion.map { "Version \($0). " } ?? "")Every action invokes this command."
                        ) {
                            Text(store.cliPath)
                                .font(t.monoFont)
                                .foregroundColor(t.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(maxWidth: 240, alignment: .trailing)
                                .textSelection(.enabled)
                                .accessibilityIdentifier("a-cli")
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Serve log",
                            subtitle: "Opens the active profile's serve log directory from state.paths."
                        ) {
                            Button("Show Serve Log") { store.showServeLog() }
                                .sbButton()
                                .accessibilityIdentifier("a-logs")
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Classic menu style",
                            subtitle: "Use the legacy menu-bar dropdown for one release."
                        ) {
                            Toggle("", isOn: Binding(get: { store.legacyMenu }, set: store.setLegacyMenu))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(t.info)
                                .accessibilityLabel("Use the classic menu")
                                .accessibilityIdentifier("a-legacy")
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Cloudflare Keys")
                    SettingsInsetCard {
                        if store.keyTargets.count > 1 {
                            SettingsInsetRow(
                                title: "Target tenant",
                                subtitle: "Profile used when reading or testing Cloudflare keys."
                            ) {
                                SBPopup(
                                    options: store.keyTargets.map { ($0.name, $0.state?.host ?? $0.name) },
                                    selection: Binding(
                                        get: { store.configTarget?.name ?? "" },
                                        set: { store.keyProfileOverride = $0; store.loadKeysAgain() }
                                    ),
                                    id: "a-tenant",
                                    label: "Keys for"
                                )
                            }
                            SettingsInsetDivider()
                        }
                        KeyInsetSection(store: store, kind: .admin)
                        SettingsInsetDivider()
                        KeyInsetSection(store: store, kind: .minter)
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }
}

/// One Cloudflare key source inside the grouped inset card.
private struct KeyInsetSection: View {
    @ObservedObject var store: SettingsStore
    let kind: KeyKind
    @Environment(\.colorScheme) private var scheme

    private var prefix: String { kind == .admin ? "a-admin" : "a-minter" }

    var body: some View {
        let t = SettingsTheme(scheme)
        let panel = store.panel(kind)
        let choice = store.sourceChoice(kind)
        VStack(alignment: .leading, spacing: 8) {
            SettingsInsetRow(title: kind.title, subtitle: choice == .ask ? kind.askNote : kind.usedFor) {
                SBPopup(
                    options: [
                        (SettingsStore.SourceChoice.onePassword, "From 1Password"),
                        (.command, "From a command"),
                        (.ask, "Ask me each time"),
                    ],
                    selection: Binding(get: { choice }, set: { store.chooseSourceKind(kind, $0) }),
                    id: "\(prefix)-src",
                    label: kind.title
                )
            }

            if choice != .ask {
                VStack(alignment: .leading, spacing: 8) {
                    if choice == .onePassword {
                        HStack(spacing: 8) {
                            pickedRow(panel, t)
                            Button("Choose…") { store.openPicker(kind) }
                                .sbButton()
                                .accessibilityIdentifier("\(prefix)-choose")
                        }
                    } else {
                        SBField(
                            placeholder: "Command that prints the token",
                            text: Binding(get: { panel.commandText }, set: { store.setCommandText(kind, $0) }),
                            mono: true,
                            id: "\(prefix)-cmd",
                            onSubmit: { store.commitCommand(kind) }
                        )
                    }
                    HStack(spacing: 8) {
                        Button { store.runTest(kind) } label: {
                            HStack(spacing: 5) {
                                if panel.test == .running { SBSpinner(size: 10) }
                                Text(panel.test == .running ? "Testing" : "Test")
                            }
                        }
                        .sbButton()
                        .disabled(panel.test == .running)
                        .accessibilityIdentifier("\(prefix)-test")
                        testLine(panel.test, t)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            } else if case .idle = panel.test {
                EmptyView()
            } else {
                testLine(panel.test, t)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
        }
    }

    private func pickedRow(_ panel: KeyPanel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "key").font(.system(size: 12)).foregroundColor(t.secondary)
            if case .onePassword(let item?) = panel.source {
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.itemName).font(.system(size: 13, weight: .medium)).foregroundColor(t.label).lineLimit(1).truncationMode(.tail)
                    Text(item.subtitle).font(t.metaFont).foregroundColor(t.secondary)
                }
            } else {
                Text("No item chosen").font(t.bodyFont).foregroundColor(t.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 6).fill(t.surface))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(t.softBorder, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("\(prefix)-picked")
    }

    @ViewBuilder
    private func testLine(_ state: KeyTestState, _ t: SettingsTheme) -> some View {
        switch state {
        case .idle, .running:
            EmptyView()
        case .passed(let result):
            HStack(spacing: 5) {
                Image(systemName: result.allOK ? "checkmark" : "exclamationmark.triangle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(result.allOK ? t.ok : t.attentionInk)
                Text(result.summary)
                    .font(t.metaFont)
                    .foregroundColor(t.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("\(prefix)-result")
        case .failed(let sentence):
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(t.errorInk)
                Text(sentence)
                    .font(t.metaFont)
                    .foregroundColor(t.errorInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("\(prefix)-result")
        }
    }
}

/// Settings > About: pinned at the bottom of the Sequoia sidebar.
struct AboutPane: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Handout Bar")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "Version",
                            subtitle: "Handout Bar \(store.appVersion) (macOS Sequoia SwiftUI shell)"
                        ) {
                            SettingsStatusPill(text: "Up to date", tone: .ok)
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "CLI compatibility",
                            subtitle: "handout \(store.cliVersion ?? "not detected") · min_cli \(AppState.defaultMinimum)"
                        ) {
                            Text("schema v1")
                                .font(t.monoFont)
                                .monospacedDigit()
                                .foregroundColor(t.secondary)
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Source & license",
                            subtitle: "Public repository: consolelabs/handout"
                        ) {
                            Button("Copy Version") { store.copyAboutVersion() }
                                .sbButton()
                                .accessibilityIdentifier("about-copy-version")
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }
}
