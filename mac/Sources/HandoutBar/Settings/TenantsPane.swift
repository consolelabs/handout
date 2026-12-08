import HandoutBarCore
import SwiftUI

/// Settings > Storage & Domain: tenant switcher with add/remove and grouped Sequoia inset cards
/// for hostname, local origin service, Cloudflare R2 storage, and capabilities.
struct TenantsPane: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        let entries = store.tenants
        Group {
            if !store.loaded {
                HStack(spacing: 8) {
                    SBSpinner(size: 12)
                    Text("Reading your tenants…")
                        .font(t.bodyFont)
                        .foregroundColor(t.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("tenants-loading")
            } else if entries.isEmpty, let failure = store.failure {
                VStack(spacing: 8) {
                    Text("Couldn't read your tenants")
                        .font(t.titleFont)
                        .foregroundColor(t.label)
                    Text(failure.sentence)
                        .font(t.bodyFont)
                        .foregroundColor(t.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try again") { Task { await store.refresh() } }
                        .sbButton()
                        .accessibilityIdentifier("tenants-retry")
                        .padding(.top, 4)
                }
                .padding(.horizontal, 40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("tenants-failure")
            } else if entries.isEmpty {
                VStack(spacing: 8) {
                    Text("No tenants yet")
                        .font(t.titleFont)
                        .foregroundColor(t.label)
                    Text("Join your team with an invite code, or set up a hostname you own.")
                        .font(t.bodyFont)
                        .foregroundColor(t.secondary)
                    Button("Add a tenant…") { store.presentAdd(.setup) }
                        .sbButton(.primary)
                        .accessibilityIdentifier("t-add")
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 20) {
                        tenantsSelectorSection(entries, t)
                        if let detail = store.selectedDetail {
                            TenantDetailView(store: store, detail: detail)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                }
            }
        }
    }

    private func tenantsSelectorSection(_ entries: [ProfileEntry], _ t: SettingsTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SettingsSectionHeader(title: "Configured Tenants")
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Button { store.presentAdd(.setup) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus").font(.system(size: 10.5, weight: .semibold))
                            Text("Add Tenant…")
                        }
                    }
                    .sbButton()
                    .accessibilityIdentifier("t-add")

                    if let detail = store.selectedDetail {
                        Button("Remove…") { store.confirmRemoval(detail) }
                            .sbButton(.destructiveText)
                            .accessibilityLabel("Remove \(detail.host)")
                            .accessibilityIdentifier("t-rm")
                    }
                }
            }

            SettingsInsetCard {
                ForEach(Array(entries.enumerated()), id: \.element.name) { index, entry in
                    if let detail = store.detail(of: entry) {
                        TenantRowItem(
                            detail: detail,
                            selected: store.selectedEntry?.name == entry.name
                        ) {
                            store.select(entry.name)
                        }
                        if index < entries.count - 1 {
                            SettingsInsetDivider()
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Tenants")
        }
    }
}

private struct TenantRowItem: View {
    let detail: TenantDetail
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        Button(action: action) {
            HStack(spacing: 10) {
                StatusMark(tone: detail.status.tone)
                VStack(alignment: .leading, spacing: 1) {
                    Text(detail.host)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundColor(t.label)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(detail.listLine)
                        .font(t.metaFont)
                        .foregroundColor(t.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if detail.needsLook {
                    SettingsStatusPill(text: "Needs a look", tone: .attention)
                }
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(t.infoInk)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(selected ? t.info.opacity(scheme == .dark ? 0.14 : 0.08) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tenant-\(detail.profile)")
        .accessibilityLabel("\(detail.host), \(detail.listLine)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct TenantDetailView: View {
    @ObservedObject var store: SettingsStore
    let detail: TenantDetail
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        VStack(alignment: .leading, spacing: 20) {
            if let banner = detail.banner { bannerView(banner, t) }
            if let callout = detail.callout { calloutView(callout, t) }

            VStack(alignment: .leading, spacing: 8) {
                SettingsSectionHeader(title: "Active Hostname & Origin")
                SettingsInsetCard {
                    SettingsInsetRow(
                        title: "Custom domain",
                        subtitle: "Role: \(detail.roleWord) · Served from \(detail.servedFrom)"
                    ) {
                        HStack(spacing: 8) {
                            Text(detail.host)
                                .font(t.monoFont)
                                .foregroundColor(t.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .accessibilityIdentifier("detail-host")
                            if detail.actions.contains(.openInBrowser) {
                                Button("Open") { store.openInBrowser(detail) }
                                    .sbButton()
                                    .accessibilityLabel("Open \(detail.host) in your browser")
                                    .accessibilityIdentifier("tb-openb")
                            }
                        }
                    }
                    SettingsInsetDivider()
                    SettingsInsetRow(
                        title: "Local origin service",
                        subtitle: "Answers machine-hosted links while this Mac is awake."
                    ) {
                        HStack(spacing: 8) {
                            HStack(spacing: 5) {
                                StatusMark(tone: detail.status.tone)
                                Text(detail.status.word)
                                    .font(t.metaFont)
                                    .foregroundColor(t.secondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("detail-status")

                            if detail.actions.contains(.start) {
                                Button(TenantAction.start.title) { store.perform(.start, on: detail) }
                                    .sbButton(.primary)
                                    .accessibilityIdentifier("tb-start")
                            } else if detail.actions.contains(.stop) {
                                Button(TenantAction.stop.title) { store.perform(.stop, on: detail) }
                                    .sbButton()
                                    .accessibilityIdentifier("tb-stop")
                            }
                        }
                    }
                    if let key = detail.key {
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Key status",
                            subtitle: key
                        ) {
                            if detail.actions.contains(.copyRequest) {
                                Button(TenantAction.copyRequest.title) { store.perform(.copyRequest, on: detail) }
                                    .sbButton()
                                    .accessibilityIdentifier("tb-copyRequest")
                            } else if detail.actions.contains(.cleanUp) {
                                Button(TenantAction.cleanUp.title) { store.perform(.cleanUp, on: detail) }
                                    .sbButton(.destructiveText)
                                    .accessibilityIdentifier("tb-cleanUp")
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                SettingsSectionHeader(title: "Cloudflare R2 & Capabilities")
                SettingsInsetCard {
                    SettingsInsetRow(
                        title: "Storage mode",
                        subtitle: detail.storage
                    ) {
                        if detail.actions.contains(.turnOnCloud) {
                            Button(TenantAction.turnOnCloud.title) { store.perform(.turnOnCloud, on: detail) }
                                .sbButton()
                                .accessibilityIdentifier("tb-turnOnCloud")
                        } else {
                            Text(ProfileName.bucket(host: detail.host))
                                .font(t.monoFont)
                                .foregroundColor(t.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    if let members = detail.members {
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Team members",
                            subtitle: members == "On" ? "Multi-member tenant active (Tier T2)." : "Single-owner tenant."
                        ) {
                            if detail.actions.contains(.turnOnMembers) {
                                Button(TenantAction.turnOnMembers.title) { store.perform(.turnOnMembers, on: detail) }
                                    .sbButton()
                                    .accessibilityIdentifier("tb-turnOnMembers")
                            } else {
                                SettingsStatusPill(text: members, tone: members == "On" ? .ok : .quiet)
                            }
                        }
                    }
                }
            }
        }
    }

    private func bannerView(_ banner: TenantBanner, _ t: SettingsTheme) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundColor(t.attentionInk)
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.text)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(t.label)
                if let text = banner.detail {
                    Text(text)
                        .font(t.metaFont)
                        .foregroundColor(t.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(t.attention.opacity(scheme == .dark ? 0.14 : 0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(t.attention, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("detail-banner")
    }

    private func calloutView(_ callout: TenantCallout, _ t: SettingsTheme) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(t.attentionInk)
            VStack(alignment: .leading, spacing: 4) {
                Text(callout.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(t.label)
                Text(callout.detail)
                    .font(t.metaFont)
                    .foregroundColor(t.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Spacer()
                    if callout.canRollBack {
                        Button("Roll back") { store.perform(.rollBack, on: detail) }
                            .sbButton()
                            .accessibilityIdentifier("tb-rollback")
                    }
                    if callout.canResume {
                        Button("Resume") { store.perform(.resume, on: detail) }
                            .sbButton(.primary)
                            .accessibilityIdentifier("tb-resume")
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(t.attention.opacity(scheme == .dark ? 0.14 : 0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(t.attention, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("detail-callout")
    }
}

/// Settings > Defaults & Expiry: CLI-backed defaults (`handout config ttl`, `storage_default`)
/// and invite code expiry defaults in grouped Sequoia inset cards.
struct DefaultsExpiryPane: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = SettingsTheme(scheme)
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Link Lifetimes")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "Default expiry (ttl=)",
                            subtitle: "Saved in handout config so the CLI and Handout Bar share the same default."
                        ) {
                            SBSegmented(
                                options: ExpiryChoice.allCases.map { ($0, $0 == .never ? "Never" : $0.rawValue) },
                                selection: Binding(get: { store.ttl ?? .sevenDays }, set: store.setExpiry),
                                small: true,
                                idPrefix: "g-exp"
                            )
                        }
                        if store.offersStorage {
                            SettingsInsetDivider()
                            SettingsInsetRow(
                                title: "Default upload target",
                                subtitle: "Cloud links answer while this Mac sleeps. Only on tenants with cloud storage."
                            ) {
                                SBSegmented(
                                    options: StorageChoice.allCases.map { ($0, $0.label) },
                                    selection: Binding(get: { store.storage }, set: store.setStorage),
                                    small: true,
                                    idPrefix: "g-st"
                                )
                            }
                        }
                        SettingsInsetDivider()
                        SettingsInsetRow(
                            title: "Undo window on delete",
                            subtitle: "Holds handout rm briefly so you can undo an accidental removal."
                        ) {
                            Text("6 seconds")
                                .font(t.bodyFont)
                                .monospacedDigit()
                                .foregroundColor(t.secondary)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionHeader(title: "Invite Defaults")
                    SettingsInsetCard {
                        SettingsInsetRow(
                            title: "Sealed invite code expiry",
                            subtitle: "Default --invite-ttl window for new member invitations."
                        ) {
                            SBSegmented(
                                options: InviteForm.ttlChoices.map { ($0, $0 == 1 ? "1 day" : "\($0) days") },
                                selection: Binding(
                                    get: { store.inviteForm.ttlDays },
                                    set: { store.inviteForm.ttlDays = $0 }
                                ),
                                small: true,
                                idPrefix: "def-invite-ttl"
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }
}
