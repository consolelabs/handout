# Docs index

Start with [team/HANDOVER.md](team/HANDOVER.md). The root [README.md](../README.md) is the product page, and [product/usage.md](product/usage.md) is the user guide. A coding agent needs only [AGENTS.md](../AGENTS.md) at the repo root; it reads the pages here on demand. This page lists every doc and what it holds.

Docs are grouped by who reads them. Decisions, specs, proofs and notes are records: nobody reads them front to back, so follow a link when a task needs one.

## Layout

| Folder | Who reads it | What is in it |
|---|---|---|
| [team/](team/) | Teammates and agents | How we work: handover, onboarding, build and test guides, releases, owners |
| [product/](product/) | Anyone who builds or sells the product | What the product is: who it is for, what stays free, what could be paid |
| [brand/](brand/) | Anyone who draws the mark | The mark as SVG and PNG, and its contact sheet |
| [design/](design/) | Anyone who changes the Handout app | The menu bar app design pages and prototype, the architecture UML set, and the Rev C multi-member UML sheets |
| [decisions/](decisions/), [specs/](specs/), [implementation-notes/](implementation-notes/), [verification/](verification/), [retro/](retro/), [research/](research/), [briefs/](briefs/) | Anyone tracing a change | Dated records. They keep the name `share`, the product name when they were written. the agent kit's tools look for these exact folders |
| [how-it-works.md](how-it-works.md), [setup.md](setup.md), [SYSTEM-DESIGN.md](SYSTEM-DESIGN.md), [SECURITY-TRANSPARENCY.md](SECURITY-TRANSPARENCY.md), [QUALITY.md](QUALITY.md), [FEATURES.md](FEATURES.md) | Everyone | The model, the admin guide, the UML design, the security page, the measurable qualities and the feature registry, at the top because tests and specs cite them |

A new doc goes in `team/` if it tells people how to work, and in `product/` if it says what the product is or does. The rule is in [AGENTS.md](../AGENTS.md), section "Docs layout".

## Team: start here

| Doc | What it covers |
|---|---|
| [team/HANDOVER.md](team/HANDOVER.md) | Entry page for a new teammate: status today, why, reading order by role, who can do what, risks |
| [team/onboarding.md](team/onboarding.md) | New engineer start: prerequisites, a first hour of passing commands, architecture map, which tests for which change, your own stack, what to learn and the tooling to install |

## Team: how we work

| Doc | What it covers |
|---|---|
| [../CONTRIBUTING.md](../CONTRIBUTING.md) | Branches, commits, test tiers before a PR, and the code guidelines: bash, state, secrets, tests, Swift, comments |
| [../AGENTS.md](../AGENTS.md) | The rules, one home for people and agents: commands, work queue, branches, proof, what a PR carries, merge, one-way doors, CI, docs layout |
| [team/TEAM-WORKFLOW.md](team/TEAM-WORKFLOW.md) | Why each rule in `AGENTS.md` exists, by rule ID |
| [team/OWNERS.md](team/OWNERS.md) | Who owns each script, workflow and job: the rule, and one table row per file |
| [team/digest.md](team/digest.md) | The daily digest: what `scripts/team-digest.sh` prints and when it runs |
| [team/lessons/README.md](team/lessons/README.md) | Lessons past work paid for: the bash 3.2 and process-lifecycle traps |

## Team: build, test and ship

| Doc | What it covers |
|---|---|
| [team/development.md](team/development.md) | How the parts fit, run from source, the names kept from the share era, build scripts, test, CI, project layout |
| [team/testing.md](team/testing.md) | Test tiers, the suite and its isolation, the CI shards, the Worker tests, the Handout app tests, the live legs |
| [team/release.md](team/release.md) | The versioned release flow, `bin/release`, the cask, what works with what |

## Product

