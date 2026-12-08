import HandoutBarCore
import SwiftUI

/// Settings > Members (G9 Reflex Cards + Kiri Grouped Table): search-first Cmd+K bar,
/// lightweight status pills (`All`, `Active`, `Attention`), `Cards | Table` toggle,
/// primary `+ Invite Member` button, dashed amber outline strictly on attention members,
/// and hover quick-actions strictly bound to `can[]` from `handout member ls --json`.
struct MembersPane: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var members: MembersStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searchFocused: Bool
    @State private var moreFrames: [String: CGRect] = [:]
    @State private var menuActive: String?

    init(store: SettingsStore) {
        self.store = store
        members = store.members
    }

    private var profile: ProfileEntry? { store.membersProfile }

    var body: some View {
        let t = SettingsTheme(scheme)
        let model = members.model(shares: profile?.state?.shares ?? [])
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 12) {
                topBar(model, t)
                contentBody(model, t)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if let id = members.menuMember, let record = members.record(id) {
                menu(for: record, t)
            }
        }
        .coordinateSpace(name: "members")
        .background(
            Button("") { searchFocused = true }
                .keyboardShortcut("k", modifiers: .command)
                .labelsHidden()
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        )
        .onPreferenceChange(MoreFramesKey.self) { moreFrames = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Members")
        .accessibilityIdentifier("members-pane")
    }

    // MARK: - Top Bar (Cmd+K search-first, status pills, Cards | Table toggle, + Invite Member)

    private func topBar(_ model: MembersModel, _ t: SettingsTheme) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                searchField(t)
                Spacer(minLength: 6)
                displayModeControl(model, t)
                Button {
                    if let name = profile?.name { store.presentInvite(profile: name) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Invite Member")
                    }
                }
                .sbButton(.primary)
                .disabled(profile == nil)
                .accessibilityIdentifier("m-new")
            }

            HStack(spacing: 8) {
                statusPills(model, t)
                Spacer(minLength: 6)
                Text("Dashed amber = needs attention")
                    .font(t.metaFont)
                    .foregroundColor(t.tertiary)
            }
        }
    }

    private func searchField(_ t: SettingsTheme) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundColor(t.tertiary)
                .accessibilityHidden(true)
            ZStack(alignment: .leading) {
                if members.query.isEmpty {
                    Text("Search members...")
                        .font(t.bodyFont)
                        .foregroundColor(t.tertiary)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextField("", text: Binding(get: { members.query }, set: { members.query = $0 }))
                    .textFieldStyle(.plain)
                    .font(t.bodyFont)
                    .foregroundColor(t.label)
                    .focused($searchFocused)
                    .accessibilityLabel("Search members")
                    .accessibilityIdentifier("mf")
            }
            if !members.query.isEmpty {
                Button { members.query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(t.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            } else {
                Text("⌘K")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(t.tertiary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(RoundedRectangle(cornerRadius: 4).fill(t.hover))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .frame(minWidth: 180, maxWidth: 250)
        .background(RoundedRectangle(cornerRadius: 7).fill(t.field))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(searchFocused ? t.focus : t.separator, lineWidth: searchFocused ? 1.5 : 0.5)
        )
    }

    private func statusPills(_ model: MembersModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 3) {
            ForEach(MemberStatusFilter.allCases, id: \.self) { filter in
                let on = members.filter != .removed && members.statusFilter == filter
                let count = model.statusFilterCounts[filter] ?? 0
                let isAttentionPill = filter == .attention && count > 0
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        members.setStatusFilter(filter)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(filter.title)
                        Text("\(count)")
                            .monospacedDigit()
                            .opacity(on ? 0.9 : 0.72)
                    }
                    .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                    .foregroundColor(
                        on
                            ? (isAttentionPill ? t.attentionInk : t.infoInk)
                            : (isAttentionPill ? t.attentionInk.opacity(0.85) : t.secondary)
                    )
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(
                        Capsule().fill(
                            on
                                ? (isAttentionPill ? t.attention.opacity(0.16) : t.info.opacity(0.14))
                                : Color.clear
                        )
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mv-\(filter.rawValue)")
                .accessibilityLabel("\(filter.title), \(count)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter members by status")
    }

    private func displayModeControl(_ model: MembersModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 2) {
            ForEach(MemberDisplayMode.allCases, id: \.self) { mode in
                let on = members.displayMode == mode
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        members.displayMode = mode
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: mode == .cards ? "square.grid.2x2" : "list.bullet")
                            .font(.system(size: 10.5))
                        Text(mode.title)
                    }
                    .font(.system(size: 11, weight: on ? .semibold : .medium))
                    .foregroundColor(on ? t.label : t.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(on ? t.field : Color.clear)
                            .shadow(color: .black.opacity(on ? 0.10 : 0), radius: 1, y: 1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(on ? t.separator : Color.clear, lineWidth: 0.5)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("members-view-\(mode.rawValue)")
                .accessibilityLabel("\(mode.title) view")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7).fill(t.hover))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Display mode")
    }

    // MARK: - Body

    @ViewBuilder
    private func contentBody(_ model: MembersModel, _ t: SettingsTheme) -> some View {
        if let failure = members.failure, members.list == nil {
            VStack(spacing: 8) {
                notice(failure, symbol: "exclamationmark.triangle", ink: t.errorInk, t, id: "members-failure")
                Button("Try again") { store.requestMembers() }
                    .sbButton()
                    .accessibilityIdentifier("members-retry")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if members.list == nil {
            notice("Reading the members…", symbol: "ellipsis.circle", ink: t.secondary, t, id: "members-loading")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let empty = model.emptyText {
            notice(empty, symbol: nil, ink: t.secondary, t, id: "members-empty")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            switch members.displayMode {
            case .cards:
                reflexCardsView(model, t)
            case .table:
                kiriTableView(model, t)
            }
        }
    }

    // MARK: - Reflex 2-Column Airy Cards

    private func reflexCardsView(_ model: MembersModel, _ t: SettingsTheme) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 14, alignment: .top),
            GridItem(.flexible(), spacing: 14, alignment: .top),
        ]
        return ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(model.sections) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            if section.isAttention {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(t.attention)
                                    .accessibilityHidden(true)
                            }
                            Text(section.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(section.isAttention ? t.attentionInk : t.secondary)
                            Text("(\(section.count))")
                                .font(.system(size: 11, weight: .medium))
                                .monospacedDigit()
                                .foregroundColor(section.isAttention ? t.attentionInk.opacity(0.8) : t.tertiary)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 2)
                        .accessibilityIdentifier("members-section-\(section.id)")

                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(section.rows) { row in
                                ReflexMemberCard(
                                    row: row,
                                    highlighted: members.highlighted == row.id,
                                    menuOpen: members.menuMember == row.id,
                                    onVerb: { verb in
                                        if let record = members.record(row.id) {
                                            store.memberVerb(verb, member: record)
                                        }
                                    },
                                    onMore: { members.toggleMenu(row.id) }
                                )
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 6)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Members cards")
    }

    // MARK: - Kiri Compact Grouped Table

    private func kiriTableView(_ model: MembersModel, _ t: SettingsTheme) -> some View {
        VStack(spacing: 0) {
            kiriTableHeader(t)
            Rectangle().fill(t.separator).frame(height: 0.5)
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(model.sections) { section in
                        kiriSectionHeader(section, t)
                        Rectangle().fill(t.separator).frame(height: 0.5)
                        ForEach(Array(section.rows.enumerated()), id: \.element.id) { index, row in
                            KiriMemberTableRow(
                                row: row,
                                highlighted: members.highlighted == row.id,
                                menuOpen: members.menuMember == row.id,
                                onVerb: { verb in
                                    if let record = members.record(row.id) {
                                        store.memberVerb(verb, member: record)
                                    }
                                },
                                onMore: { members.toggleMenu(row.id) }
                            )
                            if index < section.rows.count - 1 {
                                Rectangle().fill(t.separator).frame(height: 0.5)
                            }
                        }
                        Rectangle().fill(t.separator).frame(height: 0.5)
                    }
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(t.field))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(t.separator, lineWidth: 0.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Members table")
    }

    private func kiriTableHeader(_ t: SettingsTheme) -> some View {
        HStack(spacing: 10) {
            Text("Member").frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)
            Text("Storage").frame(width: 72, alignment: .leading)
            Text("Status").frame(width: 92, alignment: .leading)
            Text("Links").frame(width: 44, alignment: .trailing)
            Text("Quick Actions").frame(width: 170, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(t.tertiary)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(t.surface.opacity(0.6))
    }

    private func kiriSectionHeader(_ section: MemberSection, _ t: SettingsTheme) -> some View {
        HStack(spacing: 6) {
            if section.isAttention {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10))
                    .foregroundColor(t.attention)
                    .accessibilityHidden(true)
            }
            Text("\(section.title) (\(section.count))")
                .font(.system(size: 11.5, weight: .semibold))
                .monospacedDigit()
                .foregroundColor(section.isAttention ? t.attentionInk : t.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            section.isAttention
                ? t.attention.opacity(scheme == .dark ? 0.14 : 0.09)
                : t.hover.opacity(0.55)
        )
        .accessibilityIdentifier("kiri-members-\(section.id)")
    }

    private func notice(_ text: String, symbol: String?, ink: Color, _ t: SettingsTheme, id: String) -> some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).foregroundColor(ink).accessibilityHidden(true) }
            Text(text).font(t.bodyFont).foregroundColor(symbol == nil ? t.secondary : t.label).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: - Overflow Row Menu

    private func menu(for record: MemberRecord, _ t: SettingsTheme) -> some View {
        let theme = Theme(scheme)
        let verbs = MembersModel.menu(for: record)
        let safe = verbs.filter { !$0.isDestructive }
        let danger = verbs.filter(\.isDestructive)
        let width: CGFloat = 200
        let paneWidth = SettingsRootView.width - SettingsRootView.sidebarWidth
        let anchor = moreFrames[record.memberID] ?? CGRect(x: paneWidth - 60, y: 120, width: 26, height: 26)
        let x = max(8, min(anchor.maxX - width, paneWidth - width - 12))
        let y = anchor.maxY + 4
        let name = MembersModel.display(record.name)
        return ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle()).onTapGesture { members.closeMenu() }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(safe, id: \.self) { verb in
                    MenuRow(theme: theme, id: "mm-\(verb.rawValue)", title: verb.title(status: record.status), trailing: nil, checked: false, indent: false, active: $menuActive) {
                        store.memberVerb(verb, member: record)
                    }
                }
                if !safe.isEmpty, !danger.isEmpty { Divider().padding(.vertical, 4) }
                ForEach(danger, id: \.self) { verb in
                    MenuRow(theme: theme, id: "mm-\(verb.rawValue)", title: verb == .rm ? "Remove \(name)…" : verb.title(status: record.status),
                            trailing: nil, checked: false, indent: false, destructive: true, active: $menuActive) {
                        store.memberVerb(verb, member: record)
                    }
                }
                if verbs.isEmpty {
                    Text("Nothing to do for \(name) right now.").font(t.metaFont).foregroundColor(t.secondary).padding(8)
                }
            }
            .padding(4)
            .frame(width: width)
            .menuSurface(theme)
            .offset(x: x, y: y)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Actions for \(name)")
        }
        .onAppear { menuActive = (safe.first ?? danger.first).map { "mm-\($0.rawValue)" } }
    }
}

