# Implementation notes: spec012-r1a-names-resolve

The delta between `docs/specs/SPEC-012-handout-state-rename.md` (Wave R1a) and what landed, in the spec's own order.

## Env normalization (EN)

- The loop at the top of `bin/handout` maps `SHARE_X` to `HANDOUT_X` only when `HANDOUT_X` is unset. A set-but-empty `HANDOUT_X` wins, so an empty override produces the built-in default, not the old name's value (rule 1 of the spec).
- `HANDOUT_MINTER_TOKEN`, `HANDOUT_R2_TOKEN` and `HANDOUT_R2_KEY_ID` are printf-assigned, never exported (rule 3). All other normalized values are exported so children see one canonical name.
- After the loop, `bin/handout` reads only `HANDOUT_*`. The listed exceptions are writes for compatibility: both env names are exported into service files (plist and systemd), `HANDOUT_PROFILE` and `SHARE_PROFILE` are both exported for children, `profiles_child_env` unsets all 12 location/profile keys, the member-token scrubber drops both `*_MINTER_TOKEN` names, `export -n` covers both `*_R2_TOKEN` names, the serve prune loop unsets both `*_EXIT_FILE` names, and the migrate remote template exports `*_IMPORT_MAX_BYTES` under both names.
- The 14-key strip list in `mac/Sources/ShareBarCore/CLI.swift` carries the six location overrides under both names plus both `*_PROFILE` names; the suite keeps the bash `profiles_child_env` list and the Swift list equal.

## Name resolution (FR, LG, MX)

- `names_resolve` is the only builder of the config base, root base, `config_dir`, `root`, `profiles_dir` and `names`. It runs once, after `--profile` is parsed and before any path is used.
- `names` is `handout`, `share`, `custom` (both paths pinned, config dir outside either standard base) or `mixed` (the folder table refused). Under `mixed`, `names_resolve` stores the report and returns; the gate right after the call lets `profiles --json` (emits the single default error row), `version`, `help` and `migrate --names*` through and refuses everything else with `names_mixed`.
- Compat links are excluded from detection with `-ef` folder identity on the bases.
- `mk_root` refuses a root base that holds `.git` with `names_target_taken` (covers a checkout at `~/handout` or `~/share`).
- The `names_mixed` message lists each install's config and link folders with link counts and the serving one, prints `mv` fix commands without running them, and names the two env vars an emergency `stop` can pin.

## Keychain and labels (KC)

- `kc_get`/`kc_has` read `handout-*` first, then `share-*`. `kc_set` picks the write name: the install's own names, or for `custom` the name already holding the item (new when neither). A store writes the resolved name and deletes the other; `token_forget`/`api_token_forget` delete both.
- `svc_label` resolution: `HANDOUT_SERVICE_LABEL`, then an existing `so.console.handout[.profile]` service file, then an existing `foundation.d.share[.profile]` file, then the install's names (old for `share` installs, new otherwise). `svc_label_alt` returns the other set's label when its file exists; `stop`, `service uninstall` and `service status` handle both.

## state.paths

- `paths: {names, root, config_dir}` is emitted by both `cmd_state` and `cmd_state_r2`; home paths are `~`-abbreviated; `schema` stays 1.

## Deliberate deviations

- `docs/team/development.md` kept-names table and `AGENTS.md` door row stay unchanged in R1a: the share-era names are still honored, so the tables remain true. They update in R1c/R2 when the surfaces rename.
- `tests/share.sh` keeps its name and `SHARE_` control variables (R1c renames it). The suite reads `HANDOUT_TEST_*` after the same normalization loop the CLI uses, then clears both prefixes (TS-02).
- Suite tests that seed `.config/share` or `~/share` keep running under `share` names via auto-detection, so most existing assertions are unchanged. Tests that run `setup` on a fresh fake HOME now produce handout paths; their path/label/Keychain assertions are flipped mechanically.
- HR-02: the embedded Worker source is untouched; the proof file records identical SHAs before and after. The heredoc delimiter stays `SHARE_WORKER_JS`: `tests/worker.mjs` and the old binary's extractor match that tag literally, and it is source plumbing, not a surface a user sees.

## Review blocker (antigravity, PR #110 @ ed191d7)

`cmd_serve` exported only `HANDOUT_API_TOKEN_OFF`; the hourly `bash "$0" prune` child re-ran
`names_resolve` on a mixed home and died `names_mixed` in serve.log, so expired links were never
pruned (spec Section 2: serve's children inherit the resolved paths). Fix: cmd_serve now exports
`HANDOUT_CONFIG_DIR`/`SHARE_CONFIG_DIR`/`HANDOUT_ROOT`/`SHARE_ROOT` with the resolved values, which
is the same pinned-paths bypass `names_mixed_next` already documents for an emergency stop. MX-12
grew the failing-first check: HANDOUT_PRUNE_EVERY=1 on start, a seeded expired row after the mixed
flip, then row gone + pub dir gone + the live link still 200 (RED `1 1` pre-fix, GREEN post-fix).