| Doc | What it covers |
|---|---|
| [product/DIRECTION.md](product/DIRECTION.md) | Positioning, the free core, candidate paid layers, now, next and not now, and the open decisions for the owner |
| [FEATURES.md](FEATURES.md) | The feature registry: one row per capability with its code entrypoints, test proofs and user doc. [`scripts/check-features-sync.sh`](../scripts/check-features-sync.sh) checks it |
| [product/ROADMAP.md](product/ROADMAP.md) | Engineering milestones: shipped releases through v0.10.0, the current phase, upcoming waves to v1.0 and the open product decisions |
| [product/USER-JOURNEY.md](product/USER-JOURNEY.md) | End-to-end journeys: solo creator, team owner, invited member and Handout app daily use |
| [product/rehearsal/](product/rehearsal/) | Product rehearsal walks: a journey run step by step on a dry account, what was seen, and what was fixed or filed. [walk.sh](product/rehearsal/walk.sh) replays the CLI legs |
| [product/usage.md](product/usage.md) | The user guide: install and upgrade, every feature, all commands, profiles, private links, the R2 backend, tenants, members, the menu bar app |
| [setup.md](setup.md) | The admin guide: API token setup (no browser), the login service, profiles, private links, the R2 backend and teammate onboarding, a tenant's R2 and alias fold, members, moving machines, teardown, troubleshooting |
| [how-it-works.md](how-it-works.md) | Architecture, config keys, the lifecycle of a share, the security model, the R2 data model and Worker, members, the state JSON, testing, releasing |
| [SYSTEM-DESIGN.md](SYSTEM-DESIGN.md) | The system design, Rev D, drawn from the v0.10.0 code: use cases, C4 views, data and wire formats, flows, the state machines of the CLI, the Worker and the Handout app, and the open P0 and P1 gaps. Its UML set is [design/architecture-uml.html](design/architecture-uml.html) |
| [SECURITY-TRANSPARENCY.md](SECURITY-TRANSPARENCY.md) | What Handout talks to, which tokens it needs, what it keeps on disk, the threat model, and commands to check each claim |
| [QUALITY.md](QUALITY.md) | One entry per measurable quality the system promises; specs cite the IDs |
| [../CONTEXT.md](../CONTEXT.md) | The glossary: terms the code, specs and tests use with one meaning |

## Design

| Doc | What it covers |
|---|---|
| [product/design/guideline.md](product/design/guideline.md) | The look of Handout app: color tokens, type, spacing, components, states |
| [design/](design/) | The menu bar app: an interactions page (states, copy and actions) and the approved design page, an HTML file to open in a browser. Files keep their old names, because scripts in `mac/` read them |
| [design/architecture-uml.html](design/architecture-uml.html) | The Rev D drawing set, L1 to L4 (open in a browser, works offline). One 2x PNG per diagram sits beside it: `design/architecture-uml-NN-<sheet>.png` |
| [design/multi-member-uml.html](design/multi-member-uml.html) | The Rev C drawing set of the multi-member tenant, kept as reviewed |
| [design/handout-bar-benchmark.md](design/handout-bar-benchmark.md) | Handout app UI benchmark: the target look, an audit of the current UI and four screen contracts. Planned work |
| [design/handout-bar-prototype.html](design/handout-bar-prototype.html) | The clickable prototype of that target (open in a browser), with six 2x PNGs beside it |
| [promo/handout-bar/](promo/handout-bar/) | Padded Light and Dark promo screenshots of the Handout app on macOS Sequoia |
| [brand/share-mark.svg](brand/share-mark.svg) | The mark: an open ring with one dot leaving through the opening |

## Decisions and specs

