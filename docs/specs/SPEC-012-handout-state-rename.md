# Spec: the `share` to `handout` rename of state, config, service and source

Generated: 2026-12-07
Status: DRAFT (design only; no code ships with this file)
Lane: full (every build PR touches a door path)
Issue: [#72](https://github.com/consolelabs/handout/issues/72), open until this spec ships and the live cutover is done
Depth: blind-spot (failure: the CLI and the running login service read two different folders, so links look gone, or a restart takes live links down with no way back)
Audit base: commit `bb56a4f`. Code is cited by function name, because v0.11 wave 3 is moving the line numbers.
References: `docs/specs/SPEC-010-state-groundwork.md` (`op_steps`, refusal codes), `docs/SYSTEM-DESIGN.md` (Rev D, "Wire and on-disk contract"), `docs/team/development.md` ("Names kept from the share era"), [the decision brief](../briefs/DECISION-BRIEF-v1-roadmap-and-architecture.md) (addendum of 2026-12-07).

## The short answer

- **Everything on the user's machine gets the new name.** Environment variables, folders, Keychain items, login services, Swift sources and the test suite.
- **Everything on Cloudflare keeps the old name.** A live tenant, a sent invite and an older CLI all match those strings.
- **An upgrade changes nothing by itself.** An existing install keeps its `share` names until its owner runs `handout migrate --names`.
- **One install has one set of names.** Folders, Keychain writes and service labels move together, never one at a time.
- **When two sets of data exist, the CLI refuses instead of guessing.** Links that are already up stay up.

```text
              this machine                                  Cloudflare
 +--------------------------------------+      +----------------------------------+
 | SHARE_*              -> HANDOUT_*    |      | share.json   /_share/redeem      |
 | ~/.config/share      -> ~/.config/   |      | X-Share-*    share-invite-id:    |
 |                         handout      |      | Worker, tunnel, VPC Service,     |
 | ~/share              -> ~/handout    |      | Access app and token names       |
 | share-tunnel*, -api* -> handout-*    |      | v, codes_v, min_cli, codes       |
 | foundation.d.share*  -> so.console.  |      |                                  |
 |                         handout*     |      |                                  |
 +--------------------------------------+      +----------------------------------+
   bucket 1: new name, old one still works       bucket 3: not touched

 +--------------------------------------+
 | mac/Sources/ShareBar* -> HandoutBar* |
 | tests/share.sh -> tests/handout.sh   |
 +--------------------------------------+
   bucket 2: source only, renamed outright
```

## Terms

| Term | Meaning |
|---|---|
| Old names, new names | The `share` set and the `handout` set |
| Install | Every profile of one user on one machine. Profiles live inside the default profile's folders, so they always move together |
| Config base | `${XDG_CONFIG_HOME:-$HOME/.config}/share` or `.../handout`. A named profile is `<base>/profiles/<name>` |
| Root base | `$HOME/share` or `$HOME/handout`. A named profile is `<base>/profiles/<name>` |
| Compat link | The symlink a migration leaves at each old path, pointing to the new folder |
| Plan file | `${XDG_CONFIG_HOME:-$HOME/.config}/.handout-names/plan.json`. It exists only while a migration is unfinished |

Example profiles in this file are `default`, `work` and `team`.

## 1. Scope: three buckets

### Bucket 1: renamed on the machine, old name still works

| Thing | Old | New | Code that reads it today |
|---|---|---|---|
| Environment | `SHARE_*` | `HANDOUT_*` | `bin/handout`, `install.sh`, `CLI.swift`, the suite |
| Config base | `~/.config/share` | `~/.config/handout` | `profiles_dir`, `config_dir`, `other_cfg`, `alias_own_handoff` |
| Root base | `~/share` | `~/handout` | `root`, `mk_root`, `live_shared`, `alias_own_handoff`; in the app `FinderPath.pub` and `SettingsStore.showServeLog` |
| Keychain, tunnel token | service `share-tunnel:<host>`, `share-tunnel.<profile>:<host>`; account `share` | `handout-tunnel:<host>`, `handout-tunnel.<profile>:<host>`; account `handout` | `token_key`, `token_read`, `token_store`, `token_forget`, `profile_role` |
| Keychain, API token | service `share-api:<host>`, `share-api.<profile>:<host>`; account `share` | `handout-api:<host>`, `handout-api.<profile>:<host>`; account `handout` | `api_token_key`, `api_token_resolve`, `api_token_store`, `api_token_forget`, `token_source`, the member prune loop |
| Keychain probe | `share-migrate-check.<pid>` | `handout-migrate-check.<pid>` | `migrate_keychain_check`; made and deleted in one call, so no fallback |
| macOS login service | `foundation.d.share`, `foundation.d.share.<profile>` | `so.console.handout`, `so.console.handout.<profile>` | `svc_label`, `svc_plist` |
| Linux login service | `foundation.d.share[.<profile>].service` | `so.console.handout[.<profile>].service` | `svc_unit` |
| Command | `share` | `handout` (shipped) | `bin/share` symlink, `install.sh`, `probeCandidates` |

Handout Bar reads no Keychain item and no service file. The `security` tool owns the items, and the app reaches them only through the CLI.

**The `share` command stays.** No deprecation line ships in this wave. When one comes, in a later release, it prints to stderr only, only on a terminal, only on an install with new names, and never for `serve` or `import`. The alias itself cannot be removed: `migrate --to` runs `exec share` on the other machine.

#### Every environment variable

The suffix stays the same: `SHARE_ROOT` becomes `HANDOUT_ROOT`. Both names work for all of these.

| Group | Variables |
|---|---|
| Where an install lives | `HANDOUT_ROOT`, `HANDOUT_CONFIG_DIR`, `HANDOUT_PROFILE`, `HANDOUT_PORT`, `HANDOUT_HOSTNAME`, `HANDOUT_HOSTS`, `HANDOUT_SERVICE_LABEL`, `HANDOUT_BACKEND` |
| Behavior | `HANDOUT_TTL`, `HANDOUT_CLIPBOARD`, `HANDOUT_TUNNEL`, `HANDOUT_LIVE_CHECK`, `HANDOUT_PRUNE_EVERY`, `HANDOUT_SKILL_DIR`, `HANDOUT_STATE_BRIEF`, `HANDOUT_API_TOKEN_OFF`, `HANDOUT_IMPORT_MAX_BYTES` |
| Output contract with the app | `HANDOUT_ERROR_JSON`, `HANDOUT_PROGRESS` |
| Secrets and key ids | `HANDOUT_MINTER_TOKEN`, `HANDOUT_R2_TOKEN`, `HANDOUT_R2_KEY_ID` |
| R2 limits | `HANDOUT_R2_MAX_BYTES`, `HANDOUT_R2_MAX_FILES`, `HANDOUT_R2_WAIT` |
| Waits and retries | `HANDOUT_ACCESS_POLL`, `HANDOUT_ACCESS_POST_POLL`, `HANDOUT_ACCESS_POST_WAIT`, `HANDOUT_ACCESS_WAIT`, `HANDOUT_CF_RETRY_SLEEP`, `HANDOUT_HOST_LOCK_TIMEOUT`, `HANDOUT_JOIN_PROBES`, `HANDOUT_LEASE_WAIT` |
| CLI test seams | `HANDOUT_ACCESS_DRY`, `HANDOUT_ACCESS_DRY_APPS`, `HANDOUT_ACCESS_DRY_DELETE`, `HANDOUT_ACCESS_DRY_ORGS`, `HANDOUT_ACCESS_DRY_POST`, `HANDOUT_ACCESS_DRY_ZONES`, `HANDOUT_HOST_DRY`, `HANDOUT_JOIN_SERVICE`, `HANDOUT_MIGRATE_SSH`, `HANDOUT_OP_PAUSE`, `HANDOUT_PRUNE_DIE_CODE`, `HANDOUT_STATE_FN_WRITE`, `HANDOUT_STATE_NOW`, `HANDOUT_TEST_CODE`, `HANDOUT_TEST_IDS`, `HANDOUT_TEST_MEMBER_IDS`, `HANDOUT_TEST_PORT_BASE` |
| R2 dry seams | `HANDOUT_R2_DRY`, `HANDOUT_R2_DRY_AUTH`, `HANDOUT_R2_DRY_BUCKETDOM`, `HANDOUT_R2_DRY_BUCKETS`, `HANDOUT_R2_DRY_COMMIT_FAIL`, `HANDOUT_R2_DRY_DELETE`, `HANDOUT_R2_DRY_DENY`, `HANDOUT_R2_DRY_DIR`, `HANDOUT_R2_DRY_DOMAINS`, `HANDOUT_R2_DRY_EXPIRES`, `HANDOUT_R2_DRY_FAIL`, `HANDOUT_R2_DRY_FAIL_CODE`, `HANDOUT_R2_DRY_FAIL_TIMES`, `HANDOUT_R2_DRY_HEALTHZ`, `HANDOUT_R2_DRY_LIST`, `HANDOUT_R2_DRY_LIST_EXTRA`, `HANDOUT_R2_DRY_MINTER_GROUPS`, `HANDOUT_R2_DRY_PAUSE`, `HANDOUT_R2_DRY_PUT`, `HANDOUT_R2_DRY_ROLE`, `HANDOUT_R2_DRY_ROUTES`, `HANDOUT_R2_DRY_SUBDOMAIN`, `HANDOUT_R2_DRY_TOKENS_HELD`, `HANDOUT_R2_DRY_VANISH`, `HANDOUT_R2_DRY_WORKER` |
| Installer | `HANDOUT_RAW_URL` |
| Handout Bar | `HANDOUT_BIN`, `HANDOUT_SHOTS_HOME`, `HANDOUT_SHOTS_DROP_FILE`, `HANDOUT_FAKE_DIR`, `HANDOUT_FAKE_DELAY`, `HANDOUT_FAKE_HOLD_AT`, `HANDOUT_FAKE_TICKS`. Also `SHAREBAR_DEBUG_ADD_PATHS` and `SHAREBAR_OP_BIN`, which become `HANDOUTBAR_DEBUG_ADD_PATHS` and `HANDOUTBAR_OP_BIN` |
| Suite and live legs | `HANDOUT_TEST_ONLY`, `HANDOUT_FAKE_QUICK_URL`, `HANDOUT_WORKER_SRC`, `HANDOUT_E2E_ACCESS_EMAIL`, `HANDOUT_E2E_ACCESS_RULE`, `HANDOUT_E2E_ACCESS_SERVICE_TOKEN_ID`, `HANDOUT_E2E_AIR_HOST`, `HANDOUT_E2E_AIR_SSH`, `HANDOUT_E2E_ALIAS_HOST`, `HANDOUT_E2E_HOST`, `HANDOUT_E2E_KC_STORE`, `HANDOUT_E2E_MINI_TARGET`, `HANDOUT_E2E_OTHER_HOST`, `HANDOUT_E2E_R2_BUCKET`, `HANDOUT_E2E_R2_GATED_TOKEN`, `HANDOUT_E2E_R2_HOST`, `HANDOUT_E2E_R2_PUBLISHER_TOKEN`, `HANDOUT_E2E_R2_TOKEN_ADMIN`, `HANDOUT_E2E_TENANT_HOST`, `HANDOUT_E2E_TOK_A`, `HANDOUT_E2E_TOK_B` |

These look like environment variables and are not:

| Name | What it is | What happens |
|---|---|---|
| `SHARE_VERSION` | A constant that `bin/release` rewrites with `sed` | Becomes `HANDOUT_VERSION`, in the same PR as the two `bin/release` lines that match it |
| `SHARE_EXIT_FILE` | A shell variable of `serve`, never exported | Becomes `HANDOUT_EXIT_FILE`; `die_code` still accepts only serve's own path |
| `SHARE_WORKER_JS` | The heredoc tag around the Worker source | Renamed; the tag is not part of the Worker |
| `SHARE_PATH_UNKNOWN` | A row name inside the deployed Worker | **Kept.** A change alters the Worker's SHA and makes every admin redeploy |

`HANDOUT_DEMO_BIN` and `HANDOUT_LEAK_*` already exist. No `SHARE_*` twin exists for them, so nothing collides.

### Bucket 2: source and tests, renamed outright

Nobody outside the repo sees these, so there is no fallback.

| Old | New | Files that must change in the same PR |
|---|---|---|
| `mac/Sources/ShareBar` (33 files) | `mac/Sources/HandoutBar` | `mac/Package.swift`, `mac/build.sh`, `mac/shots.sh`, `mac/icons.sh`, `mac/Tools/make-icons.swift`, the fixture scripts in `mac/Tests/fixtures/`, `docs/FEATURES.md`, `docs/team/OWNERS.md` where it names a path |
| `mac/Sources/ShareBarCore` (46 files) | `mac/Sources/HandoutBarCore` | Every `import ShareBarCore`, `mac/compat-check.sh`, `.github/workflows/ci.yml` and `.github/scripts/ci-changes-test.sh` (both name `CLI.swift` by path) |
| `mac/Tests/ShareBarCoreTests` | `mac/Tests/HandoutBarCoreTests` | `mac/Package.swift`, `mac/compat-check.sh` |
| `ShareBarIdentity`, `ShareBarView`, `ShareBarShots*` launch arguments | `HandoutBar*` | Their callers and the shots scripts |
| `CFBundleExecutable` `ShareBar` | `HandoutBar` | `mac/Info.plist`, `mac/build.sh`, the shots scripts |
| `tests/share.sh` | `tests/handout.sh` | `tests/ci/shards.txt`, `tests/ci/run-shard.sh`, `tests/ci/shard-check.sh`, `tests/ci/shard-check-test.sh`, `tests/members.sh`, `tests/worker.mjs`, `tests/e2e-migrate.sh`, `.github/workflows/ci.yml`, `.github/pull_request_template.md`, `scripts/check.sh`, `AGENTS.md`, `CONTRIBUTING.md`, `docs/team/OWNERS.md`, `docs/FEATURES.md`, `docs/QUALITY.md`, `docs/how-it-works.md`, `docs/team/` guides |

Two details:

- **`mac/compat-check.sh`** builds the core sources of an old tag. After the rename it looks for `HandoutBarCore` in the tag and falls back to `ShareBarCore`.
- **Dated records** (`docs/specs`, `docs/decisions`, `docs/verification` and the rest) keep the old paths.

#### Invariant: the app keeps its identity

`CFBundleIdentifier` stays **`foundation.d.share.bar`**, in `mac/Info.plist` and in the identity constant the app logs with.

| What macOS keys on it | What a changed id would cost the user |
|---|---|
| File permissions (Documents, Desktop, Downloads, drives) | Every prompt again |
| Settings (`UserDefaults` domain) | Every setting lost |
| Open at login (`SMAppService.mainApp`) and notifications | Both off until allowed again |
| The cask's `uninstall quit:` and `zap` lines | Upgrade no longer quits the old app |

- There is no entitlements file, so there is **no Keychain access group** to keep.
- The executable name is not part of the designated requirement, so renaming it is safe. Test MB-03 proves that on a signed build before release.
- The signing identity is out of scope. Decision D6 changes it later, before v1.0, with its own upgrade test. The two must not ship in one release.
- Stored `UserDefaults` keys (`MenuShows`, `RecentLinkCount`, `LegacyMenu` and the rest) do not carry the old name and stay.

### Bucket 3: kept, because something else reads it

| Kept name | Who reads it | What a rename would break |
|---|---|---|
| `share.json` in the bucket | Every CLI and publisher of the tenant | An older CLI sees "objects and no marker" and refuses the bucket |
| `/_share/redeem` | `join` on any version | An invited teammate cannot join |
| `X-Share-Deploy`, `X-Share-Worker`, `X-Share-Gate`, `X-Share-Served`, `X-Share-Tunnel` | The Worker, the CLI, monitors | No `X-Share-Served` means the Worker shows a live member link as offline |
| `share-invite-id:`, `share-invite-key:`, `share-invite-mac:` | The invite hash, key and MAC | A sent invite no longer opens |
| Record `v`, `state` `schema`, `codes_v`, `min_cli`, every refusal code | Older CLIs, the shipped app, scripts | They are contracts. This spec only adds codes |
| Worker `share-<host>`, dataset `share_<host>`, its bindings | `setup --r2`, `hits`, reconcile | A second Worker appears and hit history is lost |
| Tunnel `share-<host>`, member tunnel and VPC Service `share-<host>-<8hex>[-r<n>]` | Member verbs find them by name | `member rm` and `rotate` miss live objects |
| Access app `share <id> <host> <nonce>`, its policy name | `access_delete` checks the name before a delete | Private links can no longer be cleaned up |
| Member token `share <host> <member id>` | Found by name only | `renew` and `rm` lose a live token |
| DNS comments, the token form names, the default bucket `share-<slug>` | People, and tenants already created | Nothing gained |
| `share-import 1`, `__share_empty_arg__`, `exec share`, `export SHARE_IMPORT_MAX_BYTES` | `migrate --to` talking to an older CLI over ssh | The move fails. The wrapper sends both variable names |
| `running` matching `*share*serve*` | Serves started by an old service file | A live serve reads as stopped |

## 2. How a name is resolved

### Rule 1: environment

**A `HANDOUT_X` that is set wins, even when it is empty. Otherwise `SHARE_X` is used.**

| `HANDOUT_PORT` | `SHARE_PORT` | Result |
|---|---|---|
| `9100` | `9200` | `9100` |
| unset | `9200` | `9200` |
| empty | `9200` | the default port, not `9200` |
| unset | unset | the default port |

Empty must win. `handout --profile default start` exports an empty profile to its child. If empty fell through, a `SHARE_PROFILE=work` in the user's shell would make that child serve `work`.

One loop at the top of `bin/handout`, before any other line reads a variable, does it. This ran under bash 3.2.57:

```bash
for v in ${!SHARE_@}; do
  n="HANDOUT_${v#SHARE_}"
  [[ -z ${!n+x} ]] || continue
  case $n in
    HANDOUT_MINTER_TOKEN|HANDOUT_R2_TOKEN|HANDOUT_R2_KEY_ID) printf -v "$n" '%s' "${!v}" ;;   # never exported twice
    *) export "$n=${!v}" ;;
  esac
done
```

After it, the script reads only `HANDOUT_*`. The same loop opens `tests/handout.sh` and the live legs.

**Every place that clears or passes a variable must name both.** Clearing only the new name lets the child import the old one again.

| Place | Rule |
|---|---|
| `profiles_child_env` | Drops the six location overrides under both names: 12 keys |
| `strippedEnvironmentKeys` in `CLI.swift` | The same 12, plus `PROFILE` under both names: 14 keys. A suite check keeps the two lists equal, so both change in one PR |
| The profile export | Exports `HANDOUT_PROFILE` and `SHARE_PROFILE`, both set: a user's `token_cmd` may read the old one |
| `cmd_start` with a minter token from a command | Drops both token names from the child |
| The member prune loop (`export -n`) | Un-exports both R2 token names |
| `cmd_serve` | Exports `HANDOUT_API_TOKEN_OFF=1`; unsets both exit-file names in the prune loop |
| Service files | Carry `CONFIG_DIR`, `ROOT` and `PROFILE` under both names. A downgraded CLI that missed the profile would serve `default` twice |
| Handout Bar to the CLI | Sends `ERROR_JSON`, `PROGRESS`, `CLIPBOARD` and `MINTER_TOKEN` under both names, so a new app works with an older CLI |

### Rule 2: folders

Both folders are resolved by one function, `names_resolve`. No other line may build `$HOME/share`, `$HOME/handout` or a config base.

```text
 start
   |
   v
 CONFIG_DIR and ROOT both set? --yes--> use them. No detection.
   | no                                 (every service file does this)
   v
 plan file exists? ------------yes----> refuse: names_migrating
   | no
   v
 look for an install under each name
   |
   +-- new only ---------> handout names
   +-- old only ---------> share names
   +-- neither ----------> handout names (fresh)
   +-- both, or split ---> refuse: names_mixed
```

What counts as an install:

- **Config:** the base holds `config`, or any `profiles/*/config`.
- **Root:** the base holds `index.tsv`, or any `profiles/*/index.tsv`.
- **A compat link does not count.** An old path that is the same folder as the new one (`-ef`) is not a second install.
- An empty folder, or an unrelated `~/share` or `~/handout`, is not an install. This is why existence alone is not the test.

| # | New config | Old config | New root | Old root | Result |
|---|---|---|---|---|---|
| 1 | no | no | no | no | `handout`: fresh install |
| 2 | no | no | no | yes | `share`: torn down, links kept on disk |
| 3 | no | no | yes | no | `handout`: the same, after a migration |
| 4 | no | no | yes | yes | refuse `names_mixed` |
| 5 | yes | no | any | no, or a compat link | `handout` |
| 6 | yes | no | no | yes | refuse `names_mixed`: split, the links are in the old root |
| 7 | yes | no | yes | yes | `handout`; `status` notes that the old root also holds links |
| 8 | no | yes | no | any | `share`: every install before its migration |
| 9 | no | yes | yes | no | refuse `names_mixed`: split the other way |
| 10 | no | yes | yes | yes | `share`; `status` notes the second root |
| 11 | yes | yes | any | any | refuse `names_mixed` |

When exactly one of `HANDOUT_ROOT` and `HANDOUT_CONFIG_DIR` is set, that one is used, and the other comes from the same table without the overridden side's columns.

When both are set, the config dir says which names the install uses for Keychain stores and for a new service label:

| Config dir | Names |
|---|---|
| In the new base, or in the old base through a compat link | `handout` |
| In the old base, a real folder | `share` |
| Anywhere else | `custom`: a store keeps the Keychain name that already holds an item, and uses the new one if neither does |

#### Both `~/.config/handout` and `~/.config/share` exist

**The CLI refuses. It does not pick one, and it never merges.**

Picking the new folder is the dangerous choice. The old login service has its paths written into its file and keeps serving the old folder. `handout ls` would show no links, and `handout add` would print a link that answers 404.

| While mixed | What happens |
|---|---|
| A running `serve` | Keeps serving. Its service file sets both paths |
| Its hourly prune | Keeps running. `serve` exports both resolved paths to its children, so a background `start` is covered too |
| `add`, `rm`, `ls`, `start`, `state` and the rest | Exit 1 with `names_mixed`. The message shows both folders, the link count in each and which one is serving |
| `profiles --json` | One error row for `default`, a shape the shipped app already shows |
| `migrate --names --dry-run`, `version`, help | Work |
| An emergency `stop` | Works with both paths set; the message prints the exact command |

To fix it, the owner moves one folder aside. The message prints both `mv` commands and runs neither.

#### A checkout at `~/handout`

`git clone` run from the home folder makes exactly `~/handout`. A fresh setup would then keep links inside a checkout, where `git clean` deletes them. `mk_root` refuses a default root that holds `.git`, with `names_target_taken`.

### Rule 3: Keychain

| Action | Rule |
|---|---|
| Read | `handout-*` first, then `share-*`. An item that is not there (exit 44) falls through |
| Exists? (`profile_role`, `token_source`) | Checks both names. Missing one would turn a live origin into role `migrated`, which refuses `start` |
| Store | Writes the name the install uses, then deletes the other. An old token can never win a later read |
| Forget (`teardown`, `leave`, `migrate --to`) | Deletes both. No token outlives a teardown |
| Copy (`migrate --names`) | Value through stdin only, then read back and compared by digest. Nothing is printed |

The order for a tunnel token stays: `token_cmd`, Keychain, mode 600 file. The API token order stays: `api_token_cmd`, Keychain, file, environment. The files sit in the config base and move with it. An install that has not migrated pays for one more `security` lookup per read.

### Rule 4: service label

For each profile, the first match wins:

| # | Condition | Label |
|---|---|---|
| 1 | `HANDOUT_SERVICE_LABEL`, then `SHARE_SERVICE_LABEL` | that value |
| 2 | A `so.console.handout[.<profile>]` file exists | new |
| 3 | A `foundation.d.share[.<profile>]` file exists | old |
| 4 | No file, and the install uses share names | old |
| 5 | Anything else (`handout` or `custom` names) | new |

- A new profile on an install that has not migrated gets the old label. One install, one set of names.
- `svc_installed`, `start`, `stop`, `uninstall`, `status` and `state.service` all use the resolved label.
- If someone put both files there by hand, `start` loads the new one, `stop` and `uninstall` handle both, and `status` says so. Two loaded services would otherwise restart each other's failed `serve` every 30 seconds.
- Services are found by profile name, never by a `foundation.d.share*` pattern. That pattern also matches the app's own id.

### Handout Bar and the CLI agree by asking, not by copying

The app builds `~/share` itself in two places today: `FinderPath.pub` (Quick Look, drag out, show in Finder) and `showServeLog`. A second copy of the rules in Swift would drift.

- `state` gains one key: `paths: {names, root, config_dir}`. `names` is `share`, `handout` or `custom`. Paths under the home folder are written with `~`, because people paste `state` into bug reports.
- `schema` stays 1. The shipped app ignores unknown keys.

| App | CLI | Where the app looks |
|---|---|---|
| New | New | `state.paths.root` |
| New | Older, no `paths` | `~/share`, as today |
| Shipped | New, not migrated | `~/share`: correct |
| Shipped | New, migrated | `~/share`, through the compat link |

The app starts no service itself, so `handout start` decides the label for both. One gap stays as it is today: a custom `XDG_CONFIG_HOME` set only in a shell does not reach an app opened from the Finder.

## 3. The migration command

### `handout migrate --names`, not `handout migrate-names`

| | `migrate --names` (chosen) | `migrate-names` |
|---|---|---|
| Fits today's verbs | `setup --r2` and `teardown --purge` are the same pattern | `migrate-probe`, `migrate-index`, `migrate-tunnel-id` and `migrate-nonce` are hidden verbs for ssh |
| On an older CLI | Prints the usage and exits | Unknown command |
| Risk | Shares a verb with the move to another machine | None |

`migrate --to` deletes a tunnel at the end, so the two never share a path. The dispatcher sends `migrate --names` to its own function before `cmd_migrate` parses anything. `--names` with `--to` is an error. The journal verb is `migrate-names`.

| Command | Does |
|---|---|
| `handout migrate --names --dry-run` | Prints the plan. Changes nothing. Exit 1 if the real run would refuse |
| `handout migrate --names` | Prints the same plan, asks, then runs. Without a terminal it needs `--yes` |
| `handout migrate --names --rollback` | Puts the old names back. Works on an unfinished run, and on a finished one until cleanup |
| `handout migrate --names --cleanup` | Later: removes the compat links, the old Keychain items and the parked service files. Asks first; ends rollback |

It always covers the whole install. `--profile` before it is refused. It makes no Cloudflare API call.

**`--dry-run` takes no lock and writes no file.** It also skips the Keychain round trip, which adds and deletes a probe item.

```text
$ handout migrate --names --dry-run
config   ~/.config/share -> ~/.config/handout
links    ~/share -> ~/handout (12 links, 3 profiles)
keys     3 Keychain items copied, old ones kept
service  default  serving   restarts, down for a few seconds
         work     serving   restarts, down for a few seconds
         team     stopped   stays stopped
nothing was changed; run: handout migrate --names
```

### Preflight: every check comes before the first change

An unfinished run skips this list and goes on from its plan file.

| Check | Result |
|---|---|
| Already on new names, or nothing installed | Exit 0, "nothing to do" |
| Both or split installs | `names_mixed` |
| The new config base or `~/handout` exists and is not empty | `names_target_taken` |
| One of the six location overrides is set, under either name | `names_env_override` |
| A quick-tunnel profile is serving | `names_quick_live`: a restart gives it a new address and kills its links. Run `handout --profile <p> stop` first |
| Another verb is running in any profile (a live journal or lock) | `op_running` |
| An older `handout` or `share` in one of the app's probe paths | `names_old_cli`, with the path to upgrade |
| The Keychain is locked, or there is no login session (ssh) | `names_keychain` |
| `caddy` or `cloudflared` is not on `PATH` while a profile is serving | Refuse |
| `<root>/admin.sock` would pass 103 bytes | Refuse. The new root is 2 bytes longer, and macOS limits socket paths |
| A base is a mount point | Refuse: it cannot be renamed |
| Other files in `~/share`, or old paths inside a config command or a row's source | Listed (config keys by name, never their value). They keep working through the compat link |
| A `foundation.d.share*` file that belongs to no profile | Listed, never touched |

### What happens to each kind of profile

| `profile_role` | Serves here | Keychain items | Service |
|---|---|---|---|
| `origin`, `tenant_origin` | yes | tunnel, API | swapped |
| `member`, machine | yes | tunnel, API | swapped; visitors see the offline page during the restart |
| `member`, cloud | no | API | none |
| `r2_profile` | no | API | none; links never go down |
| `quick` | yes | none | swapped, only when stopped |
| `migrated`, `none` | no | none | none; the folder moves with the rest |

- A profile comes back the way it was: serving through a service, serving in the background, or stopped.
- A profile whose service file names a custom config dir or root keeps those paths. Only its label changes.
- A config with `token_cmd` or `api_token_cmd` has no Keychain item to copy.

### The steps

`op_steps_migrate_names`: `1 plan`, `2 keys`, `3 stop`, `4 config`, `5 links`, `6 service`, `7 verify`, `8 finish`.

```text
 links up                       links down                    links up
 +--------+    +--------+    +--------+    +----------+    +---------+
 | 1 plan |--->| 2 keys |--->| 3 stop |--->| 4 config |--->| 5 links |
 +--------+    +--------+    +--------+    +----------+    +----+----+
                                                                |
                +----------+    +----------+    +-----------+   |
                | 8 finish |<---| 7 verify |<---| 6 service |<--+
                +----------+    +----+-----+    +-----------+
                                     |
 any failure, Ctrl-C or TERM         | fails
 in steps 2 to 7                     v
          |                   +-------------+
          +------------------>|  roll back  |---> old names, links up, exit 1
                              +-------------+
 kill -9 or power loss: the plan file stays; run the same command again
```

| Step | Does | Already done when | Undo |
|---|---|---|---|
| 1 plan | Takes the install lock. Writes `plan.json`: paths, each profile's role and whether it was serving. No secret | The plan file exists: its facts are used, not read again | Delete the plan |
| 2 keys | Copies each item, reads it back, compares digests. Links are still up | The new item has the same digest | Delete the copies |
| 3 stop | Stops every serving profile; waits until its process and ports are gone | Nothing runs | Start what was serving |
| 4 config | Renames the config base, then links the old path to it | The old path is the compat link | Remove the link, rename back |
| 5 links | The same for the root base. A rename, so every file keeps its bytes | The old path is the compat link | Remove the link, rename back |
| 6 service | Per profile: parks the old file, writes the new one, loads it if the profile was serving | The new file exists and the old one is parked | Unload and remove the new file, put the old one back |
| 7 verify | Each profile that was serving runs again, answers on its local port and reports the tunnel ready if it was ready before. Every unexpired link in the plan is still listed | Always runs | Roll back |
| 8 finish | Moves the parked files to `.handout-names/services/`; renames `plan.json` to `done.json` | `done.json` exists | `--rollback` |

What moves, with every `profiles/<name>/` inside it:

| Base | Contents |
|---|---|
| Config | `config`, the mode 600 token files, the Cloudflare login certificate and its zone note, `.health` |
| Root | `index.tsv`, `index.migrated`, `pub/`, `migrated/`, `r2-own`, `access-pending`, `host-pending`, `ops/`, `trash/`, `.serve-exit`, `Caddyfile`, every log |

- **`state` is not a file.** It is computed on each read, so there is nothing to move.
- **The `Caddyfile` holds absolute paths** (the admin socket and the site folders). `serve` writes it again at every start, so step 6 gives it the new paths.

Details that matter:

- **Each profile runs as a child.** One process knows one profile, so the command runs each profile's stop, service and start as a child, as `handout profiles` does. It sets both paths and the label for the child. That is also what lets the child past `names_migrating`, in a migration and in a rollback.
- **Parked, not deleted.** launchd loads only `*.plist` at login, so the old file becomes `<label>.plist.parked` beside the new one. It stays there until step 7 passes, and the two services can never both load. On Linux the old unit is disabled and stays in place.
- **Rename, never copy, and never into a folder.** `mv` onto an existing folder nests inside it, so each rename first checks that the target does not exist.
- **The local check decides, not the internet.** A public probe that fails only warns. An outage somewhere else must not undo a good migration.
- **The op journal moves too.** `$root/ops` is inside the folder being renamed. `migrate-names` keeps its journal in `.handout-names/ops/` instead, through one new variable that `op_begin` and `op_done` read in place of `$root/ops`.

### Crash points

Every other verb refuses with `names_migrating` while the plan file exists, so nothing can write to a half-moved install. `serve` runs, because its service file sets both paths.

| Killed after | On disk | Links | After a reboot | Next `migrate --names` |
|---|---|---|---|---|
| 1 or 2 | Old folders, maybe some new items | up | up, old service | Goes on from step 2 |
| 3 | Old folders | down | up, old service | Stops them again, goes on |
| 4, before its link | New config, old root | down | down: no config at the old path, so `serve` exits | Makes the link, goes on |
| 4 | New config and link, old root | down | up, through the link | Goes on |
| 5, before its link | Both new, one link | down | down: see the guard below | Makes the link, goes on |
| 5 | Both new, both links | down | up, old service through the links | Goes on |
| 6, part way | Some services new, some old | some up | up, except a profile killed between its park and its write | Finishes the rest |
| 7 or 8 | All new | up | up, new service | Verifies, finishes |

**The guard:** today `serve` creates a missing root. After step 5 and before its link, that would make an empty `~/share` in the way of the link. So `serve` exits with `names_migrating` when the plan file exists and its config dir or its root does not, before it creates anything. launchd tries again 30 seconds later.

### Running it again

| State | Result |
|---|---|
| Finished | "already on handout names; nothing to do", exit 0. No restart, no write |
| Unfinished | Goes on from what is on disk |
| Rolled back | Starts over |
| Fresh install | "nothing to do", exit 0 |

### Rollback

`--rollback` undoes the steps in reverse and can be run again if it is interrupted. If a token changed after the migration, the new value is copied back to the old item first. A profile added after the migration gets an old-label service. After `--cleanup` it refuses with `names_no_rollback`.

If `--rollback` itself fails, by hand on macOS. Repeat the service lines for each profile:

```bash
launchctl bootout "gui/$(id -u)/so.console.handout"
mv ~/Library/LaunchAgents/so.console.handout.plist ~/so.console.handout.plist.off
[ -L ~/share ] && unlink ~/share;                 [ -e ~/share ] || mv ~/handout ~/share
[ -L ~/.config/share ] && unlink ~/.config/share; [ -e ~/.config/share ] || mv ~/.config/handout ~/.config/share
# the old file: parked beside the new one, or in ~/.config/.handout-names/services/ after step 8
mv ~/Library/LaunchAgents/foundation.d.share.plist.parked ~/Library/LaunchAgents/foundation.d.share.plist
mv ~/.config/.handout-names ~/.config/.handout-names.off
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/foundation.d.share.plist
```

The old Keychain items are still there until cleanup, or until a token is stored again.

### New refusal codes

`names_mixed`, `names_migrating`, `names_target_taken`, `names_env_override`, `names_quick_live`, `names_old_cli`, `names_keychain`, `names_verify_failed`, `names_no_rollback`. They are additions, so `codes_v` stays 1.

### Live host safety rule

1. No build, test, agent or CI job runs `migrate --names` against a real home folder, login session or Keychain.
2. Tests use a throwaway `HOME` and stubs for `launchctl`, `systemctl` and `security`.
3. No install, upgrade or app launch starts a migration.
4. A live machine is cut over only after the PRs merge **and** Han approves that machine and runs the command.

## 4. Tests: each one fails first

The end-to-end rows set `HOME`, never `HANDOUT_ROOT`. With both paths set, detection is skipped and the test proves nothing. They need stateful stubs: a `launchctl` that remembers loaded labels and a `security` that stores items.

| ID | Case | Passes when | Fails today because |
|---|---|---|---|
| **Suite safety, first** | | | |
| TS-01 | The guards that watch the real machine | `real_jobs` also sees `so.console.handout*`; `real_keychain_share` also sees `handout-*` | They match old names only |
| TS-02 | A developer's shell exports `HANDOUT_ROOT` | The suite clears both prefixes at the start | Nothing clears the new one |
| **Environment** | | | |
| EN-01 | Both names set | `HANDOUT_*` wins, for every name in section 1 | It is ignored |
| EN-02 | Only `SHARE_*` set | Works. Proof: the whole suite runs green on the new CLI before its own variables are renamed | Guard |
| EN-03 | `HANDOUT_PROFILE` empty, `SHARE_PROFILE=work` | The default profile | Reads `work` |
| EN-04 | `profiles --json` with each location override set, under each name | Each row reads its own install | The new names are not dropped |
| EN-05 | A minter token from a command, then `start`; an R2 token, then the member loop | Neither token is in a child's environment, under either name | Guard for the new name |
| EN-06 | No direct read of `SHARE_*` after the loop | A grep finds only the listed exceptions | About 90 names are read |
| **Folders** | | | |
| FR-01 | Fresh `HOME`, setup, add, service install | `~/.config/handout`, `~/handout`, `so.console.handout`, `handout-tunnel:<host>` | All four are old |
| FR-02 | Fresh `HOME` with a checkout at `~/handout` | Refuses, writes nothing in it | No such check |
| LG-01 | A v0.10.0 install with `default` and `work`, serving | Same paths, labels, rows and links; a checksum of both trees is unchanged by `state`, `ls` and `status` | Guard |
| LG-02 | The same, then a new profile `team` | It gets old paths and an old label | Guard |
| LG-03 | The same, then `setup` stores a new token | Written under the old name; an older CLI still reads it | Guard |
| MX-01 to MX-11 | One test per row of the folder table | The result in the table | Only one name is known |
| MX-12 | Both configs exist while a service is serving | `add` exits 1 with `names_mixed`; both trees unchanged; the link still answers; an expired link is still pruned | Writes to the old tree |
| MX-13 | Both paths set: old base, new base, compat link, elsewhere | The names in the custom-path table | Only one name is known |
| **Keychain** | | | |
| KC-01 | Only the old item exists | Found; the role stays `origin` | Guard |
| KC-02 | Both exist with different values | The new one is used; `teardown` deletes both | The new one is ignored |
| KC-03 | Copy | No value in the stub's argv log, in output or in the plan file | No copy exists |
| **Migration** | | | |
| MG-01 | `--dry-run` on default, `work` and `team` | Checksums and modes of the whole `HOME` are the same before and after; no `launchctl` or `security` call that writes | No such flag |
| MG-02 | The full run on default and `work` | Every link answers 200 with the same bytes; only new labels loaded; no old path in any `Caddyfile`; a stopped profile stays stopped; a profile started without a service serves again | No such verb |
| MG-03 | A second run | Exit 0, no restart (same pids), nothing written | No such verb |
| MG-04 | `kill -9` at each of the 8 steps, through `HANDOUT_OP_PAUSE`, and between each rename and its link | The next run ends like MG-02 | No such verb |
| MG-05 | The same kills, then `--rollback` | Both trees match the start; old services loaded; links answer | No such verb |
| MG-06 | Verify fails (a `caddy` that will not start from the new service) | Rolls back by itself, links answer, exit 1 | No such verb |
| MG-07 | Each preflight refusal | Its code, and nothing changed | No such verb |
| MG-08 | A v0.10.0 CLI on a migrated install | `ls`, `add` and `state` work through the compat links | Guard |
| MG-09 | `migrate --to` a machine with an older CLI, and from one | Both moves work | Guard |
| MG-10 | `serve` from the old service between step 4 or 5 and its link | Exits; no new `~/share` or `~/.config/share` | Creates the root |
| MG-11 | `--cleanup`, then `--rollback` | Links, old items and parked files gone; rollback refuses | No such verb |
| **Handout Bar** | | | |
| MB-01 | `swift test --package-path mac` | At least 447 tests, the count at the audit base, all pass from `HandoutBarCoreTests` | No such target |
| MB-02 | The bundle id | `foundation.d.share.bar` in `Info.plist`, the constant and the built app | Guard |
| MB-03 | A signed build before and after, by hand, before release | `codesign -d -r-` prints the same designated requirement; an in-place upgrade asks for no permission and keeps settings and open at login | Guard, live |
| MB-04 | Quick Look, drag out, show log with `state.paths`, and without | The right folder each time | The path is fixed in Swift |
| MB-05 | `mac/compat-check.sh` on the last tag | Exit 0 with the new key, from a tag with the old folder name | Guard |
| **Harness** | | | |
| HR-01 | `bash tests/ci/shard-check.sh`, `bash scripts/check-features-sync.sh`, `bash scripts/check-owners.sh` | Pass with `tests/handout.sh`; no live doc names `tests/share.sh` | Old name |
| HR-02 | The Worker source | Its SHA is the same before and after the wave | Guard |

"Guard" means the row passes today and must keep passing. Its proof is a negative control: break the rule, see red, restore.

### Verification

| Wave | Commands |
|---|---|
| R1a, R1b | `bash scripts/check.sh --suite`, then `bash mac/compat-check.sh <last tag>` |
| R1c | `bash tests/ci/shard-check.sh`, then `bash tests/handout.sh` |
| R2 | `swift test --package-path mac`, `bash mac/compat-check.sh <last tag>`, `bash scripts/check.sh`, MB-03 by hand |

## 5. Build waves

```text
 v0.11 wave 3 merged (it edits bin/handout and tests/)
        |
        v
 R1a  names_resolve, env, Keychain, labels, state.paths
        |
        v
 R1b  migrate --names
        |
        v
 R1c  tests/share.sh -> tests/handout.sh
        |
        v
 R2   ShareBar* -> HandoutBar*, live docs
        |
        v
 release, then the operator gate (Han): live cutover
        |
        v
 close #72 ----> v0.12 Handout Bar UI
```

| Wave | Contents | Files | Done when |
|---|---|---|---|
| R1a | TS-01 and TS-02 first. Then the four rules, `state.paths` and the 14-key strip list | `bin/handout`, `bin/release`, `install.sh`, `mac/Sources/ShareBarCore/CLI.swift`, `tests/` | TS, EN, FR, LG, MX and KC rows pass; EN-02 run recorded; HR-02 |
| R1b | The command, its journal, rollback and cleanup; `docs/setup.md` | `bin/handout`, `tests/` | MG rows pass |
| R1c | The suite rename and its own variables, in one PR. Helpers that run an old binary keep `SHARE_*` | `tests/`, `scripts/check.sh`, `.github/`, `AGENTS.md`, live docs | HR-01; every shard green |
| R2 | Pure moves first, then edits. App reads `state.paths` and sends both variable names | `mac/`, `.github/`, live docs | MB rows pass |
| Operator gate | One live machine, then the rest | none | Below |

R1a to R2 run in order, because they share files. No v0.12 screen work starts before R2 merges: it would edit 79 files that are about to move.

**Live docs that change with the code:** `AGENTS.md` (the kept-names door row) with `docs/team/TEAM-WORKFLOW.md` if a rule ID moves, the `kit.toml` comments, `docs/team/development.md` (the kept-names table), `CONTRIBUTING.md`, `README.md`, `docs/setup.md`, `docs/how-it-works.md`, `docs/SECURITY-TRANSPARENCY.md`, `docs/SYSTEM-DESIGN.md`, `docs/QUALITY.md`, `docs/FEATURES.md`, `docs/team/OWNERS.md`, the skill text in `bin/handout`. Run `repokit init` after `AGENTS.md` changes.

**Doors.** R1a, R1b and R2 change door paths, and R1c and R2 change the harness. Each PR carries `One-way door: kept names. Second yes: ...`, and the harness PRs merge with `--allow-harness-change=<head sha>`. Approving this spec approves the design, not those merges.

**Release number.** "v0.11.5" is the name of this milestone, not a tag. `bin/release` computes the tag from commit subjects, and a `feat` would bump the minor version. The release carries whatever it computes.

### Operator gate: the live cutover

Only Han runs this, one machine at a time, at the machine and not over ssh.

1. Upgrade the CLI and Handout Bar. Check that links still answer: nothing has moved yet.
2. `handout migrate --names --dry-run`. Read the plan. Stop any quick-tunnel profile.
3. `handout migrate --names`.
4. Check: `handout profiles` shows the same states, one link per profile answers from a phone, the app opens a link in Quick Look.
5. Log out and in once. Links answer again.
6. Wrong at any point: `handout migrate --names --rollback`.
7. After two quiet weeks: `handout migrate --names --cleanup`.

#72 closes when step 5 passes on the live machine.

## 6. Risks

| Risk | Answer |
|---|---|
| The CLI and the service read different folders | Rule 2 refuses. MX-12 |
| A restart strands a quick-tunnel address | Preflight refuses. MG-07 |
| A stale token wins after a rotation | A store deletes the other name. KC-02 |
| The compat links stay forever | Harmless. `--cleanup` removes them |
| A script outside the repo uses `~/share` or a `SHARE_*` name | Works until cleanup; variables work with no end date |
| A backup job or sync tool does not follow the symlink | The dry run shows the new paths; `docs/setup.md` says to check backups |
| A user downgrades after migrating | MG-08 covers reads and adds. `service install` on an old CLI would add a second service, so roll back first |

## 7. Out of scope

- Any Cloudflare name, the Worker source and `min_cli`.
- The signing identity (D6), the domain and the trademark search.
- The deprecation line on `share`, and an end date for `SHARE_*`.
- A migrate button in Handout Bar.
- A config key for a custom root.

## 8. Decisions

| # | Decision | Rejected |
|---|---|---|
| 1 | One set of names per install | Resolving each folder, key and label alone: too many ways to disagree |
| 2 | Refuse on mixed state | New folder wins with a warning: live links look gone and new ones answer 404 |
| 3 | A set but empty `HANDOUT_*` wins | Empty falls through: the child of `--profile default` picks the wrong profile |
| 4 | Detect an install by its files | By the folder: `~/share` and `~/handout` are common names |
| 5 | Rename plus a compat link | Copy: twice the disk and two live trees. Rename alone: breaks the shipped app and older CLIs |
| 6 | `migrate --names` | `migrate-names`: sits among the hidden ssh verbs |
| 7 | Migration is always a person's choice | On upgrade: a restart nobody asked for |
| 8 | A failed run rolls itself back | Stop and print the fix: links stay down while someone reads |
| 9 | The app asks the CLI for paths | The same rules again in Swift |
| 10 | Keep the bundle id, rename the executable | A new id: every permission prompt again |

## 9. Open questions

None blocks R1a. The default applies unless Han says otherwise.

| # | Question | Default |
|---|---|---|
| 1 | `~/handout` is also where a checkout often lands. Keep it as the default root? | Yes, with the `.git` refusal |
| 2 | How long before `--cleanup`? | Two weeks per machine |
| 3 | When does `share` start its deprecation line? | The release after the live cutover |
