import HandoutBarCore
import SwiftUI

/// The calm popover: header, a file and folder drop strip, at most four recent links, the
/// grouped menu rows with their shortcuts, and one footer line. It never scrolls.
struct ListBody: View {
    @ObservedObject var store: PopoverStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropHover = false
    private var theme: Theme { Theme(scheme) }

    var body: some View {
        let model = store.viewModel
        VStack(spacing: 0) {
            header(model)
            dropStrip
            divider
            recent(model)
            divider
            menuRows
            FooterBar(store: store, footer: model.footer, proof: model.proof)
        }
    }

    private var divider: some View {
        Rectangle().fill(theme.separator).frame(height: 0.5).padding(.horizontal, 10).padding(.vertical, 5)
    }

    // MARK: header

    private func header(_ model: PopoverViewModel) -> some View {
        HStack(spacing: 6) {
            Button { store.tenantMenuOpen = true } label: {
                HStack(spacing: 6) {
                    Circle().fill(model.proof.isCalm ? theme.ok : theme.attentionInk).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(model.header.title).font(theme.titleFont).foregroundColor(theme.label).lineLimit(1).truncationMode(.middle)
                    if model.header.hasChevron {
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundColor(theme.secondary)
                    }
                }
                .padding(.horizontal, 6).padding(.vertical, 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tenant-button")
            .accessibilityLabel(model.header.hasChevron ? "\(model.header.title), choose a tenant" : model.header.title)
            Spacer(minLength: 8)
            if !model.header.tag.isEmpty {
                Text(model.header.tag).font(theme.metaFont).foregroundColor(theme.secondary).lineLimit(1)
                    .accessibilityIdentifier("tenant-tag")
            }
        }
        .padding(.leading, 10).padding(.trailing, 14).padding(.top, 8).padding(.bottom, 6)
    }

    // MARK: drop strip

    /// Always there: drop a file or folder on it (the popover takes the drop), or click it to choose one.
    private var dropStrip: some View {
        Button(action: store.onAddFile) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 7).fill(theme.info.opacity(0.14)).frame(width: 26, height: 26)
                    .overlay(Image(systemName: "arrow.down.to.line").font(.system(size: 12, weight: .medium)).foregroundColor(theme.info))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Drop a file or folder to share").font(.system(size: 12, weight: .semibold)).foregroundColor(theme.label)
                    Text("or click to choose").font(theme.metaFont).foregroundColor(theme.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(dropHover ? theme.info.opacity(0.08) : theme.hover))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(dropHover ? theme.info : theme.separator, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10).padding(.top, 2).padding(.bottom, 4)
        .onHover { inside in
            if reduceMotion { dropHover = inside } else { withAnimation(.easeOut(duration: 0.16)) { dropHover = inside } }
        }
        .accessibilityIdentifier("drop-strip")
        .accessibilityLabel("Drop a file or folder to share, or click to choose")
    }

    // MARK: recent

    private func recent(_ model: PopoverViewModel) -> some View {
        let uploads = store.uploadRows
        let slots = CalmPopover.slots(uploads: uploads.count, recents: model.rows.count, tallFooter: store.state.footer?.kind == .failure)
        return VStack(spacing: 0) {
            HStack {
                Text("Recent").font(.system(size: 10.5, weight: .semibold)).foregroundColor(theme.tertiary)
                Spacer()
            }
            .padding(.horizontal, 16).padding(.bottom, 3)
            .accessibilityHidden(true)
            ForEach(uploads.prefix(slots.uploads)) { upload in UploadRowView(theme: theme, upload: upload) }
            if let empty = model.emptyText, uploads.isEmpty {
                Text(empty).font(theme.bodyFont).foregroundColor(theme.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 14).padding(.horizontal, 20)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("empty")
            }
            ForEach(model.rows.prefix(slots.recents)) { row in
                RowView(store: store, row: row, scope: model.scopeValue)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recent links")
    }

    // MARK: menu rows

    private var menuRows: some View {
        VStack(spacing: 1) {
            ForEach(PopoverMenuItem.all) { item in
                MenuRow(theme: theme, id: "pop-menu-\(item.id)", title: item.title, trailing: item.shortcutDisplay, checked: false, indent: false) {
                    store.activate(item.kind)
                }
                .keyboardShortcut(KeyEquivalent(item.key), modifiers: item.usesShift ? [.command, .shift] : .command)
            }
        }
        .padding(.horizontal, 6).padding(.bottom, 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Menu")
    }
}

/// One link row: type glyph, name, meta line, More on hover and focus.
struct RowView: View {
    @ObservedObject var store: PopoverStore
    let row: RowModel
    let scope: LinkScope
    @Environment(\.colorScheme) private var scheme
    private var theme: Theme { Theme(scheme) }

    var body: some View {
        let hovering = store.hoveredRow == row.id
        let focused = store.focusedRow == row.id && store.keyboardFocus
        let menuOpen = store.menuRowID == row.id
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 6).fill(theme.hover).frame(width: 28, height: 28)
                .overlay(Image(systemName: row.glyph).font(.system(size: 13)).foregroundColor(row.dimmed ? theme.dimmed : theme.secondary))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title).font(theme.bodyFont).foregroundColor(row.dimmed ? theme.dimmed : theme.label)
                    .lineLimit(1).truncationMode(.middle)
                Text(row.meta).font(theme.metaFont).foregroundColor(theme.secondary).lineLimit(1).truncationMode(.tail)
            }
            Spacer(minLength: 4)
            if let age = row.age {
                Text(age).font(theme.metaFont).foregroundColor(theme.tertiary)
                    .frame(minWidth: 46, alignment: .trailing)
                    .accessibilityLabel(age == "today" ? "added today" : "added \(age) ago")
            }
            Button { store.openMenu(row.id) } label: {
                Image(systemName: "ellipsis").font(.system(size: 13)).foregroundColor(hovering || focused || menuOpen ? theme.secondary : .clear)
                    .frame(width: theme.iconButton, height: theme.iconButton)
                    .background(RoundedRectangle(cornerRadius: theme.buttonRadius).fill(menuOpen ? theme.hover : .clear))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more-\(row.id)")
            .accessibilityLabel("More for \(row.title)")
            .background(GeometryReader { proxy in
                Color.clear.preference(key: MoreFramesKey.self, value: [row.id: proxy.frame(in: .named("pop"))])
            })
        }
        .padding(.leading, 10).padding(.trailing, 6).padding(.vertical, 4)
        .frame(minHeight: theme.minRowHeight)
        .overlay(alignment: .trailing) {
            // The design's `.row.flash::after`: laid over the age, not between the name and it.
            if store.flashRow == row.id {
                Text("Copied").font(.system(size: 11, weight: .semibold)).foregroundColor(theme.ok)
                    .padding(.horizontal, 4).background(theme.surface).padding(.trailing, 40)
            }
        }
        .background(RoundedRectangle(cornerRadius: theme.rowRadius).fill(menuOpen ? theme.pressed : (hovering ? theme.hover : .clear)))
        .overlay(RoundedRectangle(cornerRadius: theme.rowRadius).stroke(theme.focus, lineWidth: focused && !menuOpen ? 2 : 0))
        .contentShape(Rectangle())
        .padding(.horizontal, 6)
        .onHover { store.hover($0 ? row.id : (store.hoveredRow == row.id ? nil : store.hoveredRow)) }
        .onTapGesture { store.click(row) }
        .modifier(DragOutModifier(store: store, row: row))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("row-\(row.id)")
        .accessibilityAddTraits(.isButton)
        .accessibilityActions {
            // The same items the row menu offers, so VoiceOver reaches every one of them.
            ForEach(RowAccessibility.actions(for: row), id: \.self) { action in
                Button(action.title) { store.choose(action, for: row) }
            }
            Button("More actions") { store.openMenu(row.id) }
        }
    }
}

/// The footer line: the micro-proof (`Ready · 12 active · Cloudflare R2`) with an amber
/// `N need a look` link only when something does, or the toast and the Undo that replace it.
struct FooterBar: View {
    @ObservedObject var store: PopoverStore
    let footer: FooterModel
    let proof: MicroProof
    @Environment(\.colorScheme) private var scheme
    @FocusState private var undoFocused: Bool
    private var theme: Theme { Theme(scheme) }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(theme.separator).frame(height: 1)
            HStack(spacing: 6) {
                if let hint = store.dragOutHint {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down").font(.system(size: 12)).foregroundColor(theme.secondary).accessibilityHidden(true)
                        Text(hint).font(theme.metaFont).foregroundColor(theme.label).lineLimit(2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("footer-drag-hint")
                    Spacer(minLength: 8)
                } else if let toast = store.state.footer {
                    status(toast)
                    Spacer(minLength: 8)
                    if store.undoVisible { undoButton }
                } else if let working = store.workingLine {
                    HStack(spacing: 6) {
                        SBWorkingDot(theme: theme)
                        Text(working).font(theme.metaFont).foregroundColor(theme.label)
                    }
                    .padding(.vertical, 4).padding(.horizontal, 6)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("footer-working")
                    .accessibilityAddTraits(.updatesFrequently)
                    Spacer()
                } else {
                    baseline
                    Spacer()
                }
            }
            .padding(.leading, 10).padding(.trailing, 6).padding(.vertical, 6)
            .frame(minHeight: 36)
        }
    }