| Doc | What it covers |
|---|---|
| [decisions/](decisions/) | One ADR per decision, `ADR-NNNN-<slug>.md`; the ones that shape everything are listed in [team/HANDOVER.md](team/HANDOVER.md) |
| [specs/SPEC-001-live-shares.md](specs/SPEC-001-live-shares.md) | Live shares, own hostnames, the folder index |
| [specs/SPEC-002-quick-tunnel.md](specs/SPEC-002-quick-tunnel.md) | Quick tunnel mode: no domain needed |
| [specs/SPEC-003-menu-bar.md](specs/SPEC-003-menu-bar.md) | The menu bar app |
| [specs/SPEC-004-access.md](specs/SPEC-004-access.md) | The per-link login gate (`--access`) |
| [specs/SPEC-005-profiles.md](specs/SPEC-005-profiles.md) | Profiles: two setups on one machine |
| [specs/SPEC-006-menu-bar-profiles.md](specs/SPEC-006-menu-bar-profiles.md) | The menu bar app across profiles, with login-gated adds |
| [specs/SPEC-007-r2-backend.md](specs/SPEC-007-r2-backend.md) | The R2 storage backend per profile |
| [specs/SPEC-008-one-host-per-tenant.md](specs/SPEC-008-one-host-per-tenant.md) | One hostname per tenant, cloud storage optional per link |
| [specs/SPEC-009-multi-member.md](specs/SPEC-009-multi-member.md) | Multi-member tenants |
| [specs/SPEC-010-state-groundwork.md](specs/SPEC-010-state-groundwork.md) | Explicit state for the CLI's implicit machines |
| [specs/SPEC-011-media-folder-index.md](specs/SPEC-011-media-folder-index.md) | A media-aware generated folder page |
| [specs/SPEC-012-handout-state-rename.md](specs/SPEC-012-handout-state-rename.md) | The `share` to `handout` rename of env vars, folders, Keychain items, services and source, with `handout migrate --names`. Draft, not built |

## Dated evidence (never rewrite)

| Doc | What it covers |
|---|---|
| [verification/](verification/) | One proof file per change: a green run with `Command:`, `Exit:` and a `Verdict:`, and a negative control. [verification/README.md](verification/README.md) says how to write one, and is the marker that turns the proof gate on |
| [implementation-notes/](implementation-notes/) | Where a build departed from its spec, one file per spec or feature |
| [retro/](retro/) | Retrospectives |
| [research/](research/) | Research snapshots that fed the specs |
| [research/2026-12-07-cli-worker-sm-audit.md](research/2026-12-07-cli-worker-sm-audit.md) | CLI and Worker v6 state machines in the code against Rev C: verb contracts, 25 review answers, 42 ranked defects |
| [research/2026-12-07-handout-bar-sm-audit.md](research/2026-12-07-handout-bar-sm-audit.md) | Handout app components, 13 state machines and ranked findings |
| [briefs/](briefs/) | Decision briefs and context sheets that came before the specs |
| [briefs/DECISION-BRIEF-v1-roadmap-and-architecture.md](briefs/DECISION-BRIEF-v1-roadmap-and-architecture.md) | Locked by the owner: six decisions on the road from v0.10.0 to v1.0, with options, defaults and the next three waves, plus the addendum that adds the v0.11.5 rename |

## Elsewhere in the repo

| File | What it covers |
|---|---|
| [../CHANGELOG.md](../CHANGELOG.md) | Release notes per version, generated by `bin/changelog` |
| [../demo/README.md](../demo/README.md) | How the README GIFs are recorded |
| [../.github/pull_request_template.md](../.github/pull_request_template.md) | The PR body sections: What, Demo, Proof, Bookkeeping |
| [../.github/ISSUE_TEMPLATE/task.yml](../.github/ISSUE_TEMPLATE/task.yml) | The Task issue form: Goal, Done when, Scope, Notes |
| [../.github/ISSUE_TEMPLATE/bug.yml](../.github/ISSUE_TEMPLATE/bug.yml) | The Bug issue form |
| [../.github/workflows/ci.yml](../.github/workflows/ci.yml) | CI: lint, the suite in shards, the Swift job |
| [../.github/workflows/repokit.yml](../.github/workflows/repokit.yml) | The PR checks: PR shape, owners, secret scan |
| [../kit.toml](../kit.toml) | The one config file: Repokit `[repo]` and agent kit `[dev]` settings |
| [../scripts/check.sh](../scripts/check.sh) | The one local check before a push |
| [../WORKFLOW.md](../WORKFLOW.md) | A pointer to the agent kit's lanes and gates |
