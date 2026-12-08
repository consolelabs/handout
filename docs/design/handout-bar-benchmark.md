# Handout Bar design benchmark

Design gate for Handout Bar (the native macOS SwiftUI menu-bar app in `mac/Sources/HandoutBar/`), bringing it to visual and ergonomic parity with the three-pillar calm synthesis established in `consolelabs/runnerpool` PR #110: **CleanShot X** calm macOS menu-bar popover and macOS Sequoia translucent Settings window, **Reflex** airy cards and attention states, and **Kiri** compact grouped operational tables. This document and the interactive prototype next to it lock every Handout Bar surface, modal sheet, and SwiftUI implementation target before the next `mac/` polish wave lands.

- **Locked decision (D2 = 2A):** **SwiftUI, real shipped verbs only.** Native macOS SwiftUI + AppKit (`mac/Sources/HandoutBar/` + `mac/Sources/HandoutBarCore/`), thin shell over `bin/handout` (`handout state`, `handout status`, `handout profiles --json`, `handout ls`, `handout add <path>`, `handout refresh <id>`, `handout rm <id>`, `handout prune`, `handout config`, `handout member ls --json`, `handout member add <name> --invite-ttl 7d`, `handout member pause/resume/rotate`, `handout join <host> <code>`). Handout Bar never classifies state itself; it renders the CLI's state sentences and offers only state-allowed, shipped actions.
- **Prototype:** [handout-bar-prototype.html](handout-bar-prototype.html), one self-contained offline HTML file (inline CSS, JS, and SVG icons, zero external CDNs or runtime dependencies). Open it with `file://` or `orca-view`.
- **Existing references (preserved read-only):** [share-bar-redesign.html](share-bar-redesign.html) and [share-bar-interactions.md](share-bar-interactions.md) remain intact so existing `mac/` screenshot and contract scripts never break.
- **Three-pillar calm synthesis:**
  - **CleanShot X (native macOS benchmark):** Governs the **Menu-Bar Popover** (single-column native menu `<= 480px` tall, `scrollHeight <= clientHeight` with zero vertical scrollbar, clean file/folder drop row, right-aligned native keyboard shortcuts `⌘N`, `⌘K`, `⇧⌘M`, `⌘,`, 1-line quiet status/micro-proof footer, zero cluttered pill walls) and the **Settings Window** (macOS Sequoia `210px` translucent left sidebar with tenant identity header + colored rounded-square SF-style icons + `About` pinned at bottom; right pane uses bold section headings over soft rounded grouped inset cards with `12px` radius, hairline dividers, right-aligned controls, and clean diagnostic modal sheets backed by `handout status`, `handout profiles --json`, `handout ls`, `handout prune`, and `handout state`).
  - **Reflex (`reflex.farm`):** Governs **Cards, Spacing & Attention States** in the full window (`All Links` and `Members & Invites`): search-first `⌘K` filter bar (zero `<select>` dropdown walls), generous 2-column airy rounded cards, 1 semantic status pill top-right, 1 muted metadata line, and a **dashed amber outline (`1.5px dashed`) ONLY on items needing attention** (expiring soon, paused member, broken/offline target, pending invite).
  - **Kiri (`libracoder/kiri`):** Governs **Compact Grouped Table Mode** (`Cards | Table` toggle in `All Links` and `Members & Invites`): high-density scannable rows grouped by status or owner, aligned tabular numerals for hits, size, and expiry, and subtle hover quick-actions (`Copy URL`, `Open`, `Refresh`, `Remove`).

## 1. Architecture and surface map

Handout Bar is a thin macOS menu-bar agent (`LSUIElement`, no Dock icon) backed by `bin/handout`. Every state transition flows through the CLI and its step journal.