// MARK: - Reflex Member Card

private struct ReflexMemberCard: View {
    let row: MemberRowModel
    let highlighted: Bool
    let menuOpen: Bool
    let onVerb: (MemberVerb) -> Void
    let onMore: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let t = SettingsTheme(scheme)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Text(row.initials)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(row.needsAttention ? t.attentionInk : t.secondary)
                    .frame(width: 30, height: 30)
                    .background(
                        Circle().fill(
                            row.needsAttention
                                ? t.attention.opacity(scheme == .dark ? 0.22 : 0.14)
                                : t.label.opacity(0.08)
                        )
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(t.label)
                        .lineLimit(1)
                    Text("\(row.modeLabel) · \(row.subLine)")
                        .font(.system(size: 11.5))
                        .foregroundColor(t.tertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                statusPill(t)
            }

            if row.needsAttention, let reason = row.attentionReason {
                Text(reason)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(t.attentionInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(t.attention.opacity(scheme == .dark ? 0.16 : 0.11))
                    )
            }

            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    Text("Links")
                        .font(.system(size: 11.5))
                        .foregroundColor(t.tertiary)
                    Text(row.linkCountDisplay)
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(t.label)
                }
                HStack(spacing: 4) {
                    Text("Storage")
                        .font(.system(size: 11.5))
                        .foregroundColor(t.tertiary)
                    Text(row.modeLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(t.secondary)
                }
                Spacer(minLength: 0)
            }

