# CLI and Worker v6: state machines in the code against the design

Date: 2026-12-07. Audited tree: `ac229fe` (`main`, `SHARE_VERSION` 0.10.0 at `bin/handout:45`, `WORKER_VERSION` 6 at `bin/handout:3527`, `WORKER_SHA` `84d2d06b7992` at `bin/handout:3528`).

Readers: the Rev D integrator takes sections 2, 5 and 7. The v0.11 planner takes section 6.

Method: every line of `bin/handout` that holds logic was read, the Worker source inside it included (page CSS, page script, the skill text and the Access dry fixtures were skimmed). Claims were then checked against `docs/SYSTEM-DESIGN.md` Rev C, `docs/research/2026-11-13-implicit-state-machines.md`, SPEC-008 to SPEC-011 and the suite. The serious defects were run in throwaway homes with the suite's own dry seams and stubs. No live profile and no Cloudflare account was touched, so nothing here is proved against the live API.

Cite form: `bin/handout:N` is a line at `ac229fe`. `tests/share.sh:N`, `tests/members.sh:N` and `tests/worker.mjs:N` are the suite (`tests/share.sh` sources `tests/members.sh` and runs `tests/worker.mjs`). "The journal readers" are the three helpers at `bin/handout:3136`, `bin/handout:3156` and `bin/handout:3171`.

## 1. Verdict

| Question | Answer |
|---|---|
| Are the Rev C "not yet built" verbs shipped? | Yes, all six: `pause`, `resume`, `invite`, `rotate`, `renew`, `adopt`. Section 2.1 |
| Does Rev C match the code? | Mostly. All six machines need edits, and 14 prose or data claims are wrong. Sections 2.2 to 2.4 |
| The 19 implicit machines | 8 fixed, 9 partially fixed, 2 still open, 0 superseded as a whole. Section 3 |
| D1 to D9 | 4 fixed, 5 partially fixed. Section 4 |
| Defects found | 2 P0, 14 P1, 26 P2. Section 6 |

The two P0s, both reproduced with real verbs:

1. **One repeated `--host` name takes every link down.** Two adds with the same `--host` write two site blocks for one address. Caddy refuses the file, so every later add prints a link that does not serve, and the next restart serves nothing (B01).
2. **`handout leave` on the default profile moves every other profile's data to the Trash.** The default root `~/share` contains `~/share/profiles/`, and `leave` trashes the whole root (B02).

The pattern behind most P1s: the member registry machine is sound and well tested. The defects sit at its edges, where an older machine meets a newer one: the marker writer, the port default, the journal's rerun line, the `--host` rows, the cloud-mode member.

## 2. Rev C against the code

### 2.1 "Not yet built" caveats

Rev C says the verbs below "were not yet built when this revision was written". Each is now dispatched by `cmd_member` (`bin/handout:7972`) and covered by `tests/members.sh`.

| Verb | Status | Code | Tests |
|---|---|---|---|
| `member pause`, `member resume` | shipped | `mb_pause_resume` `bin/handout:7553` | `tests/members.sh:1186` (section) |
| `member invite` | shipped | `cmd_member_invite` `bin/handout:7643` | same section |
| `member rotate` | shipped | `cmd_member_rotate` `bin/handout:7700` | same section |
| `member renew` | shipped; Rev C has no use case for it | `cmd_member_renew` `bin/handout:7773` | same section |
| `member adopt` | shipped | `cmd_member_adopt` `bin/handout:7917` | `tests/members.sh:1464` (section) |

Rev C also calls the CLI "v0.9 line"; it is 0.10.0. Its deliberate cuts are still cuts: no `member move`, no `teardown --cascade`, no gated member links (`bin/handout:858`), no Worker hit count for member links (`bin/handout:3835`).

### 2.2 The six Rev C state machines

| Machine | Verdict | What Rev D must change |
|---|---|---|
| `sm-profile` (R0 to R7) | drifted | R6 is now a stored flag (`migrated=`, `bin/handout:1389`) and is not terminal: `setup <host>` drops the key (`bin/handout:155`) and `teardown` ends it. R7 comes from `join <host> <code>`, may re-join itself (`bin/handout:8171`), and has two modes, machine and cloud. Cloud mode is stored but no publishing path reads it (B03) |
| `sm-tenant` (T0 to T2) | drifted | T2 is config `members=on` OR marker `members:true` (`bin/handout:214` to `bin/handout:218`). A `setup --r2` rerun on an aliased T2 tenant drops the marker half (B06). `--no-r2` leaves the Worker and its `PASS` binding (B11) |
| `sm-member` | incomplete | Missing: rotate from INVITED and JOINING, invite from JOINING and LEFT, leave from PAUSED, `joining` itself, every intent state and its rerun edge, renew, sync (`member_can`, `bin/handout:6693`) |
| `sm-machine-link` | drifted | Listed-only serving is true (`bin/handout:1610` to `bin/handout:1634`), but live and `--host` rows skip the expiry test at render (B17). POINTER to REAPED has two reapers: `add_sweep` (`bin/handout:1185`) and the reconcile (`bin/handout:4199`). REVOKED ends by expiry too |
| `sm-cloud-link` | matches, one gap | Add the refresh loop (`bin/handout:4761`) and the lost-PUT outcome (`bin/handout:4395`). DELETED needs a person: no unattended job deletes expired cloud bytes (B18) |
| `sm-reconcile` | drifted | Rev C says every install walks the tombstone branch. The origin never reads `t/` (DEC-17, `bin/handout:4200`). Draw two machines: origin (3 outcomes) and member (13 rows, `bin/handout:4260`) |

### 2.3 The 25 `review:` questions

| # | Sheet | Question | Answer in the code |
|---|---|---|---|
| 1 | use-cases | Force a cloud-only publisher through `adopt`? | No. An unregistered publisher keeps working behind `min_cli`, checked by the client only (`r2_min_guard`, `bin/handout:4910`) |
| 2 | use-cases | May an ACTIVE member run `leave --local`? | Yes. No status test; it makes no bucket call and names `member rm` for the admin (`bin/handout:7827`, `bin/handout:7861`) |
| 3 | components | One service and binding per member, with a whole-Worker redeploy per verb? | Shipped so. Cap 20 (`bin/handout:6508`). `add`, `pause`, `resume`, `rotate` and `rm` deploy; `renew` and `adopt` do not; `invite` deploys only when its binding changed (`bin/handout:7692`). An equal delta is skipped (`bin/handout:6983`) |
| 4 | components | Where does the minter token live? | Operator's choice: `SHARE_MINTER_TOKEN` or `minter_token_cmd`; the token itself is never stored (`bin/handout:2602`) |
| 5 | data | Is drift report plus repair enough, given `u/` is publisher-writable? | Routing holds: objects are found by name on the account (`bin/handout:6819`). Two holes by design: a forged `paused` record makes `member sync` pause a member (`bin/handout:7261`), and a forged `mode: cloud` blocks pause and rotate (`bin/handout:7535`) |
| 6 | data | Should the sealed invite carry port and mode? | It does, with `tunnel_id` (`bin/handout:7129` to `bin/handout:7130`) |
| 7 | seq-member-add | Is delete and re-mint safe while an older code is redeemable? | Yes. The old token is dead before the new code exists (`bin/handout:7077` to `bin/handout:7079`), and join checks that its invite hash is still the record's (`bin/handout:8241`) |
| 8 | seq-member-add | Fixed lease expiry or per verb? | Fixed: 900 s from R2 `LastModified`, renewed at each step (`bin/handout:6633`, `bin/handout:6674`) |
| 9 | seq-join | Die after redeem: is `member invite` the right recovery? | Yes for steps 1 to 5 (`bin/handout:8163`). From step 6 a bare `join` resumes. A 404 redeem names `rotate` instead, since someone else may hold the connector token (`bin/handout:8185`) |
| 10 | seq-join | Is a 3x200 probe enough? | Shipped so. A member coming back paused also accepts 503 (`bin/handout:8303`), which does not prove the binding |
| 11 | seq-member-rm | Tombstones swept after 30 days? | Yes, only by `member sync`, only for removed or purged origins (`bin/handout:7300` to `bin/handout:7306`). Nothing runs `sync` on a timer |
| 12 | seq-member-rm | Refuse `rm` while ONLINE? | No, it always proceeds (`bin/handout:6703`) |
| 13 | seq-visit-member | Generic offline page? | Yes (`bin/handout:3621`). `member ls` names who is offline (`bin/handout:7232`) |
| 14 | seq-visit-member | Paused: 503 or 404? | 503 with its own text (`bin/handout:3687`, `bin/handout:3864`). Expiry is tested first, so an expired paused link is 404 |
| 15 | seq-revoke | Alert the admin on a forged tombstone? | No. The owner's log says so (`bin/handout:4280`); the admin hears nothing |
| 16 | seq-revoke | One hour to drop the handle? | Yes: the hourly loop, a `prune`, or an `ls` with an exported token, whichever comes first (`bin/handout:1765`) |
| 17 | sm-profile | R7 its own role, or R5 plus `member_id`? | Its own role, first match in `profile_role` (`bin/handout:205`) |
| 18 | sm-tenant | Check the publishers instead of asking? | Not built. `--members` asks, or takes `--yes` (`bin/handout:8073`) |
| 19 | sm-tenant | Refuse `teardown` while records exist? | Shipped (`t2_refuse`, `bin/handout:7998`). It refuses on config `members=on` alone, so `--no-members` must run first even with no member left |
| 20 | sm-member | LEFT straight to REMOVED? | No. LEFT waits for `member rm`, or returns through `member invite` (`bin/handout:6698`) |
| 21 | sm-member | Store EXPIRED? | No, derived (`bin/handout:7168`) |
| 22 | sm-machine-link | May a row with no expiry stay REVOKED forever? | Yes. Reconcile row 2 does nothing (`bin/handout:4274`); only `rm` or `leave` ends it |
| 23 | sm-machine-link | Does pause stop the expiry clock? | No (`bin/handout:3685` runs before `bin/handout:3687`) |
| 24 | sm-reconcile | Is the own pointer enough proof? | Yes after 10 minutes: the tombstone is deleted and reported (`bin/handout:4277` to `bin/handout:4280`) |
| 25 | sm-reconcile | Can a forged tombstone plus a forged v:1 revoke a live link? | Yes (`bin/handout:4296` to `bin/handout:4303`). The owner sees `revoked` in `ls` and re-adds. Accepted in Rev C's risk list |