    private func status(_ footer: Footer) -> some View {
        let failed = footer.kind == .failure
        let line = failed ? FailureLine.split(footer.text) : (sentence: footer.text, next: nil as String?)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: failed ? "exclamationmark.triangle" : "checkmark.circle")
                    .font(.system(size: 12)).foregroundColor(failed ? theme.errorInk : theme.secondary)
                    .accessibilityHidden(true)
                Text(line.sentence).font(theme.metaFont).foregroundColor(failed ? theme.errorInk : theme.label)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("footer-status")
            .accessibilityAddTraits(.updatesFrequently)
            if let next = line.next {
                HStack(spacing: 6) {
                    Text(next).font(theme.monoFont).foregroundColor(theme.label).lineLimit(1).truncationMode(.middle)
                        .textSelection(.enabled)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(theme.hover))
                        .accessibilityIdentifier("footer-next")
                    PanelButton(theme: theme, title: "Copy", id: "footer-next-copy") { store.copyCommand(next) }
                }
                .padding(.leading, 18)
            }
        }
    }

    private var undoButton: some View {
        PanelButton(theme: theme, title: "Undo", id: "undo-button") { store.undo() }
            .focused($undoFocused)
            .onChange(of: undoFocused) { store.holdUndo($0) }
    }

    private var baseline: some View {
        HStack(spacing: 8) {
            Text(proof.text).font(theme.metaFont).monospacedDigit().foregroundColor(theme.secondary)
                .lineLimit(1).truncationMode(.tail)
                .padding(.vertical, 4).padding(.horizontal, 6)
                .accessibilityIdentifier("footer-ok")
            Spacer(minLength: 4)
            if let attention = proof.attentionText {
                Button(action: store.openAttention) {
                    HStack(spacing: 5) {
                        Circle().fill(theme.attentionInk).frame(width: 6, height: 6).accessibilityHidden(true)
                        Text(attention).font(.system(size: 11, weight: .semibold)).monospacedDigit()
                    }
                    .foregroundColor(theme.attentionInk)
                    .padding(.vertical, 4).padding(.horizontal, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("footer-issues")
                .accessibilityLabel(attention)
            }
        }
    }
}

/// A row that may drag out carries its link as a URL and as text; one that may not has no drag at all.
struct DragOutModifier: ViewModifier {
    let store: PopoverStore
    let row: RowModel

    func body(content: Content) -> some View {
        if row.canDrag {
            content.onDrag { store.beginDragOut(row) }
        } else {
            content
        }
    }
}

/// The placeholder row of a file being published: its step and a progress bar.
struct UploadRowView: View {
    let theme: Theme
    let upload: UploadRow

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 6).fill(theme.hover).frame(width: 28, height: 28)
                .overlay(Image(systemName: "arrow.up.doc").font(.system(size: 13)).foregroundColor(theme.secondary))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(upload.title).font(theme.bodyFont).foregroundColor(theme.label).lineLimit(1).truncationMode(.middle)
                Text(upload.meta).font(theme.metaFont).foregroundColor(theme.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            ZStack(alignment: .leading) {
                Capsule().fill(theme.hover)
                GeometryReader { proxy in
                    Capsule().fill(theme.info).frame(width: proxy.size.width * (upload.fraction ?? 0))
                }
            }
            .frame(width: 44, height: 4)
            .padding(.trailing, 8)
            .accessibilityHidden(true)
        }
        .padding(.leading, 10).padding(.trailing, 6).padding(.vertical, 4)
        .frame(minHeight: theme.minRowHeight)
        .padding(.horizontal, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Publishing \(upload.title), \(upload.meta)")
        .accessibilityIdentifier("upload-\((upload.title))")
    }
}

/// A small steady ring beside "Working:": motion is never the only sign, and Reduce Motion needs none.
struct SBWorkingDot: View {
    let theme: Theme
    var body: some View {
        Circle().stroke(theme.info, lineWidth: 1.5).frame(width: 9, height: 9).accessibilityHidden(true)
    }
}
