# SPEC-012 R1c: suite rename, delta from the spec

Only what the spec did not say. The wave itself is in `docs/specs/SPEC-012-handout-state-rename.md` section 5.

## Decisions

- **Two commits, rename first.** `git mv tests/share.sh tests/handout.sh` is its own commit with no content edit, so git shows a 100% rename. The edits follow in a second commit.
- **Keep zones in the suite.** `tests/handout.sh` keeps `SHARE_*` in the four places that drive a binary from before the rename or test the old names on purpose: the `names:` sections (TS, EN, LG, KC, MX, MG), the v0.5.1 `state` check, the two r2 compat sections, and the groundwork section (`GW_OLD` and `GW_HEAD` run beside HEAD in the same helpers). Everywhere else every `SHARE_X` became `HANDOUT_X`.
- **Header mirror.** The header exports the nine isolation variables under both names. A tag binary reads only `SHARE_*`, so without the mirror a call to it would fall back to the real `~/share`.
- **Helpers that can run either binary pass both names.** In the keep zones a bare `SHARE_TUNNEL=1` loses to the exported `HANDOUT_TUNNEL=0`, so each inline override of the nine names also sets its `HANDOUT_` twin. The precedence rows (EN-01, EN-02, EN-04, MX-13, MG refusal) are left alone, because they test exactly that.
- **`SHARE_TEST_*` renamed everywhere**, including the keep zones: no old binary reads a test seam under either name in those zones. The header loop still maps an exported `SHARE_TEST_*` to `HANDOUT_TEST_*`.
- **`env -u SHARE_X -u HANDOUT_X` pairs stay pairs.** A blind rename would have turned them into two copies of the new name.
- **Live legs.** `tests/e2e.sh` and `tests/e2e-migrate.sh` rename only their own knobs (`HANDOUT_E2E_*`, `HANDOUT_BIN`) and map the old names at the top. Their CLI-facing `SHARE_*` stay, because they drive the binary on `PATH` and a remote stand-in that can be older. `e2e-r2.sh` and `e2e-tenant.sh` are not in the wave's file list and are untouched, so they still read `SHARE_E2E_*`.
- **`tests/worker.mjs`** reads `HANDOUT_WORKER_SRC` first, then `SHARE_WORKER_SRC`. The `SHARE_WORKER_JS` heredoc marker and the `SHARE_PATH_UNKNOWN` refusal code stay: they are in `bin/handout` and are kept names.
- **`.cursor/rules/repokit.mdc`** was re-rendered with `repokit init` in a throwaway clone and only that one file was copied back. `init` also writes `.repokit/`, which this repo does not track.
- **Door row in `AGENTS.md`** gained "each mirrored by a `HANDOUT_*` name that wins". No rule ID moved, so `docs/team/TEAM-WORKFLOW.md` is unchanged.
- **`development.md` kept-names table** lost the `mac/Sources/ShareBar*` row: the folders are `HandoutBar*` now.
- **Stale defaults in end-user docs.** `docs/setup.md` and `docs/how-it-works.md` still show `~/share`, `~/.config/share` and `foundation.d.share*` in their tables. They gain one note at the top saying these are the share-era names and what a fresh install uses. A full rewrite of those tables needs a decision per row (path, label, Keychain item), so it is not in this PR.
- **UML.** `docs/SYSTEM-DESIGN.md` and `docs/design/architecture-uml.html` say `HandoutBar` now. The 47 rendered PNGs still carry the old label until the next regeneration.

## Open

- Whether the `setup.md` and `how-it-works.md` tables should move to the new names in a follow-up.
- `e2e-r2.sh` and `e2e-tenant.sh` still use `SHARE_E2E_*`.
