# Design guideline

The look of Handout app, the SwiftUI and AppKit menu bar app in `mac/`, so a new screen needs no new decision (DSN-02). The values below are the ones the code holds. The code is the source: when this page and the code disagree, the code wins and this page is fixed in the same PR. The design pages the values came from, and the interaction table for every control, are in `docs/design/` (`share-bar-redesign.html`, `share-bar-interactions.md`).

The app follows the macOS Human Interface Guidelines: system font, SF Symbols, the system light and dark appearances, standard menus and windows. It adds three things of its own: a token palette tuned for contrast, a state word beside every state color, and one rule that the app never classifies state itself (it shows what `handout state` and `handout profiles --json` say).

## Color

Three tiers, in `mac/Sources/HandoutBarCore/Tokens.swift`. A view never writes a hex value of its own: it reads `Theme` (`mac/Sources/HandoutBar/Popover/Theme.swift`) or `SettingsTheme` (`mac/Sources/HandoutBar/Settings/SettingsTheme.swift`), which turn the tokens into SwiftUI colors.

```
 primitive tier ----> semantic tier ----> component tier
 (labels, surfaces,   (what a state means:  (chip background and
  sizes; the same in   attention, error,     foreground, toast; no
  both appearances)    quiet, info, ok)      value of its own)
                            ^
                            |
                dark mode overrides this tier only
```

| Token | Light | Dark | Use |
|---|---|---|---|
| `label` | `#1d1d1f` | `#f5f5f7` | Body text and glyphs |
| `labelSecondary` | `#5f5f64` | `#b0b0b6` | Secondary text, empty-state text |
| `labelTertiary` | `#6b6b70` | `#919196` | Placeholders, ages |
| `labelDimmed` | `#66666b` | `#9a9aa0` | Dimmed rows |
| `window` | `#f5f5f7` | `#26262a` | Settings surface; the contrast reference |
| `field` | `#ffffff` | `#1e1e21` | Text fields |

| State tone | Fill light | Ink light | Fill dark | Ink dark |
|---|---|---|---|---|
| attention | `#ff9500` | `#8a4b00` | `#ff9f0a` | `#ffc266` |
| error | `#ff3b30` | `#a3190f` | `#ff453a` | `#ff9a93` |
| quiet | `#8e8e93` | `#4a4a4f` | `#98989d` | `#d1d1d6` |
| info | `#0060df` | `#0050b8` | `#0a6fe0` | `#8cc4ff` |
| ok | `#28a745` | (label) | `#30d158` | (label) |

- A fill is a chip background (at 14% light, 24% dark, over the window) or a dot. The ink is the text and the glyph of that tone. `ok` has no ink: its dot sits beside a word in the label color.
- Focus ring: the info hue, `#4c9bff` in dark. Hover, pressed and selected tints are the label color at 6%, 10% and 8%. A separator is the label color at 9%.
- Contrast is a test, not a promise: text and chip text reach 4.5:1, glyphs and the focus ring 3:1, in both appearances (`Palette.contrastPairs`, checked in `mac/Tests/HandoutBarCoreTests/TokensAndStateWordTests.swift`). A new color adds its pair there.
- The popover root paints an opaque surface (`#eff0f3`, dark `#2b2c31`), calibrated so a capture reads as the design render. Those are local surfaces in `Theme`, not tokens.
- Color never carries meaning alone: every state color sits beside a symbol and a word.

## Type

The system font (SF Pro), sized in points from the primitive tier. No custom font ships with the app.

| Role | Size | Weight or design | Where |
|---|---|---|---|
| Title | 15 | semibold | Popover header, sheet titles |
| Body | 13 | regular | Rows, menus, sentences |
| Mono | 12 | monospaced | Links, hostnames, commands to copy |
| Meta | 11 | regular | Ages, counts, captions |

Write the words a person reads in sentence case, short and plain. A refused action shows the CLI's stable code as a sentence plus the next step, never the raw code alone.

## Spacing and layout

- The popover is 340 points wide; its row menu is 208. The Settings and All links windows are 620 wide; Quick Look is 560.
- A row is at least 40 points tall, with a 7 point corner radius. Buttons take 6, chips 4. An icon button is a 26 point square.
- Padding steps of 4, 8, 12 and 16 points; a menu group is set off by a divider with 4 points above and below.
- Every window paints its surface on its root (`WindowSurface`), so a window never shows the default background.
- Windows and sheets are standard AppKit windows; the status item and its menu are an `NSStatusItem` (`mac/Sources/HandoutBar/StatusItemController.swift`).

## Components

- **State word.** A symbol and a word for each link and member state (`mac/Sources/HandoutBarCore/StateWord.swift`): `checkmark.circle` live, `moon` offline, `pause.circle` paused, `clock.badge.xmark` expired, `nosign` removed by admin, `square.on.square.dashed` replaced, `lock.slash` no login gate. A new state adds its symbol and word there; a test fails when one is missing.
- **Chip.** The state word on its tone's fill at chip opacity, the ink for text, 4 point radius.
- **Row.** Name, state word, age in meta type; hover and pressed tints; a row menu with safe actions first and a divider before destructive ones.
- **Toast.** Dark on light and light on dark (`toastBackground`, `toastForeground`), with one action in `toastAction`.
- **Symbols.** SF Symbols only, at the weight of the text beside them.
- **Destructive action.** A sheet that shows what will change before it runs (`ImpactSheet`), with the destructive fill `#d70015` on the confirm button.
- **Accessibility.** Every control has a label and, where a test drives it, an accessibility identifier. The keyboard reaches every action, including the global hotkey and the row menu.

## States (empty, loading, error)

The app shows the state the CLI reports; it never infers one. The full table is section 1 of `docs/design/share-bar-interactions.md`.

| State | What shows |
|---|---|
| Loading | "Loading…" in the menu until the first `profiles` result, so the item never opens empty |
| CLI missing | "Install the handout command", with a button that copies the install command |
| CLI too old | "Update Handout to" the minimum version, with a button that copies the upgrade command |
| No tenant | The first-run panel: join a team, or set up a hostname |
| Empty list | One sentence in secondary text where the rows would be |
| Error | The CLI's code as a sentence and the next step, in the error ink with its symbol |
| A long step | "step n of m: name" from the step journal while it runs; Cancel keeps the journal so Resume continues |

Proof for a change to what the app shows: light and dark screenshots from `mac/shots.sh`, under `docs/verification/<slug>/`, linked by the head sha (VER-04). The `ui-change` skill has the steps.