            Rectangle().fill(t.separator).frame(height: 0.5)

            HStack(spacing: 4) {
                ForEach(Array(row.quickVerbs.prefix(3)), id: \.self) { verb in
                    Button { onVerb(verb) } label: {
                        Text(verb.quickTitle(status: row.status))
                            .font(.system(size: 11, weight: verb == .resume || verb == .finish ? .semibold : .medium))
                            .foregroundColor(verb.isDestructive ? t.errorInk : (verb == .resume || verb == .finish ? t.label : t.secondary))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(verb == .resume || verb == .finish ? t.hover : Color.clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .stroke(verb == .resume || verb == .finish ? t.separator : Color.clear, lineWidth: 0.5)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("mc-\(row.name.lowercased())-\(verb.rawValue)")
                }
                Spacer(minLength: 0)
                Button(action: onMore) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12))
                        .foregroundColor(isHovered || menuOpen ? t.secondary : t.tertiary)
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mk-\(row.name.lowercased())")
                .accessibilityLabel("Actions for \(row.name)")
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: MoreFramesKey.self, value: [row.id: proxy.frame(in: .named("members"))])
                })
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(cardBackground(t))
        .overlay(cardBorder(t))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("mr-\(row.name.lowercased())")
        .accessibilityAction(named: "Actions") { onMore() }
    }

    private func statusPill(_ t: SettingsTheme) -> some View {
        let fg: Color
        let bg: Color
        if row.needsAttention {
            fg = t.attentionInk
            bg = t.attention.opacity(scheme == .dark ? 0.20 : 0.14)
        } else if row.chip?.tone == .info {
            fg = t.infoInk
            bg = t.info.opacity(scheme == .dark ? 0.20 : 0.14)
        } else if row.status == "removed" {
            fg = t.tertiary
            bg = t.hover
        } else {
            fg = t.ok
            bg = t.ok.opacity(scheme == .dark ? 0.18 : 0.12)
        }
        return Text(row.statusPillLabel)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(bg))
            .lineLimit(1)
            .fixedSize()
    }

    private func cardBackground(_ t: SettingsTheme) -> some View {
        let fill: Color
        if row.needsAttention {
            fill = t.attention.opacity(scheme == .dark ? 0.08 : 0.045)
        } else if highlighted {
            fill = t.info.opacity(0.08)
        } else {
            fill = t.field
        }
        return RoundedRectangle(cornerRadius: 12).fill(fill)
            .background(RoundedRectangle(cornerRadius: 12).fill(t.field))
    }

    @ViewBuilder
    private func cardBorder(_ t: SettingsTheme) -> some View {
        if row.needsAttention {
            // Strict G9 dashed amber outline reserved ONLY for attention members
            RoundedRectangle(cornerRadius: 12)
                .stroke(t.attention, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        } else if highlighted {
            RoundedRectangle(cornerRadius: 12)
                .stroke(t.info.opacity(0.6), lineWidth: 1)
        } else {
            RoundedRectangle(cornerRadius: 12)
                .stroke(isHovered ? t.softBorder : t.separator, lineWidth: isHovered ? 1 : 0.5)
        }
    }
}