### 2.4 Prose and data claims that are wrong today

| # | Rev C says | Code |
|---|---|---|
| 1 | Every deploy body is rebuilt from the registry plus the marker | From the deployed settings, carried forward, plus one verb's delta (`r2_carry_read` `bin/handout:5329`, `mb_deploy` `bin/handout:6972`). `sync --rebind` is the only rebuild, from account services (`bin/handout:7266`) |
| 2 | Admin status flows deploy to record only | `sync` re-pauses the deploy from a `paused` record (`bin/handout:7261`, DEC-75) |
| 3 | Every admin verb takes the lease | Not `member ls`, not the admin's revoke by `rm <id>` (`member_revoke`, `bin/handout:4739`), not `--no-r2` or `teardown`. `setup --r2` takes it only on T2 (`bin/handout:5762`) |
| 4 | Any doubt about a cloud id is 404 | A failed or slow bucket read counts as a miss and passes to the origin (`bin/handout:3754` to `bin/handout:3757`). Specified in SPEC-008 line 361, so fix the sentence, not the code |
| 5 | The lease body is holder and expires | `{v, holder, verb, member, step, taken}`; no expiry field (`bin/handout:6609`) |
| 6 | `u/` has `token_ids`, `token_expires` | One `token: {id, name, expires_on}`, plus `prev_status`, `step`, `step_name`, `tunnel_name`, `token_unreachable_until`, `added`, `by` (`bin/handout:6720` to `bin/handout:6732`) |
| 7 | Tombstone is id, origin, by, LastModified | `{v: 1, id, origin, by, at}` (`bin/handout:4750`) |
| 8 | Config columns | Also `migrated`, `auth`, `token_cmd`, `admin_token_cmd`, `minter_token_cmd`, `ttl`, `r2_key_id`, `token_expires` (`bin/handout:155` to `bin/handout:158`, `bin/handout:8128`) |
| 9 | `join <code>` | `join <host> <code>`; bare `join` resumes (`bin/handout:8157`) |
| 10 | Local locks are `index`, `host`, `add-<id>` | Also `config` (`bin/handout:169`) and `ops` (`bin/handout:3089`) |
| 11 | `member rm` ends after the pointers | It also deletes every `i/` naming the member (`bin/handout:7460` to `bin/handout:7469`) |
| 12 | A joined profile's bundle proves the CLI version and a free port before redeem | Both are checked after redeem, because both sit inside the sealed bundle (`bin/handout:8210` to `bin/handout:8219`) |
| 13 | One `handle /<id>/*` per live row | A snapshot row gets `/<id>` and `/<id>/*` (`bin/handout:1617`). Probe files at the root of `pub/` are also served (`bin/handout:1623`) |
| 14 | Refuse before the first write, in every multi-step setup | Not in member verbs: the Worker version test runs at the deploy step, after the record moved to an intent status (B10) |

Still true and still debt: the origin's hourly prune runs with no token (`bin/handout:1735`, `bin/handout:4141`), `teardown` of an R3 origin leaves the route, Worker and pointers (`bin/handout:6326` to `bin/handout:6368`), `by` is an unauthenticated host name (`bin/handout:3990`).

## 3. The 19 implicit machines

Status is for the CLI and Worker half. Where a row has a Swift half, builder 2B owns it and the status says so.

| # | Machine | Status | Evidence at `ac229fe` | What remains |
|---|---|---|---|---|
| 1 | Serving state, tunnel profile | partially fixed | One classifier, `serve_state` `bin/handout:1697`; `elsewhere` copy `bin/handout:2033`; exit record `bin/handout:119`; `tests/share.sh:4855` | Caddy's death is invisible (B05); `stop` cannot stop a crash loop (B21); a quick-URL timeout records no code (B22) |
| 2 | r2 profile readiness | partially fixed | `worker_down` `bin/handout:1705`; `compat` `bin/handout:3002` | `state` probes `/healthz` but does not keep the pair it saw, so `compat` reads `unknown` until `status` runs (B30) |
| 3 | Role and tier | partially fixed | `profile_role` `bin/handout:190`; `migrated_guard` `bin/handout:223`; migrated reads `not_setup` `bin/handout:1714`; `tests/share.sh:4663` | A cloud-mode member is treated as a machine (B03) |
| 4 | Multi-step verb progress | partially fixed | Journal `bin/handout:3019` to `bin/handout:3180`; steps `bin/handout:3025` to `bin/handout:3032`; die-point loops `tests/share.sh:4503` | The original evidence case (die at the route step, then a cloud add) is still reachable (B09); the rerun line loses `--tenant` (B08); one success clears other evidence (B19) |
| 5 | Local add pipeline | partially fixed | Concurrent journal `bin/handout:933`; `add_sweep` `bin/handout:1185`; `tests/share.sh:5020` | A killed `--host` add leaves its DNS record and ingress rule (B23) |
| 6 | Access pending line | fixed | `pending_state` `bin/handout:2894`; split counts `bin/handout:2082`; `tests/share.sh:4997` | None |
| 7 | Token health | fixed | `token_state` `bin/handout:2952`; a 401 writes the verdict `bin/handout:4172`; `tests/share.sh:5076` | None |
| 8 | Per-row link state | fixed | `link_apply` `bin/handout:4102`; row keys `bin/handout:2102`; `tests/share.sh:4935` | Off-by-one second between readers (B42) |
| 9 | Version and compat skew | partially fixed | `compat_state` `bin/handout:2981`; write guard `bin/handout:4910` | `compat_state` reads a `min_cli` key no code writes, so `cli_below_min` never shows in `state` (B30) |
| 10 | Worker per-request decision | fixed | Pure `route` `bin/handout:3654` and `decide` `bin/handout:3672`; rows `bin/handout:3615`; one 404 body `bin/handout:3620`; rows asserted at `tests/worker.mjs:591` | None |
| 11 | Handout Bar UI machine | partially fixed | CLI half done: JSON error line `bin/handout:126`, stable codes `bin/handout:52` | Swift half: 2B |
| 12 | Publish eligibility | partially fixed | CLI gives `role`, `token`, `compat`, `member` `bin/handout:2085`; a paused or removed member is refused before any write `bin/handout:8312` | The CLI accepts a machine add on a cloud member (B03). Swift half: 2B |
| 13 | Local locks | still open | `lock_take` `bin/handout:393` unchanged: holder pid only, no start time, not in `state` | B24 |
| 14 | Quick URL lifecycle | still open | `bin/handout:1774` to `bin/handout:1792`; no phase of its own (accepted as "later", G12) | B22 |
| 15 | Member status | fixed | `member_can` `bin/handout:6693`, the only gate of `reg_status` `bin/handout:6763`; all tuples listed by `bin/handout:8577`; `tests/members.sh:403` | One sync gap (B29) |
| 16 | Lease and intent | fixed | Lease body `bin/handout:6609`; display `bin/handout:6639`; step in the record `bin/handout:6785`; `tests/members.sh:258` | Local clock judges its age (B31) |
| 17 | Invite | fixed | One code per answer `bin/handout:8183` to `bin/handout:8188`; claim then delete `bin/handout:3780` to `bin/handout:3786`; `tests/members.sh:521` | None |
| 18 | Join progress | fixed | Resumes from the journal step, never from files `bin/handout:8160` to `bin/handout:8167`; `tests/members.sh:617` | The port refusal spends the code (B07) |
| 19 | Config as a state store | partially fixed | `config_put` `bin/handout:159`, four owned sets `bin/handout:155`; `tests/share.sh:4712` | `host_zone` still appends with `>>` (B27). The same whitelist bug lives on in the marker writer (B06) |

## 4. Findings D1 to D9

| # | Decision | Status | Evidence | Gap |
|---|---|---|---|---|
| D1 | One role function | partially fixed | `bin/handout:190` | Publishing sites still branch on `r2on` and `backend`, and none reads `member_mode`. B03 is the cost |
| D2 | Serving state with a reason | partially fixed | `bin/handout:1697`; codes `bin/handout:72` to `bin/handout:82` | `serving` does not test Caddy (B05). A tenant origin never probes its Worker (B30) |
| D3 | Step journal | partially fixed | `bin/handout:3071`, `bin/handout:3107`, `bin/handout:3121` | B08, B09, B19 |
| D4 | Per-row link state | fixed | `bin/handout:4102` to `bin/handout:4137` | Gained `offline`, which the note did not plan |
| D5 | Token and compat objects | partially fixed | `bin/handout:2952`, `bin/handout:2981` | Token done. Compat: B30 |
| D6 | Access pending states | fixed | `bin/handout:2894`, `bin/handout:2902` | None |
| D7 | Named Worker rows, one 404 body | fixed | `bin/handout:3615` to `bin/handout:3637` | None |
| D8 | Member table, lease, invite | fixed | `bin/handout:6693`, `bin/handout:6606`, `bin/handout:8183` | SPEC-009 widened it: rotate also runs from `invited` and `joining` (DEC-76), so the note's own from-set is out of date |
| D9 | Config writer that keeps what it does not own | partially fixed | `bin/handout:159`; tier from config OR marker `bin/handout:212` to `bin/handout:219` | B27, and B06 for the marker |

