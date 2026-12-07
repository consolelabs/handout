# Implementation notes: spec012-r1b-migrate-names

Worktree `w-rename-r1b`, branch `feat/spec012-r1b-migrate-names`. `handout migrate --names` is implemented in `bin/handout`; the MG test sections in `tests/share.sh` pass under brew bash and `/bin/bash` 3.2 with zero leaked processes.

## Test additions (`tests/share.sh`)

- `section_always "names: SPEC-012 R1b migrate fixtures"`: stateful `launchctl`, `security`, `caddy`, `uname` stubs in `$WORK/mgstub`; helpers `mg`, `mg_seed`, `mg_tree`, `mg_down`, `mg_code`, `mg_kill_at`.
- `names: SPEC-012 R1b migrate --names (MG-01, MG-02, MG-03, MG-07, MG-09, MG-10, MG-11)` and `names: SPEC-012 R1b migrate --names crash, rollback and verify (MG-04, MG-05, MG-06, MG-08)`. Both match the shard regex `names: SPEC-012`, so `tests/ci/shards.txt` is unchanged.

## What shipped (`bin/handout`)

- `names_resolve` sets `names=migrating` instead of dying when `plan.json` exists and the paths are not both pinned. The gate after the call lets `version`, `help`, `profiles` and `migrate --names*` through; everything else dies `names_migrating`.
- Dispatcher: any `migrate` carrying `--names` routes to `cmd_migrate_names`; `--names` with `--to` is an error.
- `op_dir_override` (`$xdg/.handout-names/ops`) replaces `$root/ops` in `op_begin`, `op_write`, `op_done` and the `HANDOUT_OP_PAUSE` release path in `op_hold`; `op_begin` skips `mk_root` under the override. `lock_dir` (`$mn_dir`) parks locks under `.handout-names`, not the moving root.
- `cmd_serve` guard (MG-10): before `HANDOUT_EXIT_FILE`, `mk_root` or any path creation, die `names_migrating` when `plan.json` exists and `$config_dir` or `$root` is missing.
- Steps: 1 plan (lock, `plan.json`), 2 keys (copy via `security -i` stdin, read back, compare digests), 3 stop (pinned child `stop`, wait for pid and port), 4 config and 5 links (`mv` then `ln -s`; holds `4a`/`5a` between rename and link), 6 service (park the old plist, write the new one, start serving profiles through pinned children), 7 verify, 8 finish (parked files to `.handout-names/services/`, `plan.json` to `done.json`).
- Auto-rollback on any failure in steps 2 to 7, exit 1 with `names_verify_failed`. `--rollback` is idempotent and works on an unfinished plan or on `done.json`; `--cleanup` needs `done.json`, removes compat links, old Keychain items and parked service files, and writes `cleaned.json`, after which `--rollback` refuses `names_no_rollback`.

## Late deltas from the plan

- `cmd_stop` reorder: when neither the own-label plist nor unit exists, the alt-label service file is unloaded before any bare `kill`. A bare `kill` first TERM'd the serve and the alt unload TERM'd it again mid-EXIT-trap, orphaning its caddy on the port (found via MG-04 kill@7). A serve that survives the unload was never the loaded job and still dies exactly once.
- `mn_step_3` and `mn_undo` reap a caddy left bound to the migrated root's `Caddyfile` (a serve killed out from under its trap leaves one) before checking the port and before restarting.
- `mg_code` masks `mg`'s nonzero exit inside the pipeline so `pipefail` does not append `none` after a refusal code.
- MG-11 counts 6 `handout@@` items after cleanup (three profiles times two items), not 1. MG-08 counts the old CLI's two `ls` lines per share, not 1.
- The `HANDOUT_PROBE_DIRS` seam is new (a real `/opt/homebrew/bin/handout` must not trip `names_old_cli` in tests). `cloudflared` is required in preflight only when the tunnel is on.
