# Product Roadmap

This roadmap tracks engineering milestones for `consolelabs/handout` (Copyright Superbits LLC / Console Labs). Every work item below is a self-contained GitHub issue labeled `ready` and assignable to a contributor or coding agent (see `AGENTS.md`, Work queue).

```text
v0.1.0-v0.7.x (Core CLI)        v0.8.0 (R2 Backend)      v0.9.0 (One Host/Tenant)   v0.10.0 (Members + Rename)
---------------------------     --------------------     -----------------------    ----------------------------
add, ls, rm, refresh,    -->    Private R2 bucket +  -->  setup --r2 on origin  ->   member add/join/leave,
hits, ttl, prune                Worker; links stay        + alias fold; per-link     pause/invite/rotate/renew,
own hostname --host             up with machine off       storage, shared list       adopt; state groundwork;
live dev-server shares                                    migrate a tenant origin    media folder index;
--access private links,                                   (Worker v5)                share -> Handout rename,
profiles, quick tunnels                                                                Worker v6, landing page
```

## Scope Decisions

- **Distribution boundary:** The CLI is open source (MIT) and self-hosted on the user's own Cloudflare account: `brew install consolelabs/tap/handout`, the `handout` cask (`brew install --cask consolelabs/tap/handout`) for the Handout app, or `./install.sh` from a clone. There is no Handout server: bytes live in `~/share/pub` or in the tenant's own private R2 bucket, and the tenant Worker is deployed by `handout setup` into the tenant's account.
- **The hard promise:** No Handout server holds anyone's files. The user's machine or the user's own Cloudflare account does. Every paid-layer idea stays undecided and lives in [`DIRECTION.md`](DIRECTION.md), never on this roadmap as committed work.
- **Preserved legacy names (one-way doors):** Live installs depend on them today, so none changes without the owner's yes. `bin/share` stays a working alias of `bin/handout`.
  - **On the machine, until v0.11.5:** `~/share`, `~/.config/share`, `SHARE_*` env vars, the `share-tunnel*` and `share-api*` Keychain items and the `foundation.d.share*` service labels. [SPEC-012](../specs/SPEC-012-handout-state-rename.md) gives each a `handout` name, keeps the old one working, and moves an install only when its owner runs the migration.
  - **On Cloudflare, kept:** the bucket `share.json` manifest, `X-Share-*` headers, `/_share/redeem`, `share-invite-id:` secrets, and Worker, tunnel and Access app names. The Handout app bundle id is kept too.
- **Members are named teammates only:** A member serves links from their own machine behind the tenant hostname through a Workers VPC binding (a beta Cloudflare product). The bucket token cannot tell members apart, so members stay off until `setup --members`, and nobody outside the named registry may publish.
- **Explicit non-goals:**
  - **No hosted SaaS or accounts:** billing code, accounts, or any server that holds user files, until hosted versus self-hosted is decided (open decision, `DIRECTION.md`).
  - **No telemetry in the CLI:** the only counters are per-link `hits` the owner reads and the Worker's Analytics Engine points.
  - **No Windows or Linux menu bar app:** The Handout app is macOS-only; the CLI already runs on macOS and Linux.
  - **No rewrite of the CLI in another language:** `docs/how-it-works.md` names the trigger (Windows support, or distribution without a git checkout).

## Shipped Milestones