// MARK: - Kiri Member Table Row

private struct KiriMemberTableRow: View {
    let row: MemberRowModel
    let highlighted: Bool
    let menuOpen: Bool
    let onVerb: (MemberVerb) -> Void
    let onMore: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let t = SettingsTheme(scheme)
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Text(row.initials)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(row.needsAttention ? t.attentionInk : t.secondary)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(row.needsAttention ? t.attention.opacity(0.16) : t.label.opacity(0.08)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.name)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(t.label)
                        .lineLimit(1)
                    Text(row.subLine)
                        .font(.system(size: 11))
                        .foregroundColor(row.needsAttention ? t.attentionInk : t.tertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)

            Text(row.modeLabel)
                .font(.system(size: 12))
                .foregroundColor(t.secondary)
                .frame(width: 72, alignment: .leading)

            statusCell(t)
                .frame(width: 92, alignment: .leading)

            Text(row.linkCountDisplay)
                .font(.system(size: 12))
                .monospacedDigit()
                .foregroundColor(t.secondary)
                .frame(width: 44, alignment: .trailing)

            HStack(spacing: 4) {
                ForEach(Array(row.quickVerbs.prefix(2)), id: \.self) { verb in
                    Button { onVerb(verb) } label: {
                        Text(verb.quickTitle(status: row.status))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(verb.isDestructive ? t.errorInk : t.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 4).fill(t.hover))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .opacity(isHovered || menuOpen || row.needsAttention ? 1 : 0.72)
                    .accessibilityIdentifier("mt-\(row.name.lowercased())-\(verb.rawValue)")
                }
                Button(action: onMore) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12))
                        .foregroundColor(isHovered || menuOpen ? t.secondary : t.tertiary)
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mk-\(row.name.lowercased())")
                .accessibilityLabel("Actions for \(row.name)")
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: MoreFramesKey.self, value: [row.id: proxy.frame(in: .named("members"))])
                })
            }
            .frame(width: 170, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(isHovered || menuOpen ? t.hover : (highlighted ? t.selection : Color.clear))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("mr-\(row.name.lowercased())")
        .accessibilityAction(named: "Actions") { onMore() }
    }

    private func statusCell(_ t: SettingsTheme) -> some View {
        let fg: Color = row.needsAttention ? t.attentionInk : (row.chip?.tone == .info ? t.infoInk : t.ok)
        let dot: Color = row.needsAttention ? t.attention : (row.chip?.tone == .info ? t.info : t.ok)
        return HStack(spacing: 5) {
            Circle().fill(dot).frame(width: 6, height: 6)
            Text(row.statusPillLabel)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(fg)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}