```text
               Handout Bar (mac/Sources/HandoutBar/: native SwiftUI + AppKit, no Dock icon)
                 macOS Sequoia  ·  Local origin + Cloudflare R2 + Multi-member tenants
 +--------------------+  +---------------------+  +---------------------+  +-----------------------+
 | 1 Menu-Bar Popover |  | 2 All Links Window  |  | 3 Members & Invites |  | 4 Sequoia Settings    |
 |   CleanShot X      |  |   Reflex Cards <->  |  |   Owner view        |  |   210px translucent   |
 |   <= 480px calm    |  |   Kiri Grouped Tbl  |  |   Cards <-> Table   |  |   sidebar + colored   |
 |   0-scrollbar      |  |   ⌘K search-first   |  |   Sealed-code       |  |   SF icons + 12px     |
 |   ⌘N ⌘K ⇧⌘M ⌘,     |  |   0 <select> walls  |  |   invite & pause    |  |   inset cards +       |
 |   1-line proof     |  |   Hover quick-acts  |  |   confirm sheets    |  |   Status/State modals |
 +---------+----------+  +----------+----------+  +----------+----------+  +-----------+-----------+
           |                        |                        |                         |
           v                        v                        v                         v
   handout state            handout state            handout member ls --json   handout profiles --json
   handout add <path>       handout ls               handout member add <name>  handout config
                            handout refresh <id>       --invite-ttl 7d          handout status
                            handout rm <id>          handout member pause       handout state
                                                     handout member rotate      handout prune
                                                     handout join <host> <code>
```

## 2. Three-pillar design system synthesis

| Pillar | Role in Handout Bar | Guardrails enforced |
|---|---|---|
| **CleanShot X** (native macOS benchmark) | Governs **Menu-Bar Popover** and **Sequoia Settings Window**. | Popover: single-column `<= 480px` tall, `scrollHeight <= clientHeight` (zero vertical scrollbar), quick file/folder drop row, max 4 recent links with 1-click Copy feedback, right-aligned shortcuts (`⌘N`, `⌘K`, `⇧⌘M`, `⌘,`), 1-line quiet status/micro-proof footer (`Ready · 12 active · Cloudflare R2`), zero pill walls or noisy chrome. Settings: `210px` translucent sidebar with tenant identity card, 5 colored rounded-square icon rows (`General`, `Storage & Domain`, `Members`, `Defaults & Expiry`, `Diagnostics`) + `About` pinned at bottom; right pane uses bold section headings over soft rounded grouped inset cards (`12px` radius, hairline dividers, 1 control per row, right-aligned controls). |
| **Reflex (`reflex.farm`)** | Governs **Airy Cards & Attention States** in `All Links` and `Members & Invites`. | Search-first `⌘K` filter bar + lightweight status pills (zero `<select>` dropdown walls). Airy 2-column rounded cards (`12px` radius) with generous padding, 1 semantic status pill top-right, 1 muted metadata line, and **dashed amber outline ONLY on attention items** (expiring in `< 6h`, offline Mac/broken target, paused member, pending/expired invite). Healthy items stay calm with thin hairlines. |
| **Kiri (`libracoder/kiri`)** | Governs **Compact Grouped Table Mode** in `All Links` and `Members & Invites`. | Crisp `Cards \| Table` segmented toggle. High-density scannable rows grouped by status (`Needs Attention`, `Active`, `Expired`) or owner, aligned tabular numerals (`font-variant-numeric: tabular-nums`) for hits, size, and expiry, and subtle hover quick-actions (`Copy URL`, `Open`, `Refresh`, `Remove`). |

## 3. Honest audit of current Handout Bar UI vs target pillars

Inspection of `mac/Sources/HandoutBar/` (`HandoutBarView.swift`, `ListBody.swift`, `PopoverController.swift`, `AllLinksView.swift`, `SettingsRootView.swift`, `GeneralPane.swift`, `TenantsPane.swift`, `MembersPane.swift`, `AdvancedPane.swift`) and `docs/design/share-bar-redesign.html` surfaces 10 concrete parity gaps:

| # | Area | Current implementation (`mac/Sources/HandoutBar/` & `share-bar-redesign.html`) | Parity gap vs target pillar | Target contract |
|---|---|---|---|---|
| **G1** | Popover height & scroll | `ListBody.swift` wraps recent links in `ScrollView(.vertical, showsIndicators: true)` capped at `maxListHeight = 360` plus header, search box, Mine/Team switcher, "Show all", and footer. Total height routinely exceeds `480px` and shows a vertical scrollbar. | Violates Pillar 1 (CleanShot X `<= 480px`, 0 vertical scrollbar). | Cap popover to `<= 480px` with `scrollHeight <= clientHeight` (zero scrollbar), showing max 4 recent links; full catalog lives in `All Links`. |
| **G2** | Popover shortcuts & quick share | `ListBody.swift` header uses icon-only `+` and gear buttons with no visible shortcuts. Drag-and-drop only appears during an active drag (`DropOverlay` in `HandoutBarView.swift`). | Missing native CleanShot X right-aligned keyboard shortcuts and calm quick-share entry. | Add a compact file/folder drop row and grouped menu rows with right-aligned shortcuts: `Share File or Folder... ⌘N`, `All Links... ⌘K`, `Members & Invites... ⇧⌘M`, `Settings... ⌘,`. |
| **G3** | Popover status & micro-proof | `FooterBar` alternates between "All links answer" and "N need a look" with no storage/count context. | Lacks a calm 1-line micro-proof anchor. | Render a single quiet status/micro-proof footer line (e.g., `Ready · 12 active · Cloudflare R2`), escalating to a single amber attention link only when issues exist. |
| **G4** | Settings window navigation | `SettingsRootView.swift` (620pt wide) uses a legacy top icon tab bar (`General`, `Tenants`, `Members`, `Advanced`). | Pre-Sequoia toolbar tabs instead of macOS Sequoia `210px` translucent sidebar. | Adopt an `820px` window with a `210px` translucent left sidebar, tenant identity header, colored rounded-square SF-style icons (`General`, `Storage & Domain`, `Members`, `Defaults & Expiry`, `Diagnostics`), and `About` pinned at bottom. |
| **G5** | Settings form geometry | `GeneralPane.swift` and `AdvancedPane.swift` use two-column right-aligned `FormRow` labels with bare `FormRule` dividers and mixed checkboxes/radios/popups. | Visual density feels dated; controls are not grouped into inset cards. | Replace with bold section headings over soft rounded grouped inset cards (`12px` radius, hairline dividers, 1 control per row, right-aligned switches/pickers/buttons). |
| **G6** | Settings diagnostics & modals | `AdvancedPane.swift` puts CLI path, serve log button, legacy menu toggle, and `Copy handout state as JSON` inline in one flat form. No visual Status (`handout status`) or Profiles (`handout profiles --json`) modal sheet. | Clutters settings pane and lacks structured verification modals. | Dedicate a `Diagnostics` sidebar tab with clean modal sheets for **Tenant Status (`handout status`)**, **Profiles & Shares (`handout profiles --json` / `handout ls` / `handout prune`)**, and **Inspect State JSON (`handout state`)**. |
| **G7** | All Links view modes & density | `AllLinksView.swift` (620pt wide) renders a single flat ungrouped table with checkboxes and only a `Copy` icon per row. No card view, no status/owner grouping, no inline `Open`, `Refresh`, or `Remove` actions. | Missing Pillar 3 Reflex airy cards and Kiri grouped table with hover quick-actions. | Widen workspace window and provide a `Cards \| Table` toggle: Reflex 2-column airy cards (with dashed amber outline ONLY on attention items) and Kiri compact grouped table (grouped by status/owner, tabular numerals for hits/size/expiry, hover quick-actions: `Copy URL`, `Open`, `Refresh`, `Remove`). |
| **G8** | Attention item visual hierarchy | `AllLinksView.swift` (`metaLine`) and `TenantsPane.swift` mark expiring, offline, or paused items with muted text or a 7pt dot. | Attention items blend into healthy rows during fast scanning. | Reserve `1.5px dashed` amber outline strictly for attention items in Card mode and an amber `Needs Attention` group at top of Kiri Table mode. |
| **G9** | Members management surface | `MembersPane.swift` lives cramped inside the 620pt Settings window as a flat list with `...` overflow menus. | Hard to scan member health, quotas, and pending invites alongside links. | Give `Members & Invites` full-window Reflex/Kiri parity (plus deep link from Settings -> `Members`), with interactive **Invite Member** sealed-token modal sheet and **Pause / Rotate** confirmation sheet showing exact link impact. |
| **G10** | Prototype offline self-testing | `docs/design/share-bar-redesign.html` loads external Google Fonts (`Geist`) and has no programmatic layout assertion harness. | Cannot run deterministic offline CI/Chromium contract checks. | `handout-bar-prototype.html` is 100% offline-capable (system SF Pro stack, inline SVGs) and exposes `window.boardSelfTest()` verifying all layout, theme, modal, and zero-overflow contracts. |

## 4. Four screen contracts

