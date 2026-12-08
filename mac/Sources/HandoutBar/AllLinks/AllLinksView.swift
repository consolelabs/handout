import HandoutBarCore
import SwiftUI

/// The All links window: search-first Cmd+K bar, lightweight status filter pills, Group by
/// (Status | Owner), Cards | Table toggle, Reflex airy 2-column cards with dashed amber
/// attention outlines, and Kiri compact grouped table with hover quick-actions.
struct AllLinksView: View {
    @ObservedObject var store: AllLinksStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searchFocused: Bool

    static let minWidth: CGFloat = AllLinksLayout.minWindowWidth

    var body: some View {
        let t = SettingsTheme(scheme)
        let model = store.model
        VStack(spacing: 0) {
            titleBar(model, t)
            Rectangle().fill(t.separator).frame(height: 1)
            topBar(model, t)
            Rectangle().fill(t.separator).frame(height: 0.5)
            VStack(alignment: .leading, spacing: 12) {
                if !model.selectedRows.isEmpty { bulkBar(model, t) }
                contentBody(model, t)
            }
            .padding(.horizontal, AllLinksLayout.contentPadding)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            footer(model, t)
        }
        .frame(minWidth: Self.minWidth, minHeight: AllLinksLayout.minWindowHeight)
        .ignoresSafeArea(.container, edges: .top)
        .windowSurface()
        .background(
            Button("") { searchFocused = true }
                .keyboardShortcut("k", modifiers: .command)
                .labelsHidden()
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        )
        .onAppear { DispatchQueue.main.async { searchFocused = true } }
        .onChange(of: store.focusSearchToken) { _ in
            DispatchQueue.main.async { searchFocused = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("All links")
    }

    // MARK: title bar

    private func titleBar(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        Text("All links on \(model.host)")
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(t.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
            .padding(.bottom, 10)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("all-links-title")
    }

    // MARK: top bar (search-first Cmd+K, status pills, group-by, display mode)

    private func topBar(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 10) {
            searchField(model, t)
            statusPills(model, t)
            Spacer(minLength: 6)
            groupByControl(model, t)
            displayModeControl(model, t)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private func searchField(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundColor(t.tertiary)
                .accessibilityHidden(true)
            ZStack(alignment: .leading) {
                if model.state.query.isEmpty {
                    Text("Search links or owners...")
                        .font(t.bodyFont)
                        .foregroundColor(t.tertiary)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextField("", text: Binding(get: { store.state.query }, set: { store.setQuery($0) }))
                    .textFieldStyle(.plain)
                    .font(t.bodyFont)
                    .foregroundColor(t.label)
                    .focused($searchFocused)
                    .accessibilityLabel("Search links")
                    .accessibilityIdentifier("lq")
            }
            if !model.state.query.isEmpty {
                Button { store.setQuery("") } label: {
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
        .frame(minWidth: 190, maxWidth: 260)
        .background(RoundedRectangle(cornerRadius: 7).fill(t.field))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(searchFocused ? t.focus : t.separator, lineWidth: searchFocused ? 1.5 : 0.5)
        )
    }

    private func statusPills(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 3) {
            ForEach(AllLinksStatusFilter.allCases, id: \.self) { filter in
                let on = model.state.statusFilter == filter
                let count = model.filterCounts[filter] ?? 0
                let isAttentionPill = filter == .attention && count > 0
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        store.setFilter(filter)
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
                .accessibilityIdentifier("lf-\(filter.tab.rawValue)")
                .accessibilityLabel("\(filter.title), \(count)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter by status")
    }

    private func groupByControl(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 2) {
            ForEach(AllLinksGroupBy.allCases, id: \.self) { axis in
                let on = model.state.groupBy == axis
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        store.setGroupBy(axis)
                    }
                } label: {
                    Text(axis.title)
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
                .accessibilityIdentifier("links-group-\(axis.rawValue)")
                .accessibilityLabel("Group by \(axis.title)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7).fill(t.hover))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Group by")
    }

    private func displayModeControl(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 2) {
            ForEach(AllLinksDisplayMode.allCases, id: \.self) { mode in
                let on = model.state.displayMode == mode
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        store.setDisplayMode(mode)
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
                .accessibilityIdentifier("links-view-\(mode.rawValue)")
                .accessibilityLabel("\(mode.title) view")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7).fill(t.hover))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Display mode")
    }

    // MARK: bulk bar

    private func bulkBar(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        HStack(spacing: 8) {
            Text(model.selectedText)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(t.label)
                .monospacedDigit()
                .accessibilityIdentifier("bulk-count")
            Spacer(minLength: 0)
            Button("Copy links") { store.bulkCopy() }
                .sbButton()
                .disabled(model.bulkCopyCount == 0)
                .accessibilityIdentifier("lb-copy")
            Button("Remove…") { store.bulkRemove() }
                .sbButton(.destructiveText)
                .disabled(model.bulkRemoveArgv == nil)
                .accessibilityIdentifier("lb-rm")
            Button { store.state.clear() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(t.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear selection")
            .accessibilityIdentifier("lb-x")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(t.info.opacity(0.10)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Selection")
    }

    // MARK: content body (Reflex Cards vs Kiri Grouped Table)

    @ViewBuilder
    private func contentBody(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        if let empty = model.emptyText {
            VStack(spacing: 6) {
                Text(empty)
                    .font(t.bodyFont)
                    .foregroundColor(t.secondary)
                    .accessibilityIdentifier("links-empty")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 48)
        } else {
            switch model.state.displayMode {
            case .cards:
                cardsView(model, t)
            case .table:
                kiriTableView(model, t)
            }
        }
    }

    // MARK: Reflex Airy 2-Column Cards

    private func cardsView(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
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
                        .accessibilityIdentifier("section-\(section.id)")

                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(section.rows) { row in
                                ReflexLinkCard(
                                    store: store,
                                    row: row,
                                    selected: model.state.selection.contains(row.id),
                                    isCopied: store.copiedRowID == row.id
                                )
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 6)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Links cards")
    }

    // MARK: Kiri Compact Grouped Table

    private func kiriTableView(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        VStack(spacing: 0) {
            tableHeader(model, t)
            Rectangle().fill(t.separator).frame(height: 0.5)
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(model.sections) { section in
                        kiriSectionHeader(section, t)
                        Rectangle().fill(t.separator).frame(height: 0.5)
                        ForEach(Array(section.rows.enumerated()), id: \.element.id) { index, row in
                            KiriLinkTableRow(
                                store: store,
                                row: row,
                                selected: model.state.selection.contains(row.id),
                                isCopied: store.copiedRowID == row.id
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
        .accessibilityLabel("Links table")
    }

    private func tableHeader(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        let allSelected = !model.rows.isEmpty && model.rows.allSatisfy { model.state.selection.contains($0.id) }
        return HStack(spacing: AllLinksLayout.columnSpacing) {
            Toggle("", isOn: Binding(get: { allSelected }, set: { _ in store.state.selectAll(model.rows) }))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .frame(width: AllLinksLayout.checkboxWidth)
                .accessibilityLabel("Select all")
                .accessibilityIdentifier("l-all")
            Text("Link").frame(minWidth: AllLinksLayout.linkMinWidth, maxWidth: .infinity, alignment: .leading)
            Text("Owner").frame(width: AllLinksLayout.ownerWidth, alignment: .leading)
            Text("Storage").frame(width: AllLinksLayout.storageWidth, alignment: .leading)
            Text("Size").frame(width: AllLinksLayout.sizeWidth, alignment: .trailing)
            Text("Hits").frame(width: AllLinksLayout.hitsWidth, alignment: .trailing)
            Text("Expires").frame(width: AllLinksLayout.expiresWidth, alignment: .trailing)
            Text("Quick Actions").frame(width: AllLinksLayout.actionsWidth, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(t.tertiary)
        .padding(.horizontal, AllLinksLayout.rowPadding)
        .frame(height: 30)
        .background(t.surface.opacity(0.6))
    }

    private func kiriSectionHeader(_ section: AllLinksSection, _ t: SettingsTheme) -> some View {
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
        .accessibilityIdentifier("kiri-section-\(section.id)")
    }

    // MARK: footer

    private func footer(_ model: AllLinksModel, _ t: SettingsTheme) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(t.separator).frame(height: 0.5)
            HStack(spacing: 8) {
                if let pending = store.pendingToast {
                    Image(systemName: "checkmark.circle")
                        .foregroundColor(t.secondary)
                        .accessibilityHidden(true)
                    Text(pending)
                        .font(t.metaFont)
                        .foregroundColor(t.label)
                        .lineLimit(2)
                        .accessibilityIdentifier("links-toast")
                        .accessibilityAddTraits(.updatesFrequently)
                    Spacer(minLength: 8)
                    Button("Undo") { store.undo() }
                        .sbButton()
                        .accessibilityIdentifier("undo-button")
                } else if let toast = store.toast {
                    Image(systemName: "checkmark.circle")
                        .foregroundColor(t.ok)
                        .accessibilityHidden(true)
                    Text(toast)
                        .font(t.metaFont)
                        .foregroundColor(t.label)
                        .lineLimit(2)
                        .accessibilityIdentifier("links-toast")
                        .accessibilityAddTraits(.updatesFrequently)
                    Spacer()
                } else {
                    Text(model.footer)
                        .font(t.metaFont)
                        .monospacedDigit()
                        .foregroundColor(t.secondary)
                        .accessibilityIdentifier("links-footer")
                    Spacer(minLength: 8)
                    Text("Dashed amber = needs attention")
                        .font(t.metaFont)
                        .foregroundColor(t.tertiary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(minHeight: 36)
        }
    }
}

// MARK: - Reflex Airy Card

private struct ReflexLinkCard: View {
    @ObservedObject var store: AllLinksStore
    let row: AllLinksRow
    let selected: Bool
    let isCopied: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let t = SettingsTheme(scheme)
        VStack(alignment: .leading, spacing: 10) {
            // Top identity + single semantic status pill
            HStack(alignment: .top, spacing: 10) {
                Toggle("", isOn: Binding(get: { selected }, set: { _ in store.state.toggle(row.id) }))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .padding(.top, 2)
                    .accessibilityLabel("Select \(row.row.title)")
                    .accessibilityIdentifier("lc-\(row.id)")

                RoundedRectangle(cornerRadius: 8)
                    .fill(t.hover)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: row.row.glyph)
                            .font(.system(size: 13))
                            .foregroundColor(row.dimmed ? t.tertiary : t.secondary)
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(row.row.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(row.dimmed ? t.secondary : t.label)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(metadataLine)
                        .font(.system(size: 11.5))
                        .foregroundColor(t.tertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                statusPill(t)
            }

            // Attention callout strictly for attention items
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

            // Tabular stats line
            HStack(spacing: 14) {
                statItem(label: "Hits", value: row.views.map(String.init) ?? "-", t: t)
                statItem(label: "Size", value: row.sizeText ?? "-", t: t)
                statItem(label: "Expires", value: row.expires, t: t)
                Spacer(minLength: 0)
            }
            .monospacedDigit()

            Rectangle().fill(t.separator).frame(height: 0.5)

            // Footer: URL + inline quick-actions
            HStack(spacing: 8) {
                Text(row.row.url)
                    .font(t.monoFont)
                    .foregroundColor(t.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 4) {
                    cardActionButton(
                        title: isCopied ? "Copied" : "Copy URL",
                        prominent: true,
                        destructive: false,
                        enabled: row.canCopy,
                        id: "lcopy-\(row.id)",
                        t: t
                    ) { store.copy(row) }

                    cardActionButton(
                        title: "Open",
                        prominent: false,
                        destructive: false,
                        enabled: row.canOpen,
                        id: "lopen-\(row.id)",
                        t: t
                    ) { store.open(row) }

                    if row.canRefresh {
                        cardActionButton(
                            title: "Refresh",
                            prominent: false,
                            destructive: false,
                            enabled: true,
                            id: "lrefresh-\(row.id)",
                            t: t
                        ) { store.refresh(row) }
                    }

                    if row.removable {
                        cardActionButton(
                            title: "Remove",
                            prominent: false,
                            destructive: true,
                            enabled: true,
                            id: "lrm-\(row.id)",
                            t: t
                        ) { store.remove(row) }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(cardBackground(t))
        .overlay(cardBorder(t))
        .opacity(row.dimmed ? 0.68 : 1.0)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("lr-\(row.id)")
    }

    private var metadataLine: String {
        var parts: [String] = []
        if !row.owner.isEmpty { parts.append(row.owner) }
        if !row.livesOn.isEmpty { parts.append(row.livesOn) }
        if let created = row.created { parts.append(created) }
        return parts.joined(separator: " · ")
    }

    private func statItem(label: String, value: String, t: SettingsTheme) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundColor(t.tertiary)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(t.label)
        }
    }

    private func statusPill(_ t: SettingsTheme) -> some View {
        let fg: Color
        let bg: Color
        if row.needsAttention {
            fg = t.attentionInk
            bg = t.attention.opacity(scheme == .dark ? 0.20 : 0.14)
        } else if row.dimmed {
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
        } else if selected {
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
            // Dashed amber outline reserved ONLY for attention items
            RoundedRectangle(cornerRadius: 12)
                .stroke(t.attention, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        } else if selected {
            RoundedRectangle(cornerRadius: 12)
                .stroke(t.info.opacity(0.6), lineWidth: 1)
        } else {
            RoundedRectangle(cornerRadius: 12)
                .stroke(isHovered ? t.softBorder : t.separator, lineWidth: isHovered ? 1 : 0.5)
        }
    }

    private func cardActionButton(
        title: String,
        prominent: Bool,
        destructive: Bool,
        enabled: Bool,
        id: String,
        t: SettingsTheme,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: prominent ? .semibold : .medium))
                .foregroundColor(
                    destructive
                        ? t.errorInk
                        : (prominent ? t.label : t.secondary)
                )
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(prominent ? t.hover : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(prominent ? t.separator : Color.clear, lineWidth: 0.5)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityIdentifier(id)
    }
}

// MARK: - Kiri Compact Grouped Table Row

private struct KiriLinkTableRow: View {
    @ObservedObject var store: AllLinksStore
    let row: AllLinksRow
    let selected: Bool
    let isCopied: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let t = SettingsTheme(scheme)
        HStack(spacing: AllLinksLayout.columnSpacing) {
            Toggle("", isOn: Binding(get: { selected }, set: { _ in store.state.toggle(row.id) }))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .frame(width: AllLinksLayout.checkboxWidth)
                .accessibilityLabel("Select \(row.row.title)")
                .accessibilityIdentifier("lc-\(row.id)")

            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(t.hover)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Image(systemName: row.row.glyph)
                            .font(.system(size: 11))
                            .foregroundColor(row.dimmed ? t.tertiary : t.secondary)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.row.title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(row.dimmed ? t.secondary : t.label)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    subtitleLine(t)
                }
            }
            .frame(minWidth: AllLinksLayout.linkMinWidth, maxWidth: .infinity, alignment: .leading)

            Text(row.owner)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: AllLinksLayout.ownerWidth, alignment: .leading)

            Text(row.livesOn)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: AllLinksLayout.storageWidth, alignment: .leading)

            Text(row.sizeText ?? "-")
                .monospacedDigit()
                .frame(width: AllLinksLayout.sizeWidth, alignment: .trailing)

            Text(row.views.map(String.init) ?? "-")
                .monospacedDigit()
                .frame(width: AllLinksLayout.hitsWidth, alignment: .trailing)

            Text(row.expires)
                .monospacedDigit()
                .foregroundColor(row.needsAttention ? t.attentionInk : (row.dimmed ? t.tertiary : t.secondary))
                .frame(width: AllLinksLayout.expiresWidth, alignment: .trailing)

            HStack(spacing: 3) {
                kiriAction(
                    label: isCopied ? "Copied" : "Copy",
                    systemImage: nil,
                    destructive: false,
                    enabled: row.canCopy,
                    a11yLabel: "Copy link to \(row.row.title)",
                    id: "lcopy-\(row.id)",
                    t: t
                ) { store.copy(row) }

                kiriAction(
                    label: "Open",
                    systemImage: nil,
                    destructive: false,
                    enabled: row.canOpen,
                    a11yLabel: "Open \(row.row.title)",
                    id: "lopen-\(row.id)",
                    t: t
                ) { store.open(row) }

                if row.canRefresh {
                    kiriAction(
                        label: nil,
                        systemImage: "arrow.clockwise",
                        destructive: false,
                        enabled: true,
                        a11yLabel: "Refresh \(row.row.title)",
                        id: "lrefresh-\(row.id)",
                        t: t
                    ) { store.refresh(row) }
                }

                if row.removable {
                    kiriAction(
                        label: nil,
                        systemImage: "trash",
                        destructive: true,
                        enabled: true,
                        a11yLabel: "Remove \(row.row.title)",
                        id: "lrm-\(row.id)",
                        t: t
                    ) { store.remove(row) }
                }
            }
            .frame(width: AllLinksLayout.actionsWidth, alignment: .trailing)
            .opacity(isHovered || selected || isCopied ? 1.0 : 0.42)
        }
        .font(t.metaFont)
        .foregroundColor(row.dimmed ? t.tertiary : t.secondary)
        .padding(.horizontal, AllLinksLayout.rowPadding)
        .padding(.vertical, 7)
        .background(selected ? t.info.opacity(0.10) : (isHovered ? t.hover.opacity(0.55) : Color.clear))
        .opacity(row.dimmed ? 0.65 : 1.0)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("lr-\(row.id)")
    }

    @ViewBuilder
    private func subtitleLine(_ t: SettingsTheme) -> some View {
        if let reason = row.attentionReason {
            Text(reason)
                .font(.system(size: 11))
                .foregroundColor(t.attentionInk)
                .lineLimit(1)
                .truncationMode(.tail)
        } else {
            Text(row.row.url)
                .font(t.monoFont)
                .foregroundColor(t.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func kiriAction(
        label: String?,
        systemImage: String?,
        destructive: Bool,
        enabled: Bool,
        a11yLabel: String,
        id: String,
        t: SettingsTheme,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if let label {
                    Text(label)
                        .font(.system(size: 11, weight: .medium))
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11))
                }
            }
            .foregroundColor(destructive ? t.errorInk : t.secondary)
            .padding(.horizontal, label != nil ? 6 : 5)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 4).fill(t.hover.opacity(0.85)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(a11yLabel)
        .accessibilityIdentifier(id)
    }
}