Cross-cutting X1 to X5: X1 (schema 1, additive, `codes_v` 1) holds at `bin/handout:2086` and `bin/handout:51`. X2 holds for guarded refusals (`die_code`, `bin/handout:124`); plain `die` (`bin/handout:47`) is still common. X3 is B08 to B19. X4 is tested at `tests/share.sh:4845`. X5 is `state-fn` (`bin/handout:8526`).

## 5. Verb contracts

The dispatch table is `bin/handout:8587` to `bin/handout:8633`. Three names in the audit brief are not verbs: `open` and `url` do not exist (both print the help and exit 1), and `reconcile` is an internal pass run by `prune`, `ls` and the hourly loop. Use `ls` or `state` for a link, and the Handout Bar for open.

Two read verbs write: `ls` runs `cmd_prune listing` first (`bin/handout:8602`), and `status` runs `cmd_prune quiet` (`bin/handout:2018`). Only `state` is read-only (`bin/handout:2064`).

### 5.1 Profile and serving verbs

| Verb | From, to | Guards and refusals | Writes, in order | Cite |
|---|---|---|---|---|
| `setup <host>` | R0, R2, R3 or R6 to R2 or R3 | Member refused; another host while gated rows exist refused; host or tunnel name of another profile refused; a foreign DNS record needs `--force`; `op_running` | tunnel, whole ingress PUT, CNAME, Keychain token, config (drops `migrated`), service, live check | `bin/handout:6081` |
| `setup --quick` | R0 to R1 | `quick_has_named_tunnel` | config `mode=quick`, service | `bin/handout:2274` |
| `setup --r2` | T0 to T1; T1 or T2 rerun | origin only; private bucket; marker names this host; no foreign route; no Worker downgrade; `admin_token_scope` on T2 | 16 journaled steps: bucket, marker, deploy, v:2 pointers, config (11), marker aliases (12), route (13), alias domain, probe | `bin/handout:5604` |
| `setup --no-r2` | T1 to T0 | `members_present`; refused while an alias is set | route deleted, four config keys dropped. Bucket, records, Worker and `PASS` stay (B11) | `bin/handout:5875` |
| `setup --r2 --members`, `--no-members` | T1 to T2 and back | `worker_mismatch`, `admin_token_scope`, every local row has its pointer, a yes; back: `members_present` | lease, deploy `MEMBERS` and `PAUSED`, marker `members` and `min_cli` (If-Match), config `members=on`, lease release | `bin/handout:8027` |
| `setup --backend r2` | R0 to R5 | Worker settings 200 or 404: admin path; 401 or 403: publisher path, which writes local config only | bucket, marker, Worker, custom domain, config | `bin/handout:5905` |
| `serve` | stopped to serving | `profile_migrated`, `not_in_hosts`, `already_serving`, `no_tunnel_token`, `port_busy`, `metrics_port_busy` | `.serve-exit` on a die, Caddyfile, `serve.pid`, `quick.url` | `bin/handout:1727` |
| `start`, `stop` | to serving, to stopped | `server_not_started` after 10 s; `stop` acts only when a live serve pid exists (B21) | `stop` writes `.serve-exit` code `stopped` | `bin/handout:1952`, `bin/handout:2002` |
| `status`, `state` | none | `state` never dies on the bucket: the error lands in `cloud_error` | `status` prunes local rows | `bin/handout:2016`, `bin/handout:2064` |
| `migrate --to T` | R2 to R6 | T2, R2 on, quick, member and any `--host` row refused; the target must pass its probe | 7 journaled steps: copy, switch (DNS moves here), verify, retire, dns, tunnel, token | `bin/handout:1416` |
| `teardown` | R1, R2, R3 or R6 to R0 | member refused; `members_present`; gated rows need a token | apps, service, DNS, host rows, tunnel, tokens, config to the Trash | `bin/handout:6263` |

### 5.2 Link verbs