| Surface | Calm layout contract | Attention & modal behavior | Bound to CLI |
|---|---|---|---|
| **1. Menu-Bar Popover** | Strictly `<= 480px` tall, `scrollHeight <= clientHeight` (zero scrollbar), `332px` wide. Header with status dot + tenant hostname (`s.example.com`) + subtle role/storage tag. Compact file/folder drop strip, max 4 recent links (click row copies URL with inline `Copied` flash), grouped menu rows with right-aligned shortcuts (`Share File or Folder... ⌘N`, `All Links... ⌘K`, `Members & Invites... ⇧⌘M`, `Settings... ⌘,`), and 1-line quiet status/micro-proof footer (`Ready · 12 active · Cloudflare R2`). | Zero pill walls, zero inline search clutter or `<select>` controls inside the popover. If an item needs attention, the footer shows a single amber dot + `N need a look` link that opens `All Links` filtered to Attention. | `handout state`, `handout add <path>` |
| **2. All Links Window** | Search-first `⌘K` filter bar + lightweight status pills (`All`, `Active`, `Attention`, `Expired`) + `Group by` segmented control (`Status \| Owner`) + `Cards \| Table` view toggle. **Zero `<select>` elements anywhere.** | **Reflex Cards:** 2-column airy cards (`12px` radius), semantic status pill top-right, muted metadata line, tabular hits/size/expiry, inline quick-actions, dashed amber outline ONLY on attention items (expiring in 2h, offline Mac, paused owner). **Kiri Table:** compact grouped rows with tabular numerals and hover quick-actions (`Copy URL`, `Open`, `Refresh`, `Remove`). | `handout state`, `handout ls`, `handout refresh <id>`, `handout rm <id>` |
| **3. Members & Invites** | Owner/Admin management view sharing the same search-first `⌘K` bar, status pills (`All`, `Active`, `Attention`), and `Cards \| Table` toggle. Primary `+ Invite Member` button top-right. | Attention states (paused member, offline machine with live links, expired invite code) get the dashed amber outline in Card mode. **Invite Member** opens a modal sheet (member `<name>`, storage mode `--cloud` / `--machine`, `--invite-ttl 1d / 7d / 30d`, generated `handout member add <name> --invite-ttl 7d` and `handout join <host> <code>` copy block). **Pause / Rotate** opens a confirmation sheet stating what stops (cross) and what keeps working (check). | `handout member ls --json`, `handout member add <name> --invite-ttl`, `handout member pause`, `handout member resume`, `handout member rotate`, `handout join <host> <code>` |
| **4. Sequoia Settings Window** | `840px` wide window with `210px` translucent sidebar (`backdrop-filter: blur()`), tenant identity card (`s.example.com` / Owner · Tier T2), 5 colored rounded-square SF-style icon tabs (`General`, `Storage & Domain`, `Members`, `Defaults & Expiry`, `Diagnostics`) + `About` pinned at bottom. Right pane has bold section headings over soft rounded grouped inset cards (`12px` radius, hairline dividers, right-aligned controls). | **Diagnostics** pane launches clean modal sheets for **Tenant Status** (`handout status`), **Profiles & Shares** (`handout profiles --json` / `handout ls` / `handout prune`), and **State JSON** (`handout state`). Zero raw config dumps inline. | `handout profiles --json`, `handout config`, `handout status`, `handout state`, `handout prune` |

## 5. Visual and motion spec

| Token | Value |
|---|---|
| Type | System UI stack (`-apple-system`, `"SF Pro Text"`, `"SF Pro Display"`, `system-ui`, `sans-serif`); `font-variant-numeric: tabular-nums` for hits, file sizes, expiries, and counts; `ui-monospace` (`SF Mono`) only for hostnames, URLs, CLI commands, and sealed tokens |
| Corners | Windows `12px`, popover `12px`, Reflex cards `12px`, Settings inset cards `12px`, sidebar icon tiles `6px`, pills `999px` |
| Materials | Menu bar, popover, and `210px` Settings sidebar use `backdrop-filter: blur(28px) saturate(170%)`; `prefers-reduced-transparency` falls back to solid surfaces |
| Attention states | `1.5px dashed var(--orange)` reserved strictly for items needing attention (expiring soon, broken/offline target, paused member, expired invite); healthy items use thin hairlines (`0.5px`) |
| Motion | `160ms` to `240ms` micro-interactions (`cubic-bezier(.2,0,0,1)`); `prefers-reduced-motion: reduce` disables transitions |
| Themes | First-class Light and Dark tokens via `:root[data-theme="light"|"dark"]`, matching macOS Sequoia semantic colors and WCAG AA contrast |

## 6. SwiftUI implementation mapping (`mac/Sources/HandoutBar/`)

