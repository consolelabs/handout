# Implementation notes: SPEC-012 Wave R2, Handout Bar rename

Delta from `docs/specs/SPEC-012-handout-state-rename.md`. What the spec already says is not repeated.

## Decisions the spec left open

- **Where the root comes from.** `ProfileRoot.resolve(profile:stateRoot:home:)` in `HandoutBarCore` is the one resolver. It takes `state.paths.root` (a `~/...` or absolute path), expands `~` with the injected home, and falls back to the share-era layout (`~/share`, `~/share/profiles/<name>`) for a missing, empty, relative or `~user` value. `state.paths.root` is already the profile's own root (`~/handout/profiles/work`), so the app never appends `profiles/<name>` itself.
- **Three call sites, one resolver.** Show in Finder (`FinderPath.pub`), Quick Look (`QuickLookModel`, through `RowModel.root`) and show log (`SettingsStore.showServeLog`, which had its own inline copy of the layout).
- **`RowModel.root`.** A new optional field, filled from `state?.paths?.root` in `PopoverViewModel.row`. Default nil, so every existing memberwise call keeps compiling.
- **Drag out.** It carries the link URL (`DragPayload`), not a file path, so it never reads a folder. No test was invented for it.
- **Empty `HANDOUT_BIN`.** A set-but-empty `HANDOUT_BIN` now wins over `SHARE_BIN` (the CLI's rule 1). "Wins" with an empty value means no override: the fixed probe paths run, not the stale `SHARE_BIN`.
- **Both names to the CLI.** `CLI.bothNames` runs on the `environment:` the callers pass to `spawnCancellable` (`ERROR_JSON`, `PROGRESS`, `MINTER_TOKEN`; `CLIPBOARD` was already sent both ways). It overwrites both names from the one value, so an inherited empty `HANDOUT_PROGRESS` cannot shadow the app's `SHARE_PROGRESS=1`.
- **The app's own debug variables** (`FAKE_DIR`, `SHOTS_HOME`, `SHOTS_DROP_FILE`, `HANDOUTBAR_DEBUG_ADD_PATHS`, `HANDOUTBAR_OP_BIN`) are read with `EnvNames.value(new, fallback: old)`. The fixture scripts under `mac/Tests/fixtures/` still export the old names and keep working through the fallback; they were not rewritten.
- **`compat-check.sh`.** It looks for `HandoutBarCore` in the tag and falls back to `ShareBarCore`. The temp package and the Swift `import` are filled from a `__CORE__` placeholder, with the heredocs left quoted.

## Things outside the written file scope

- `.github/scripts/ci-changes-test.sh`: two case lines named the old paths and failed once `ci.yml:45` changed. Updated to the new paths. The spec lists this file with `ci.yml`.
- `mac/Tests/fixtures/{popover,states}/*.sh`: three `for i in` loops tripped shellcheck once the files changed (`pr-shape` runs shellcheck on every changed script). The loop variable became `_`.
- The StatePaths test uses `/srv/data/links` for the non-home absolute root, because the leak gate flags `/Volumes/`.
- `tests/share.sh:1262` named the old `CLI.swift` path (the strip-list check). One path string changed, with the coordinator's approval, because R1b owns the rest of `tests/`.
- **Left for the other waves:** the live docs still name `ShareBar` (README, `docs/SYSTEM-DESIGN.md`, `docs/team/development.md`, `docs/team/onboarding.md`, `docs/product/design/guideline.md`). See the PR body.

## Open questions

- MB-03 (signed before and after, designated requirement) needs the release identity and runs by hand before release.