| Verb | Guards and refusals | Writes, in order | Cite |
|---|---|---|---|
| `add` (machine) | `profile_migrated`; member: no `--access`, no `--host`, record status must allow it; a token when R2 is on | stage, journal, `m/<id>` (v:2 or v:3, If-None-Match), bytes into `pub/`, Access app, DNS and ingress, gate, row, Caddy reload | `bin/handout:839` |
| `add --cloud` | `op_interrupted`; R2 on; snapshot only; gated needs the Worker's Access team | `o/<id>.<nonce>/`, Access app and gate, `m/<id>` v:1 (If-None-Match), `r2-own` | `bin/handout:4343` |
| `ls` | none | expired rows, plus the bucket pass with an exported token | `bin/handout:986` |
| `refresh` (machine, cloud) | row or own `r2-own` line; source exists | machine: swap in `pub/`. Cloud: new prefix, record swap (If-Match), old prefix deleted | `bin/handout:1040`, `bin/handout:4761` |
| `rm` (machine) | `--host` and gated rows need a credential | pending line, DNS and ingress, bytes to the Trash, row, reload, pointer, app | `bin/handout:1062` |
| `rm` (cloud) | any publisher; gated needs Apps Edit | DELETE `m/<id>`, proof GET 404, objects, app | `bin/handout:4690` |
| `rm` (another member's link) | `revoke_needs_admin` | `t/<id>` (If-None-Match, 412 counts as done), DELETE `m/<id>`, proof GET 404. No lease | `bin/handout:4739` |
| `prune` | none | Access sweep, dead adds, expired rows; with a token the bucket pass, reconcile and orphan sweep | `bin/handout:1106` |

### 5.3 Member verbs

Every admin verb first runs `member_context` (`bin/handout:6522`): `member_no_tenant`, `admin_token_missing`, `admin_token_not_admin`, `members_off`, `cli_below_min` (not for `ls`, `rm`, `purge`), `admin_token_scope`, then the minter codes when it needs one. Under the lease: `lease_held`, `lease_lost`, `record_invalid`, `member_changed`, `member_busy`, `member_not_allowed`, `worker_mismatch`.

| Verb | From | Intent | To | Extra refusals | Cloudflare and bucket writes between intent and rest | Cite |
|---|---|---|---|---|---|---|
| `member add` | none, adding, invited | adding | invited | `member_name_bad`, `member_name_taken`, `member_cap`, `token_limit`, `invite_ttl_bad` | token deleted and re-minted, tunnel, VPC Service, deploy `M_<8hex>`, invite hash, `i/<h>` | `bin/handout:7032` |
| `member pause` | active | pausing | paused | `member_cloud` | deploy: suffix into `PAUSED` | `bin/handout:7553` |
| `member resume` | paused | resuming | active | `member_cloud` | deploy: suffix out of `PAUSED` | `bin/handout:7553` |
| `member invite` | invited, joining, left | inviting | invited | `invite_ttl_bad` | token replaced, connections dropped, service port, deploy if rebound, every old `i/` deleted, new `i/` | `bin/handout:7643` |
| `member rotate` | active, paused, invited, joining | rotating | invited, `prev_status` kept | `member_cloud` | new tunnel and service `-r<n>`, deploy rebinds, old ones deleted, token replaced, new `i/` | `bin/handout:7700` |
| `member renew` | invited, active, paused | renewing | where it began | `token_unreachable` | token `expires_on` moved in place | `bin/handout:7773` |
| `member adopt` | none | none | active (cloud) | `adopt_token_scope`, `member_name_taken` | token renamed, record created | `bin/handout:7917` |
| `member rm` | all but removed | removing | removed | `member_unknown` | deploy without the binding, services, connections, tunnels, token, tombstones, invites | `bin/handout:7365` |
| `member purge` | removed | none | record deleted | `member_not_allowed` | id into `u/purged.json` first | `bin/handout:7477` |
| `member sync` | active, pausing, resuming, paused | none | see 7.4 | none | one deploy at most; expired `i/` and old `t/` swept | `bin/handout:7246` |
| `join` | invited | joining | `prev_status`, else active | `invite_*`, `member_needs_keychain`, `profile_not_empty`, `port_busy`, `cli_below_min`, `member_changed` | redeem, two Keychain items, config, record, service, probe link | `bin/handout:8157` |
| `leave` | active, paused | none | left | not a member | service removed, own pointers deleted with a proof GET, record, keys, root and config to the Trash | `bin/handout:7812` |

### 5.4 Wire and on-disk invariants

Every row is a one-way door: an older CLI or a deployed Worker reads it.

| Object | Shape | Cite |
|---|---|---|
| `share.json` | `{v: 1, host, aliases?, members?, min_cli?}` | `bin/handout:5749`, `bin/handout:8106` |
| `m/<id>` v:1 (cloud) | `{v, id, name, src, added, expires, opts, prefix, by, type, aud?, origin?}`, never a `storage` key | `bin/handout:4383` |
| `m/<id>` v:2 (origin pointer) | `{v, id, storage: "machine", name, by, added, expires, opts, type, own_host?}` | `bin/handout:4166` |
| `m/<id>` v:3 (member pointer) | v:2 without `own_host`, plus `origin`; opts only `noindex` and `live` | `bin/handout:4159` |
| `i/<sha256("share-invite-id:" + code)>` | `{v: 1, member_id, expires, sealed, mac}`; claimed form `{v, member_id, expires, claimed}` | `bin/handout:7133`, `bin/handout:3782` |
| Sealed bundle | AES-256-CBC, PBKDF2 200,000 rounds, key `share-invite-key:<code>`; HMAC key from `share-invite-mac:<code>` | `bin/handout:6956` to `bin/handout:6961` |
| `state` | `schema: 1`, keys only added; `codes_v: 1` | `bin/handout:2086`, `bin/handout:51` |
| Worker bindings | `BUCKET`, `HITS`, `HOST`, `TEAM`, `VERSION`, `SHA`, `PASS`, `ALIASES`, `MEMBERS`, `PAUSED`, `DEPLOY`, `M_<8hex>`, secret `SALT`. No KV | `bin/handout:5316` to `bin/handout:5326` |
| `X-Share-*` headers | `Worker`, `Gate`, `Deploy`, `Tunnel` on `/healthz` only; `Served` from Caddy: the Worker removes it, except on a passed 101; a T0 or quick visitor sees it | `bin/handout:3845` to `bin/handout:3856`, `bin/handout:3742` |
| `min_cli` | Checked by the client before its first PUT or DELETE. An unreadable marker refuses nothing | `bin/handout:4910` to `bin/handout:4920` |

## 6. Defects

Evidence column: **ran** = reproduced with real verbs in a throwaway home (dry Cloudflare seam or stubs); **ran, built state** = the same, but a fixture set up the starting state by hand; **ran, patched** = one line of a copied script changed to open the window; **read** = by inspection only.

P0: links or data lost from a normal command. P1: a wrong result, a dead end or a link that outlives its limit, reachable by normal use. P2: rare, small or cosmetic.

### 6.1 P0

| # | Defect | Reproduction | Evidence | Fix |
|---|---|---|---|---|
| B01 | **A second add with the same `--host` breaks serving for the whole profile.** `host_check` never reads the index (`bin/handout:2319`) and `host_add` accepts a DNS record that already points at this tunnel (`bin/handout:2389`). `write_caddyfile` then emits two blocks for one address (`bin/handout:1642`) and a failed reload is ignored (`bin/handout:968`) | `add --host demo.example.test f`, then the same host with `g`. Caddy: `ambiguous site definition`. A later plain `add` prints a link that is not served. After `stop` and `start` nothing serves. Recovery: `rm` one row, which also deletes the shared CNAME and ingress rule (`bin/handout:2445`) | ran | Refuse a host any row holds, in `host_check` and again under the index lock. Render to a temp file and run `caddy validate` before the move, so one bad row can never replace a good Caddyfile. Make `add` exit non-zero when the reload failed |
| B02 | **`leave` on the default profile trashes every named profile's root.** The default root is `~/share` and named roots sit inside it (`bin/handout:229`); step 4 trashes `$root` whole (`bin/handout:7858`). The line the admin sends joins the default profile (`bin/handout:7120`). The suite never puts a second profile beside the member (`tests/members.sh:1138`) | Join on the default profile, set up `--profile work`, run `handout leave`: `work/index.tsv` and its `pub/` are in the Trash and its links are dead | ran, built state (second profile) | Trash the member's own entries (`index.tsv`, `pub`, `ops`, logs, dotfiles), never `$root` itself on the default profile. Test with a sibling profile |

### 6.2 P1

| # | Defect | Reproduction | Evidence | Fix |
|---|---|---|---|---|
| B03 | **A cloud member's plain `add` prints a link that is always 404.** `role=member` forces `storage=local` (`bin/handout:860`) and nothing reads `member_mode` there; the v:3 pointer has no binding (`bin/handout:3689`) | `member add bo --cloud`, join, `add f.txt`: the Worker answers 404. `state` also offers serving for a machine with no tunnel | ran | For `member_mode=cloud`: default to cloud, refuse `--local` and ports, and classify serving as an r2 profile does |
| B04 | **An expired `--host` link stays public when the profile has a login cert and no API token.** `prune` calls `cmd_rm`, which runs `host_rm` before it drops the row (`bin/handout:1082`); the cert cannot edit DNS, so it dies (`bin/handout:2437`) and the loop goes on (`bin/handout:1141`). The host block has no expiry test (`bin/handout:1637`). The suite asserts the same stop for an edited ingress (`tests/share.sh:719`) | One expired host row, a cert file, a 403 on the DNS DELETE: the row stays and Caddy serves the bytes | ran, built state | On prune: trash the bytes and drop the row first, then DNS and ingress, with a pending line when they fail (the Access app rule) |
| B05 | **Caddy can die while `state` says serving and ready.** `serve` waits on cloudflared only (`bin/handout:1810`) and `serve_ready` asks only cloudflared (`bin/handout:1684`). `serve` never exits, so launchd never restarts it | Start with a stub cloudflared, wait 4 s, kill Caddy: `ready: true`, "links are live", nothing on the port | ran | Poll both children and exit when either dies, so the service restarts. Add Caddy's `/healthz` to `serve_ready` |
| B06 | **`setup --r2` on a T2 tenant with an alias drops `members:true` and `min_cli` from the marker.** Step 12 writes a fixed three-key object (`bin/handout:5825`). This rerun is what `worker_mismatch` tells the admin to run after an upgrade (`bin/handout:101`) | `setup --r2 --alias`, `--members`, upgrade, `setup --r2`: the marker keeps only `v`, `host`, `aliases`, and every member verb dies `members_off`. Repair: `setup --members` again | ran, built state (alias and marker) | Merge into the marker that was read (`jq '. + {host, aliases}'`). Adds no key, so no format change |
| B07 | **Joining into a named profile with the default port always fails, after the code is spent.** `member add` defaults to 8787 (`bin/handout:7033`); `other_cfg` claims 8787 for the default profile even when it has no config (`bin/handout:2186`); the test runs after redeem (`bin/handout:8215`). `profile_not_empty` sends people down this path (`bin/handout:8173`) | `member add an`, then `--profile team join <host> <code>`: `port_busy`, no invite left | ran, patched (`listening` forced false, so only the claim refused) | Let an unconfigured default profile claim nothing in `join`, and give `member add` a default outside the local range. Letting join pick a port changes the record: door |
| B08 | **The journal's rerun line loses `--tenant`.** `cmd_member` strips the flag (`bin/handout:7976`) before each verb saves its argv (`bin/handout:7054`, `bin/handout:7382`, `bin/handout:7523`). Pasted on a machine whose own profile is another tenant, `member rm ana` acts on the wrong tenant | Kill `member add zz --cloud --tenant <host>` at step 3: `state.ops[0].rerun` is `handout member add zz --cloud` | ran | Append `--tenant "$host_name"` in the member verbs' `op_begin` calls whenever the flag was given |
| B09 | **A cloud add works while `setup --r2` is dead at its route step.** `op_interrupted_guard` refuses steps 11 and 12 only (`bin/handout:3151`). `op_step 13` is written before the route POST (`bin/handout:5835`), so 13 means "not attached yet". This follows the spec: DEC-37 and the note "13 and later are a finished tenant" are the wrong premise, and `tests/share.sh:4565` asserts it | Kill `setup --r2` at step 13, then `add --cloud f`: a URL prints, no route exists | ran | Refuse 11 through 13. Amend DEC-37 and JN-16 |
| B10 | **Member verbs write the intent status before they test the Worker version.** The test sits in `mb_deploy` (`bin/handout:6978`), after `pausing` or `removing` is recorded (`bin/handout:7561`, `bin/handout:7389`). After an upgrade that bumps the Worker, an urgent `member rm` stops half way until someone reruns `setup --r2` on the origin machine | Deployed `VERSION` 5: `member pause an` dies `worker_mismatch`, the record reads `pausing`, links still serve and the member's adds are refused | ran, built state | Test the pair in `member_context`. For `rm` and `pause`, carry the deployed script instead of refusing |
| B11 | **After `--no-r2`, the Worker and bucket can never be purged.** `--no-r2` removes the route and config only (`bin/handout:5891` to `bin/handout:5902`). `PASS=1` stays, and `--purge` (`bin/handout:6428`) and `setup --backend r2` (`bin/handout:5955`) both refuse on it; the purge refusal tells the user to run `--no-r2` | `setup --no-r2`, then `teardown --yes --purge` from an r2 profile on that host: refused, naming `--no-r2` | ran, built state (r2 profile config) | Decide "tenant" by the route, not by `PASS`, or redeploy without `PASS` in `--no-r2`. Purge is a door (data deletion) |
| B12 | **`leave` never finishes on a Mac with no `trash` command** (an older macOS without one, and none from Homebrew). `to_trash "$root"` moves the root into itself (`bin/handout:380`) after the keys are gone and the journal is closed (`bin/handout:7856` to `bin/handout:7857`) | `leave`: `mv: Invalid argument`; the record reads `left`, the config stays `role=member`. `leave` and `leave --local` then fail every time | ran, patched (`trash` lookup) | Fix with B02. Close the journal last |
| B13 | **A `migrate` rerun dies on a file name with regex characters.** "Already copied" is a `grep -qE` with the raw name (`bin/handout:1498`), so `plan (v2).txt` never matches and the target refuses the second import (`bin/handout:1279`) | First run dies at the switch, rerun: `import: <id> is already here` | ran | Compare the three fields exactly with `awk`, values through the environment |
| B14 | **A `setup <host>` rerun drops every `--host` ingress rule.** Step 3 PUTs a fixed two-rule ingress (`bin/handout:6207` to `bin/handout:6208`). Rows and CNAMEs stay, so those links answer 404. Two messages recommend the rerun: `no_tunnel_token` (`bin/handout:54`) and the edited-ingress refusal (`bin/handout:2371`) | `add --host`, then `setup <host>` again | read | Build the ingress from the host rows in the index, between rule 0 and the catch-all |
| B15 | **A conditional PUT is retried after a 5xx.** `r2_call` retries any method (`bin/handout:4942` to `bin/handout:4947`). If the first PUT landed, the retry answers 412. `add --cloud` then says "another publisher took id ...; nothing was published" (`bin/handout:4394`) while its own link is live; `reg_status` can report `member_not_allowed` for a write that worked (`bin/handout:6790`) | Needs R2 to commit and then answer 5xx. The dry seam returns before the retry loop | read | On a 412 that follows a retry, GET the key and compare it with the body sent |
| B16 | **`migrate` copies expired rows and then fails its own check.** The row loop has no expiry filter (`bin/handout:1453` to `bin/handout:1457`); the target's `serve` prunes the row, and verify wants 200 for every moved link (`bin/handout:1565`), after DNS moved | A row past its expiry and not yet pruned (up to an hour, longer while stopped). Recovery: `prune`, then rerun | read | Run `cmd_prune quiet` before the split, and skip rows that expire during the run |

### 6.3 P2

| # | Defect | Cite | Evidence | Fix |
|---|---|---|---|---|
| B17 | Live and `--host` rows have no expiry test at render; on T0 a snapshot also serves past its expiry until the next prune (up to 1 h) | `bin/handout:1614`, `bin/handout:1637` | read | One expiry test for every row; prune at the next expiry, not hourly |
| B18 | No unattended job deletes expired cloud records, their bytes or orphan uploads. The Worker answers 404, but the bytes stay until a person runs `ls` or `prune` | `bin/handout:4141`, `bin/handout:4666`, `bin/handout:4687` | read | Let the origin loop use its stored publisher token for bucket calls, as a member's does |
| B19 | Any journaled success deletes every dead journal (DEC-33, by design), so a plain `setup <host>` clears a dead `setup --r2` and lifts its guard. `op_begin` also reports and deletes a dead run of the same verb for another member | `bin/handout:3127`, `bin/handout:3090` | ran (hidden `op-run`); real trigger `tests/share.sh:4616` | Keep a dead `setup-r2` until `setup --r2` or `--no-r2` succeeds. Key member journals by member id |
| B20 | Two `serve` runs can both pass the port check before either binds; `stop` then ends one and leaves the other with no pidfile | `bin/handout:1753` to `bin/handout:1757`, `bin/handout:1772` | 0 of 15 natural runs; ran, patched (0.4 s delay) | Hold a `serve` lock from check to bind; remove the pidfile only when it names this pid |
| B21 | `stop` on a crash-looping service prints "not serving" and never unloads the job | `bin/handout:2004` | ran, built state | Unload when a service is installed, running or not |
| B22 | Quick mode: no URL after 30 s is a plain `die` with no exit code, and `start` gives up after 10 s while serve still waits | `bin/handout:1791`, `bin/handout:1970` | read | Add a code; wait 35 s in quick mode |
| B23 | `kill -9` on a `--host` add after its ingress PUT leaves the rule and CNAME with no row; `add_sweep` ignores hosts; a retry appends the rule again | `bin/handout:949`, `bin/handout:1185`, `bin/handout:2397` | read | Put the fqdn in the journal, let `add_sweep` run `host_rm`, dedupe on append |
| B24 | A lock left by a crash blocks for 60 s and dies while any live process has that pid (likely after a reboot). Breaking a stale lock also has a three-process window | `bin/handout:399` to `bin/handout:401` | ran, built state (64 s, then died); window: read | Store pid and start time; use `owner_live` |
| B25 | `r2-own` is read, changed and replaced with no lock, so parallel cloud adds lose lines and `refresh` then says "added from another install" | `bin/handout:4870` to `bin/handout:4883` | ran: 20 parallel puts kept 8 | Take a lock |
| B26 | A cloud `refresh` that dies after the record swap never updates `r2-own`, so no later refresh works | `bin/handout:4790` to `bin/handout:4798` | read | Write the new line before the swap and accept either prefix |
| B27 | `host_zone` appends `zone=` with no lock and outside `config_put` | `bin/handout:2315` | read | `config_put zone "zone=$zone_name"` |
| B28 | `start` prints "serving in the background (pid )" when Caddy fails in its first second | `bin/handout:1921`, `bin/handout:1973` | ran (with B01, `SHARE_TUNNEL=0`) | `wait_running` also asks Caddy's `/healthz` |
| B29 | `member sync` has no branch for `resuming` with the deploy already unpaused; it stays `resuming`, and that member's adds are refused | `bin/handout:7258` to `bin/handout:7260`, `bin/handout:8322` | ran, built state | Add `resuming`, bound and not paused, to `active` |
| B30 | `compat`: no writer for the `min_cli` key it reads, so `cli_below_min` never shows; `state` drops the pair it just probed; a tenant origin never probes its Worker after setup | `bin/handout:2986`, `bin/handout:1704`, `bin/handout:2016` | read (every `health_put` call listed) | Write `min_cli` in `r2_min_set`; probe `/healthz` in a tenant origin's `status` |
| B31 | Lease age compares R2's clock with the local one, so a clock 15 minutes fast takes over a live lease. A body that does not parse is stale at once, though the comment says "by its age alone" | `bin/handout:6633`, `bin/handout:6628` | read | Use the `Date` header of the same answer; fix the comment |
| B32 | `join` tests the invite port, not the metrics port beside it | `bin/handout:8215` | read | Test both, before redeem where possible |
| B33 | A link added during `migrate` is not copied, and the service then goes away | `bin/handout:1457`, `bin/handout:1377` | read | Take an add-blocking lock, or re-read the rows before the switch |
| B34 | Each `migrate` leaves a `_migrate-probe-*.txt` on the target, served forever | `bin/handout:1360` to `bin/handout:1365` | read | Delete it after verify |
| B35 | `refresh` swaps with two renames (a short 404; a kill between them leaves a row with no bytes); nothing sweeps old `.stage.*` trees | `bin/handout:803` to `bin/handout:805`, `bin/handout:786` | read | Restore `.old` at the next prune; sweep stages over a day old |
| B36 | `--no-r2` turns every cloud link dark with no count and no question | `bin/handout:5891` | read | Count the v:1 records; ask, or take `--yes` |
| B37 | `member rm` needs the minter before it cuts routing, so a lost minter blocks a removal; `pause` does not need it | `bin/handout:7375` | read | Cut routing first; report the token as unreachable |
| B38 | `teardown` of a T2 origin with no admin token (open in SPEC-009's review) now also reads `u/`, so a forger must clear the records too. Narrower, not closed | `bin/handout:8013` to `bin/handout:8023` | read | Require the admin token on an R3 origin |
| B39 | `refresh` of a revoked row says "refreshed" though nothing serves it | `bin/handout:1040` | read | Refuse, naming who revoked it |
| B40 | With no Cloudflare credential, `prune` of a `--host` row drops the row and leaves its DNS record and rule with nothing tracking them | `bin/handout:2422` to `bin/handout:2425` | read | The same pending line as B04 |
| B41 | The origin's hourly log says "no publisher token (api-token)" even when one is stored: the loop is not allowed to read it | `bin/handout:1120`, `bin/handout:4141` | read | Say the loop does not use it, or do B18 |
| B42 | Expiry at the exact second differs: the Worker and prune use "past", `link_state` and Caddy use "at or past" | `bin/handout:3678`, `bin/handout:1139`, `bin/handout:4130`, `bin/handout:1616` | read | Use "at or past" everywhere; the Worker half waits for the next version bump |

Checked and not a defect at this commit:
- The two-link `teardown --purge` failure from SPEC-010's review did not reproduce in the dry seam: both links, the Worker and the bucket went in one run.
- The Worker's pass-through on a failed bucket read is specified (SPEC-008 line 361). Only Rev C's sentence is wrong.
- SPEC-011 (the media folder index) has no state machine. Its one contract is the `<title>index</title>` first line that `type_of` reads (`bin/handout:4009`).

Open LOW items from SPEC-010's Phase 2 review, beside the two in B30:

| Item | Status | Cite |
|---|---|---|
| `add_sweep` removes the journal before a token-less prune can drop the pointer | still open, harmless: the reconcile removes the pointer later | `bin/handout:1195`, `bin/handout:1201` |
| A failed Access GET clears a true `gate_missing` | still open: only a 404 is listed, then the list is replaced, so a 5xx hides a public link until the next check | `bin/handout:3398` to `bin/handout:3400` |
| A cloud row's `revoked_by=` prints unsanitized | fixed: every row, cloud rows included, passes `rows_in` | `bin/handout:299` to `bin/handout:302` |

Evidence totals for the 42: 9 ran, 8 ran on a built state, 3 ran patched, 22 read only.

### 6.4 Suggested waves for v0.11

| Wave | Defects | Why together |
|---|---|---|
| 1, stop the loss | B01, B02, B12, B04 | Data or privacy; small diffs; no wire change |
| 2, tell the truth | B05, B28, B21, B03, B09 | Every "it works" answer becomes true |
| 3, member edges | B06, B07, B08, B10, B29, B37 | One owner; tests extend `tests/members.sh` |
| 4, tunnel edits | B14, B23, B27, B40, B13, B16, B33, B34 | All in host rows and `migrate` |
| 5, R2 housekeeping | B11, B15, B18, B25, B26, B30, B36 | B11 needs a second yes |

## 7. Rev D state machines (handoff to the integrator)

Drawn as the code behaves at `ac229fe`. Where a defect changes an edge, the edge is the current behavior and names the defect; do not draw the fix before it ships. Tag: **keep** = same as Rev C, **change** = Rev C draws it differently, **add** = not in Rev C, **remove** = in Rev C and not in the code.

### 7.1 `sm-profile`: profile role

Owner: `profile_role` (`bin/handout:190`), first match wins: member, migrated, r2_profile, quick, tenant_origin, origin, none. Initial: R0. Terminal: none (R6 is a resting state). `state.role` names: R0 `none`, R1 `quick`, R2 `origin`, R3 `tenant_origin`, R4 and R5 `r2_profile`, R6 `migrated`, R7 `member`.

| Tag | From | To | Event | Guard | Action | Cite |
|---|---|---|---|---|---|---|
| keep | R0 | R1 | `setup --quick` | no `tunnel_id` | config `mode=quick`, service | `bin/handout:2274` |
| keep | R1 | R0 | `teardown` | yes | service and config go | `bin/handout:6266` |
| keep | R0 | R2 | `setup <host>` | name free | tunnel, DNS, token, config | `bin/handout:6081` |
| keep | R2 | R0 | `teardown` | no gated row left | DNS, tunnel, token, config go | `bin/handout:6263` |
| keep | R2 | R3 | `setup --r2 --bucket B` | admin token, private bucket | 16 steps | `bin/handout:5604` |
| change | R3 | R2 | `setup --no-r2` | no alias, not T2 | route and four keys go; the Worker keeps `PASS=1` (B11) | `bin/handout:5875` |
| change | R3 | R0 | `teardown` | not T2 | route, Worker, bucket and pointers stay | `bin/handout:6288` |
| keep | R2 | R6 | `migrate --to T` | R2 off, no `--host` row | rows to `index.migrated`, config `migrated=T` | `bin/handout:1373` |
| add | R6 | R2 | `setup <host>` | admin or login | config drops `migrated` | `bin/handout:155` |
| add | R6 | R0 | `teardown` | yes | config goes | `bin/handout:6263` |
| keep | R0 | R4 | `setup --backend r2` | Worker settings 200 or 404 | bucket, Worker, domain, config | `bin/handout:5937` |
| keep | R0 | R5 | `setup --backend r2` | settings 401 or 403 | local config only | `bin/handout:5995` |
| keep | R4 | R5 | config written | none | one saved shape | `bin/handout:5446` |
| keep | R5 | R0 | `teardown` | yes | bucket and Worker stay without `--purge` | `bin/handout:6371` |
| change | R0 | R7 | `join <host> <code>` | Keychain, role `none` | see 7.12 | `bin/handout:8157` |
| add | R7 | R7 | `join <host> <code>` (re-join) | same host and `member_id` | keys replaced in place | `bin/handout:8171` |
| keep | R7 | R0 | `leave`, `leave --local` | none | see 7.13 (B02, B12) | `bin/handout:7812` |

Refused, role unchanged: `setup`, `teardown` and `migrate` on R7; `start`, `serve`, `service install`, `add`, `--r2` and `--no-r2` on R6 (`profile_migrated`, `bin/handout:223`).

### 7.2 `sm-tenant`: tenant tier

Owner: `profile_role` for display, `t2_refuse` (`bin/handout:7998`) for guards. Initial: T0. T2 is true when the config says `members=on` OR the marker says `members:true`; the guards also count a deployed `vpc_service` binding. A disagreement shows as `tier_drift` with code `config_drift`.

| Tag | From | To | Event | Guard | Action | Cite |
|---|---|---|---|---|---|---|
| keep | T0 | T1 | `setup --r2` | none | 7.9, verb `setup-r2` | `bin/handout:5604` |
| keep | T1 | T0 | `setup --no-r2` | no alias | route, config keys | `bin/handout:5875` |
| change | T1 | T2 | `setup --r2 --members` | Worker pair equal, tunnel and connectivity scopes, every local row has its pointer, a yes | lease, deploy, marker, config | `bin/handout:8027` |
| keep | T2 | T1 | `setup --r2 --no-members` | every record removed or purged, none invalid, no binding; tested again under the lease | lease, deploy, marker, config | `bin/handout:8079` |
| add | T2 | T2 | `setup --r2` rerun | no Worker downgrade | redeploy under the lease. With an alias it drops the marker half (B06) | `bin/handout:5762` |
| change | T2 | T2 (refused) | `teardown`, `migrate`, `--no-r2` | T2 | `members_present`, nothing written | `bin/handout:8025`, `bin/handout:1439` |
| change | T2 | T2 (refused) | `setup --force` that lowers the Worker | a binding, `MEMBERS`, a pause or the marker | dies, nothing written | `bin/handout:5383` |

### 7.3 `sm-serve` (new sheet): serve phase

Owner: `serve_state` (`bin/handout:1697`). Derived on each read, never stored. Initial: `not_setup`.

```
 not_setup --setup--> stopped --start, login--> starting --/ready--> serving
                        ^  ^                       |  ^                |  ^
                   stop |  | host not in hosts=    |  +--- /ready -----+  |
                        |  +-- elsewhere           +--30 s--> tunnel_down-+
                        |                                        |
                        +--------- stop -------------------------+
 any running phase --serve dies, service installed--> failed --start--> starting
 r2 profile only: serving <--healthz 200 / not 200--> worker_down
```

| Phase | Condition | `state.state`, `ready` | `reason` |
|---|---|---|---|
| `not_setup` | no hostname and not quick, or role migrated and not running | `not_setup`, false | `not_setup` |
| `elsewhere` | not running, this host not in `hosts=` | `stopped`, false | `elsewhere` |
| `failed` | not running, service installed, `.serve-exit` holds a code other than `stopped` | `stopped`, false | that code |
| `stopped` | not running, none of the above | `stopped`, false | `stopped` |
| `starting` | running, not ready, pidfile under 30 s old | `serving`, false | `starting` |
| `tunnel_down` | running, not ready, older | `serving`, false | `tunnel_down` |
| `worker_down` | r2 profile, `/healthz` not 200 | `serving`, false | `worker_down` |
| `serving` | running and cloudflared `/ready` answers, or r2 `/healthz` 200 | `serving`, true | `ok` |

Not modelled today: Caddy dead under a live cloudflared reads `serving` (B05). A tenant origin never enters `worker_down` (B30).

### 7.4 `sm-member`: member lifecycle

Owner: `member_can` (`bin/handout:6693`) inside `reg_status` (`bin/handout:6763`). Stored in `u/<member_id>.json`. Initial: none. Terminal: purged. Square brackets are intent states; the table is the authority where the sketch is crowded.

```
 none --add--> [adding] --> INVITED --join--> [joining] --> ACTIVE --pause--> [pausing] --> PAUSED
   |                        ^  ^  ^                          | ^ |                           | |
   |      [inviting] -------+  |  |                          | | +<-- [resuming] <--resume---+ |
   |       ^ invite from       |  +---- [rotating] <--rotate-+-|-------------------------------+
   |       | INVITED, joining, |        (also from INVITED     |
   |       | LEFT              |         and joining)          |
   +--adopt (cloud)------------|-------------------------------+
                               |
         renew: INVITED, ACTIVE or PAUSED --> [renewing] --> back to where it began
         leave: ACTIVE or PAUSED --> LEFT
         rm: every state but REMOVED --> [removing] --> REMOVED --purge--> purged
```

| Tag | From | Event (actor) | Intent | To | Guard and action | Cite |
|---|---|---|---|---|---|---|
| change | none, adding, INVITED | `member add` (admin) | adding | INVITED | name free, under 20 machines; an INVITED rerun re-mints and prints a new code | `bin/handout:6697` |
| change | INVITED, joining, LEFT | `member invite` (admin) | inviting | INVITED | from LEFT while the deploy pauses it, `prev_status` becomes `paused` | `bin/handout:6698`, `bin/handout:7665` |
| keep | ACTIVE | `member pause` (admin) | pausing | PAUSED | machine mode | `bin/handout:6699` |
| keep | PAUSED | `member resume` (admin) | resuming | ACTIVE | machine mode | `bin/handout:6700` |
| change | ACTIVE, PAUSED, INVITED, joining | `member rotate` (admin) | rotating | INVITED | machine mode; `prev_status` kept | `bin/handout:6701` |
| add | INVITED, ACTIVE, PAUSED | `member renew` (admin) | renewing | INVITED if an invite is pending, else `prev_status` | this minter holds the token | `bin/handout:6702`, `bin/handout:7787` |
| change | all but REMOVED, every intent included | `member rm` (admin) | removing | REMOVED | wins over another verb's intent | `bin/handout:6703` |
| add | REMOVED | `member rm` (admin) | none | REMOVED | only when account objects remain; the record is not written | `bin/handout:7377` |
| keep | REMOVED | `member purge` (admin) | none | purged | id kept in `u/purged.json` | `bin/handout:6704` |
| keep | none | `member adopt` (admin) | none | ACTIVE | cloud mode; token made by this minter | `bin/handout:6705` |
| change | INVITED | `join` (member) | joining | `prev_status`, else ACTIVE | the record still holds the redeemed hash | `bin/handout:6706`, `bin/handout:8269` |
| change | ACTIVE, PAUSED | `leave` (member) | none | LEFT | If-Match | `bin/handout:6707` |
| add | active, pausing, resuming | `member sync` (admin) | none | PAUSED | the deploy pauses it | `bin/handout:7259` |
| add | pausing | `member sync` (admin) | none | ACTIVE | bound, and the deploy never paused it | `bin/handout:7260` |
| add | PAUSED | `member sync` (admin) | none | PAUSED | missing from `PAUSED`: the deploy is paused again (record wins) | `bin/handout:7261` |

Rules:
- Error: any die leaves the intent state and a dead journal, and the trap releases the lease. Recovery: rerun the same verb, which is allowed from its own intent.
- Another verb's intent answers `member_busy`. Exceptions: `rm` from any, `rotate` and `invite` from `joining`, and `sync`, which reports.
- `prev_status` is written when an intent is entered from ACTIVE or PAUSED, kept through INVITED, and cleared on ACTIVE, PAUSED, LEFT or REMOVED (`bin/handout:6781` to `bin/handout:6786`).
- Derived, never stored: EXPIRED (INVITED past `invite.expires`, `bin/handout:7168`), ONLINE and OFFLINE (connector count, `bin/handout:7232`). Draw `invite expires` as a gray derived edge.
- A member's own add is allowed in active, invited, joining, inviting, rotating and renewing (`bin/handout:8319` to `bin/handout:8323`).

### 7.5 `sm-machine-link`: machine link

Owner: `cmd_add` (`bin/handout:839`), `cmd_rm` (`bin/handout:1062`), the reconcile. Initial: STAGED. Terminal: REAPED, TRASHED, MIGRATED.

| Tag | From | To | Event | Guard | Action | Cite |
|---|---|---|---|---|---|---|
| keep | STAGED | POINTER | PUT `m/<id>` | R2 on; v:2 origin, v:3 member | If-None-Match; a 412 draws a new id, 5 tries | `bin/handout:4180` |
| keep | STAGED, POINTER | PUBLISHED unlisted | `stage_publish` | ungated | bytes in `pub/<id>`, not served | `bin/handout:942` |
| add | STAGED, POINTER | GATING | `--access` | scopes proven | Access app made; bytes stay outside `pub/` | `bin/handout:944` |
| add | GATING | LISTED | 3 probe rounds pass | pending line still ours | bytes, row and reload under one lock | `bin/handout:960` |
| add | GATING | REAPED | gate times out | 900 s | app and host undone | `bin/handout:951` |
| change | PUBLISHED unlisted, POINTER | REAPED | die | bare `prune`, or the reconcile after 10 min | copy to the Trash, pointer dropped | `bin/handout:1185`, `bin/handout:4205` |
| keep | PUBLISHED unlisted | LISTED | row appended | index lock | Caddyfile, reload | `bin/handout:966` |
| add | LISTED | LISTED | `refresh` | source exists | swap in `pub/<id>` | `bin/handout:1040` |
| change | LISTED | EXPIRED | time | none | R2 on: the Worker answers 404 at once. T0, live and `--host` rows: served until prune (B17) | `bin/handout:3678`, `bin/handout:1616` |
| keep | EXPIRED | TRASHED | `prune`, hourly loop | B04 blocks it for a `--host` row | as `rm` | `bin/handout:1139` |
| keep | LISTED | TRASHED | `rm` | credential for `--host` or gated | bytes, row, reload, pointer, app | `bin/handout:1082` |
| keep | LISTED | MIGRATED | `migrate` | snapshot rows only | row to `index.migrated`, tree to `migrated/` | `bin/handout:1379` |
| keep | LISTED | PAUSED (503) | member paused | v:3 | Worker only; the row does not change | `bin/handout:3687` |
| keep | PAUSED (503) | LISTED | member resumed | v:3 | Worker only | `bin/handout:7569` |
| keep | LISTED | REVOKED | admin `rm`, `member rm` | `t/` present, `m/` gone | row gains `revoked revoked_by=`, handle dropped, bytes stay | `bin/handout:4248` |
| keep | REVOKED | TRASHED | owner `rm`, row expiry, `leave` | none | as `rm` | `bin/handout:1062` |

### 7.6 `sm-cloud-link`: cloud link

Owner: `cmd_add_r2` (`bin/handout:4343`). Initial: STAGED. Terminal: DELETED, SWEPT. Not journaled.

| Tag | From | To | Event | Guard | Cite |
|---|---|---|---|---|---|
| keep | STAGED | UPLOADED | PUT `o/<id>.<nonce>/*` | file and size caps | `bin/handout:4364` |
| keep | UPLOADED | PUBLISHED | PUT `m/<id>` v:1, If-None-Match | ungated | `bin/handout:4385` |
| keep | UPLOADED | APP PENDING | `access_create` | gated, Worker has a team | `bin/handout:4367` |
| keep | APP PENDING | ENFORCED | 3 probe rounds | within 900 s | `bin/handout:4368` |
| keep | ENFORCED | PUBLISHED | PUT v:1 with `aud` | pending line still ours | `bin/handout:4377` |
| keep | UPLOADED, APP PENDING | SWEPT | die, 412, gate fails | the trap, the Access sweep, or a bare `prune` after 24 h | `bin/handout:3994`, `bin/handout:4635` |
| add | UPLOADED, ENFORCED | PUBLISHED (unknown to the user) | the PUT landed but its answer was lost or retried | the trap keeps a prefix a record names (B15) | `bin/handout:4395` |
| add | PUBLISHED | PUBLISHED | `refresh`: new prefix, If-Match swap | this install's `r2-own` line | `bin/handout:4790` |
| keep | PUBLISHED | EXPIRED | time; the Worker answers 404 | none | `bin/handout:3696` |
| change | EXPIRED | DELETED | a person's `prune` or `ls` (on an origin `ls` needs an exported token) | gated: an Access-capable token (B18) | `bin/handout:4659` |
| keep | PUBLISHED | DELETED | `rm` | any publisher | `bin/handout:4690` |
| add | PUBLISHED | DELETED | `member rm --cloud-links delete` | `origin` is that member | `bin/handout:7452` |

### 7.7 `sm-reconcile`: split in two

**Origin** (`r2_reconcile`, `bin/handout:4199`): runs on an interactive `ls` with an exported token and on `prune`, never in the hourly loop. Own pointer: any valid v:2. Never reads `t/`.

| Local row | `m/<id>` | Action |
|---|---|---|
| none | own pointer over 10 min old, no pending line, no add lock | DELETE the pointer |
| none | own pointer, younger or held | skip |
| expired | any | skip (prune) |
| unexpired | own pointer | keep |
| unexpired | absent | write the pointer; a 412 reports shadowed |
| unexpired | any other record | report shadowed |

**Member** (`r2_reconcile_member`, `bin/handout:4260`): hourly with its own Keychain key, on `prune`, and on `ls` with an exported token. Own pointer: v:3 whose `origin` is this member. It reads its own record first and writes nothing when that says removing, removed or left (`bin/handout:4265`). `m/` is listed before `t/`. First match wins.

| # | Local row | `m/<id>` | `t/<id>` | Action |
|---|---|---|---|---|
| 1 | expired | any | any | skip (prune) |
| 2 | revoked | any | any | nothing |
| 3 | none | own, over 10 min old, not held | any | DELETE the pointer |
| 4 | none | own, younger | any | skip |
| 5 | none | absent | own origin | DELETE the tombstone |
| 6 | none | another origin's | any | nothing |
| 7 | live | own | absent | keep |
| 8 | live | own | over 10 min old | DELETE the tombstone, report |
| 9 | live | own | younger | skip: a revoke is in flight |
| 10 | live | absent | present | flag `revoked`, drop the handle, DELETE the tombstone |
| 11 | live | absent | absent | write the pointer, then read `t/` again: present undoes the write and applies row 10 |
| 12 | live | other record | absent | report shadowed |
| 13 | live | other record | present | flag `revoked` |

An unreadable tombstone (any answer but 200 or 404) skips the id until the next pass (`bin/handout:4283`).

### 7.8 `sm-worker` (new sheet): one request through Worker v6

Order is the decision order. `route` (`bin/handout:3654`) runs before any bucket read, `decide` (`bin/handout:3672`) after one. No header names the row, and every 404 has one body.

| # | Row | Condition | Answer |
|---|---|---|---|
| 1 | `ALIAS_301` | host in `ALIASES` | 301 to `HOST`; not GET or HEAD: 405 |
| 2 | `WRONG_HOST` | host is not `HOST` | 404 |
| 3 | `REDEEM_METHOD`, redeem | `/_share/redeem` | not POST: 405; POST: 7.11 |
| 4 | `SHARE_PATH_UNKNOWN` | any other `/_share` path | 404 |
| 5 | `BAD_PATH` | no `PASS` and not GET or HEAD; or an encoded `/`, `\`, `.` or control byte, or `//` | 405; 400 |
| 6 | `HEALTHZ` | `/healthz` | 200 `ok`; with `PASS` and the tunnel down, 503 with `X-Share-Tunnel: 0`; not GET or HEAD: 405 |
| 7 | `PASS_NON_ID` | first segment is not 6 hex | `PASS`: origin; else 404 |
| 8 | `PASS_MISS` | no record, or the read failed or took over 2 s | `PASS`: origin; else 404 |
| 9 | `BAD_JSON` | body is not JSON | 404 |
| 10 | `V2_EXPIRED`, `PASS_V2` | v:2 pointer | past expiry: 404; else origin |
| 11 | `BAD_RECORD` | malformed v:3 | 404 |
| 12 | `V3_EXPIRED` | past expiry | 404 |
| 13 | `V3_PAUSED` | suffix in `PAUSED`, or `PAUSED` unreadable | 503, paused text |
| 14 | `V3_UNBOUND` | no `M_<8hex>` binding | 404 |
| 15 | `V3_METHOD` | not GET or HEAD | 405 |
| 16 | `V3_DOWN` | the binding threw, took over 10 s, or sent no `X-Share-Served` | 503 offline, `Retry-After: 60` |
| 17 | `V3_SERVED` | the member answered | its status; a redirect outside `/<id>/`: 502; live row: WebSocket 101 |
| 18 | `BAD_RECORD` | not a sound v:1, or v:1 past expiry | 404 |
| 19 | `GATE_DENIED` | gated and the Access JWT fails | 404 |
| 20 | `CLOUD_OBJECT` | v:1 | 200, 206, 308, 400, 404, 405, 412 or 416; counted as a hit under 400 |

An unexpected throw answers 404 (`bin/handout:3933`). Passed and member answers are never counted.

### 7.9 `sm-op` (new sheet): the step journal

Owner: `op_begin`, `op_step`, `op_done` (`bin/handout:3071` to `bin/handout:3135`). One file, `$root/ops/<verb>.<pid>.json`. Initial: none. Terminal: done (file deleted).

| From | To | Event | Guard | Action |
|---|---|---|---|---|
| none | running(0) | `op_begin` | no live run of the verb, else `op_running` | a dead file of the same verb is reported and deleted |
| running(n) | running(m) | `op_step m` | none | the file names step m, which starts now |
| running(n) | none | `op_done` | none | every dead journal but `add` goes too (DEC-33, B19) |
| running(n) | dead(n) | die, signal, kill | owner pid and start time no longer match | the file stays; `status` and `state.ops` show the rerun |
| dead(n) | running(0) | the same verb again | none | runs from step 1; each step skips what is in place. `join` resumes at n |
| dead(n), `add` | none | bare `prune` or the hourly loop | none | finished if the row exists, else rolled back |

Step lists: `setup-tunnel` 8, `setup-r2` 16, `add` 6, `no-r2` 2, `teardown` 7, `teardown-purge` 7, `migrate` 7 (`bin/handout:3025` to `bin/handout:3032`); `member-add` 9 (`bin/handout:7005`), `member-sync` 4 (`bin/handout:7245`), `member-rm` 10 and `member-purge` 3 (`bin/handout:7315`), `member-pause` 4, `member-resume` 4, `member-invite` 8, `member-rotate` 10, `member-renew` 5 (`bin/handout:7510` to `bin/handout:7514`), `leave` 4 (`bin/handout:7811`), `member-adopt` 3 (`bin/handout:7881`), `setup-members` 5 and `no-members` 5 (`bin/handout:7996`), `join` 9 (`bin/handout:8127`).

### 7.10 `sm-lease` (new sheet): `lock/admin`

Owner: `lease_take`, `lease_renew`, `lease_release` (`bin/handout:6647` to `bin/handout:6690`). Initial and terminal: free.

| From | To | Event | Guard | Action |
|---|---|---|---|---|
| free | held | `lease_take` | PUT If-None-Match answers 200 | body names holder, verb, member, step |
| held (other) | refused | `lease_take` | still live after 60 s | `lease_held` |
| held | held | `lease_renew n` | If-Match on own etag | step n, age reset |
| held | stale | time, or the holder dies | over 900 s by `LastModified`; same host and dead pid: at once; an unreadable body: at once | none |
| stale | held (new) | `lease_take` | PUT If-Match answers 200 | "took over from" |
| held (old owner) | lost | `lease_renew` | 412 | `lease_lost`, nothing more written |
| held | free | `lease_release`, also from the exit trap | body still names this holder | DELETE |

### 7.11 `sm-invite` (new sheet): `i/<hash>`

Owner: the CLI writes it (`bin/handout:7123`), the Worker redeems it (`bin/handout:3761`). Initial: none. Terminal: deleted.

| From | To | Event | Guard | Redeem answer (Worker row), CLI code |
|---|---|---|---|---|
| none | sealed | `member add`, `invite`, `rotate` | hash in the record first; at most 30 days | none |
| sealed | claimed | POST redeem | 64-hex body, within expiry, etag still matches | none yet |
| claimed | deleted | the same request | the delete worked | 200 the envelope (`REDEEM_OK`) |
| claimed | claimed | the same request | the delete failed; the code is spent | 503 (`REDEEM_UNAVAILABLE`), `invite_unavailable` |
| sealed | sealed | POST redeem | bucket read or claim failed | 503 (`REDEEM_UNAVAILABLE`), `invite_unavailable`; the code may still work |
| sealed | deleted | POST redeem | past expiry | 410 (`REDEEM_EXPIRED`), `invite_expired` |
| none, claimed | same | POST redeem | none | 404 (`REDEEM_UNKNOWN`), `invite_unknown_or_used` |
| any | same | POST redeem, body not 64 hex | none | 400 (`REDEEM_BAD_BODY`), `invite_unavailable` |
| any | same | not POST | none | 405 (`REDEEM_METHOD`) |
| sealed, claimed | deleted | newer code, `member rm`, or `member sync` past expiry | envelope names the member, or expired | none |

### 7.12 `sm-join` (new sheet)

Owner: `cmd_join` (`bin/handout:8157`). Initial: none. Terminal: active or paused.

| Step | State | Die here leaves | Recovery |
|---|---|---|---|
| 1 `redeem` | code spent | nothing local | admin: `member invite` |
| 2 `unseal` | bundle in memory. Refuses here: MAC, another member's bundle, `min_cli`, `caddy` or `cloudflared` missing, port busy (B07) | nothing local | admin: `member invite` (with `--port` when busy) |
| 3 `api-key`, 4 `conn-key`, 5 `config` | keys, then config | partial local state | bare `join` refuses `invite_unavailable`; a new code re-joins |
| 6 `record` | `joining` (If-Match) | config and keys | bare `join`. A lost race removes the local config and keys, except on a re-join |
| 7 `service` | Caddy and cloudflared up (machine mode) | running service | bare `join` |
| 8 `probe` | 3 good answers in a row through the Worker (machine mode) | record stays `joining` | bare `join` |
| 9 `active` | `prev_status`, else active; `invite` dropped | none | bare `join` accepts a landed write |

### 7.13 `sm-leave` (new sheet)

Owner: `cmd_leave` (`bin/handout:7812`). Initial: member profile. Terminal: R0.

| Step | Action | Die here | `--local` |
|---|---|---|---|
| 1 `service` | service removed, serve stopped | rerun | same |
| 2 `links` | each own pointer deleted, proof GET 404 | rerun finds the rest in the bucket | skipped |
| 3 `record` | ACTIVE or PAUSED to LEFT; any other status left alone | rerun | skipped |
| 4 `local` | keys forgotten, journal closed, root and config to the Trash (B02, B12) | a rerun after a die at step 4 runs as `--local` | same |

### 7.14 `sm-access-pending` (new sheet): one line of `access-pending`

Owner: `pending_state` (`bin/handout:2894`), `access_sweep` (`bin/handout:3317`). Initial and terminal: no line.

| From | To | Event | Action |
|---|---|---|---|
| none | intent | gated add starts | line `-:<nonce>` before the app POST |
| intent | bound | app created | its uuid replaces the nonce |
| bound | none | add published, or its app deleted | line dropped |
| intent, bound | orphan | owner died | the next sweep claims it |
| none | deferred | `prune` of a gated row with no token | owner 0 |
| orphan, deferred | none | sweep with a proven Access token | bytes trashed first, then the app; a nonce with no app is dropped after 10 min |
| any | bad | hand-edited line | kept, never acted on |

### 7.15 Derived objects in `state`

| Object | Values, first match first | Cite |
|---|---|---|
| `token.status` | `missing`, `expired`, `invalid`, `expiring` (14 days), `unchecked` (no check, or over a week old), `ok` | `bin/handout:2952` |
| `compat.status` | `cli_below_min` (unreachable today, B30), `worker_older`, `worker_newer`, `ok`, `unknown` | `bin/handout:2981` |
| `shares[].link_state` | `revoked`, `expired`, `shadowed`, `gate_missing`, `paused`, `offline`, `live` | `bin/handout:4122` to `bin/handout:4136` |

## 8. Notes for the integrator

- Sheets to edit: `use-cases` (add `member renew`), `data` (section 2.4 rows 5 to 8), `seq-join` (checks move after redeem), `seq-member-rm` (add the invite deletes), and the six state machines.
- New L4 sheets: 7.3 and 7.8 to 7.14.
- Rewrite these cross-cutting bullets: deploy body source, deploy-to-record direction, who takes the lease, fails closed, the lock list.
- Add B01 and B02 to the risks until they ship.
- This file is not in the `docs/README.md` index. That edit was outside this task's file scope.