| Prototype surface | Existing SwiftUI file(s) | Concrete refactor path |
|---|---|---|
| CleanShot X Popover (`<= 480px`, 0 scroll) | `Popover/HandoutBarView.swift`, `Popover/ListBody.swift`, `Popover/Theme.swift` | Remove `ScrollView` from `ListBody` when showing recent 4 links; replace icon-only header actions with clean file/folder drop strip + native menu rows carrying `.keyboardShortcut` labels (`⌘N`, `⌘K`, `⇧⌘M`, `⌘,`); unify `FooterBar` into a single 1-line quiet status/micro-proof row. |
| Sequoia Settings Window (`210px` sidebar + `12px` inset cards) | `Settings/SettingsRootView.swift`, `Settings/GeneralPane.swift`, `Settings/TenantsPane.swift`, `Settings/AdvancedPane.swift`, `Settings/SettingsTheme.swift` | Replace top `TabButton` strip with `NavigationSplitView` (`navigationSplitViewColumnWidth(210)`) using `.ultraThinMaterial` sidebar background, rounded-square colored `Image(systemName:)` tiles, and `About` pinned at bottom. Convert `FormRow` + `FormRule` into a reusable `InsetCard` (`RoundedRectangle(cornerRadius: 12)`) with 1 control per row. Move Status (`handout status`), Profiles/Prune (`handout profiles --json`, `handout prune`), and State JSON (`handout state`) into `.sheet` modals in `Settings/Sheets.swift`. |
| All Links (Reflex Cards + Kiri Grouped Table) | `AllLinks/AllLinksView.swift`, `AllLinks/AllLinksStore.swift` | Add `AllLinksDisplayMode` (`.cards` / `.table`) and `AllLinksGroupBy` (`.status` / `.owner`) to `AllLinksStore`. Render `LazyVGrid` 2-column Reflex cards with dashed amber `StrokeStyle(lineWidth: 1.5, dash: [5, 4])` on attention rows; group Kiri table sections with `.monospacedDigit()` columns and `.onHover` quick-action buttons (`Copy URL`, `Open`, `Refresh`, `Remove`). |
| Members & Invites (Reflex/Kiri + Sealed Join Sheet) | `Settings/MembersPane.swift`, `Settings/MembersStore.swift`, `Settings/Sheets.swift` | Promote Members to support both Reflex Cards and Kiri Grouped Table with the same `⌘K` search-first filter bar. Keep `InviteSheet` and `ConfirmSheet` bound to `member_can` and `handout member add <name> --invite-ttl` / `pause` / `rotate` / `handout join <host> <code>`, showing exact cross/check impact counts before mutating. |

## 7. Programmatic verification (`window.boardSelfTest()`)

[handout-bar-prototype.html](handout-bar-prototype.html) embeds `window.boardSelfTest()`, executed in headless Chromium in both Light and Dark themes:

1. Popover height `<= 480px` and `scrollHeight <= clientHeight` (zero vertical scrollbar).
2. Zero `<select>` elements anywhere in the entire DOM.
3. Light and Dark theme toggle switches cleanly and preserves contrast tokens.
4. `All Links` Reflex Cards <-> Kiri Grouped Table toggle switches cleanly with zero overflow, and dashed amber outline appears strictly on attention items.
5. `Members & Invites` Reflex Cards <-> Kiri Grouped Table toggle, Invite modal (`handout member add <name> --invite-ttl` + `handout join <host> <code>`), and Pause/Rotate confirmation modal open and close cleanly.
6. Every Settings sidebar tab (`General`, `Storage & Domain`, `Members`, `Defaults & Expiry`, `Diagnostics`, `About`) renders cleanly, sidebar width is `210px`, and every Diagnostic modal (`Tenant Status`, `Profiles & Shares`, `State JSON`) opens and closes cleanly.
7. Zero horizontal overflow (`scrollWidth <= innerWidth`) across all views and zero console/page errors.

## 8. Out of scope

- SwiftUI implementation edits under `mac/`, CLI changes under `bin/handout`, and edits to the read-only `docs/design/share-bar-redesign.html` or `docs/design/share-bar-interactions.md` files.
- Unbuilt CLI verbs excluded under locked **D2 = 2A** ("SwiftUI, real shipped verbs only"): `handout doctor`, `handout reconcile`, and `handout add --stdin` are not part of this milestone, and `handout extend` is tracked strictly as a future post-v0.12 candidate.