| Milestone | Released | What landed |
|---|---|---|
| v0.1.0 - v0.7.x (Core CLI) | 2026-09 | `setup`, `add` snapshots and live ports, `ls`, `rm`, `refresh`, `hits`, `prune`, `--ttl`, `--host` per-share hostnames, `service` login service, `--access` private links (Cloudflare Access), profiles, `setup --quick`, folder index, markdown rendering, `state` JSON, `skill --install` |
| v0.8.0 (R2 backend) | 2026-10-01 | `setup --backend r2`: private R2 bucket plus the tenant Worker; links answer while the machine is off; several publishers, one bucket each scoped token (SPEC-007, ADR-0007, PR [#43](https://github.com/consolelabs/handout/pull/43)) |
| v0.9.0 (One host per tenant) | 2026-10-06 | `setup --r2` on the origin: one hostname per tenant, per-link `--cloud` or `--local` storage, the alias fold, `migrate` moves an origin over ssh (SPEC-008, ADR-0008, PR [#45](https://github.com/consolelabs/handout/pull/45)) |
| v0.10.0 (Members + rename) | 2026-11-21 | Multi-member tenants (SPEC-009, ADR-0009): `member add/ls/sync/rm/purge/pause/resume/invite/rotate/renew/adopt`, `join`, `leave`, sealed invites, member tokens, tenant lease, reconcile; state groundwork (SPEC-010): codes, step journal, roles, serve phase; media-aware folder index (SPEC-011); Worker v6; `share` renamed to Handout; Handout app popover, settings window, members tab, all-links window |

Feature-level status for every row above lives in [`docs/FEATURES.md`](../FEATURES.md). `bash scripts/check-features-sync.sh` keeps that table honest.

## Current Focus - Phase 1 (docs and harness hygiene)

Goal: give the repo the operating layer every other Console Labs repo has, and stabilize what rehearsal round 1 surfaced, before Phase 3 product decisions open.

| Item | Track | Status | Summary |
|---|---|---|---|
| Phase 1A | Harness | Shipped | Repokit M2 adoption: `kit.toml`, `scripts/check.sh`, PR-shape checks, `scripts/check-features-sync.sh`. Two repo settings follow: the Actions policy for `repokit.yml` and branch protection |
| Phase 1B | Docs | Shipped | `docs/FEATURES.md`, this roadmap, `docs/product/USER-JOURNEY.md`, stale v0.9.0 status prose refreshed, rehearsal findings filed |
| System Design Rev D | Design | Shipped | `docs/SYSTEM-DESIGN.md` Rev D, drawn from the v0.10.0 code after two state-machine audits. Its open P0 and P1 gaps are the v0.11 stabilization targets |
| Rehearsal round 1 | Stabilization | Shipped | `docs/product/rehearsal/` walked 3 journeys on 0.10.0; fixes landed in [#91](https://github.com/consolelabs/handout/pull/91) and rehearsal findings [#92](https://github.com/consolelabs/handout/issues/92) to [#96](https://github.com/consolelabs/handout/issues/96) shipped in v0.11 |

## Upcoming - Road to v1.0

The order is locked in the [decision brief](../briefs/DECISION-BRIEF-v1-roadmap-and-architecture.md) and its addendum. These are milestone names; `bin/release` picks the tags.

```text
 v0.11 Trust (Shipped)  -->  v0.11.5 State & Source Rename (#72, Code complete)  -->  v0.12 New look (Shipped)  -->  v1.0 Launch
```

| Milestone | Status | What lands |
|---|---|---|
| v0.11 Trust | Shipped | P0 and P1 fixes, honest link-id wording, Handout app F1 to F4, and rehearsal round 1 findings ([#92](https://github.com/consolelabs/handout/issues/92) to [#96](https://github.com/consolelabs/handout/issues/96)) |
| v0.11.5 State & Source Rename ([#72](https://github.com/consolelabs/handout/issues/72)) | Code complete (awaiting live cutover on operator machines) | `HANDOUT_*`, `~/.config/handout`, `~/handout`, `handout-*` Keychain items and `so.console.handout*` services, with the old names still working; `handout migrate --names`; `HandoutBar*` sources and the `tests/handout.sh` suite renamed ([SPEC-012](../specs/SPEC-012-handout-state-rename.md)) |
| v0.12 New look | Shipped and visually verified | Handout app redesign (calm 480pt popover, Reflex cards and Kiri grouped table in All Links, Sequoia sidebar Settings, Reflex/Kiri Members view, route wiring) verified in a clean macOS Sequoia guest VM; promo screenshot set ([#71](https://github.com/consolelabs/handout/issues/71)) added under `docs/promo/handout-bar/` |
| v1.0 Launch | Planned | Domain, one landing page, privacy page, signing identity, rehearsal round 2 |

## Shipped - Rehearsal Round 1 Findings

Each fix filed from `docs/product/rehearsal/` shipped as part of v0.11 Trust.

| Issue | Track | Status | Summary |
|---|---|---|---|
| [#94](https://github.com/consolelabs/handout/issues/94) | CLI | Shipped | `handout add <port>` warns when nothing listens on the port, instead of silently publishing a dead link |
| [#93](https://github.com/consolelabs/handout/issues/93) | CLI | Shipped | `handout add` prints the link's expiry beside the link (link stays the first stdout line) |
| [#95](https://github.com/consolelabs/handout/issues/95) | Members | Shipped | `handout join` ends by naming the member, the host and the next command, not an internal id |
| [#96](https://github.com/consolelabs/handout/issues/96) | CLI | Shipped | `handout hits` leaves out the owner's own requests, or gains `--others` (tunnel profiles only) |
| [#92](https://github.com/consolelabs/handout/issues/92) | Handout app | Shipped | The popover shows a link's visitor count (the only `hits` caller today is the retiring classic menu) |

## Upcoming - Open Issues (unscheduled)

| Issue | Track | Summary |
|---|---|---|
| [#70](https://github.com/consolelabs/handout/issues/70) | Rehearsal | Product rehearsal rounds after multi-member tenants land (round 1 done; further rounds open) |
| [#72](https://github.com/consolelabs/handout/issues/72) | Branding | Choose a brandable product name and rename without breaking users (Handout chosen, brand layer and SPEC-012 code complete; stays open until live cutover on operator machines) |
| [#73](https://github.com/consolelabs/handout/issues/73) | Marketing | Landing page for the product (shipped in [#90](https://github.com/consolelabs/handout/pull/90); issue needs a close pass) |

## Phase 3 - Open Product Decisions (pending the owner)

Nothing here is committed work. Each candidate paid layer needs the owner's call first; the decision table lives in [`DIRECTION.md`](DIRECTION.md), section "Open decisions for the owner".

- **Licence:** keep MIT for everything, MIT core with a separate paid repo, or a source-available licence for paid layers.
- **Hosted or self-hosted:** we run buckets and Workers, users run their own, or both. Every candidate paid layer depends on this answer.
- **Pricing model and tiers:** per seat, per hostname, per volume, or flat per team; what the free tier includes; tier names.
- **Candidate paid layers (grounded in shipped code):** links that stay up (hosted R2), a team on one hostname (seats, member lifecycle, one bill), private links at scale (managed Access groups and audit), visitor analytics beyond `handout hits`, and the Handout app as a one-time purchase.
- **Launch checks:** domain and trademark search for "Handout"; which entity sells and which account receives payment; whether a managed offer fits Cloudflare's reseller terms.

## Contributor Assignment Guide

Pick any unassigned `ready` issue in GitHub Issues and assign yourself before starting (`AGENTS.md`, Work queue). Open tracks right now:

- **Rehearsal:** [#70](https://github.com/consolelabs/handout/issues/70) (rehearsal round 2 ahead of v1.0 launch).
- **Cutover:** [#72](https://github.com/consolelabs/handout/issues/72) (live cutover of SPEC-012 state and service names on operator machines).
- **Marketing:** close pass on [#73](https://github.com/consolelabs/handout/issues/73) (landing page shipped in [#90](https://github.com/consolelabs/handout/pull/90)).
