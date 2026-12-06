# Product rehearsal

A rehearsal walks one journey step by step as if the feature had shipped, on a dry account, and records what a person would see: the command or action, what came back, and a verdict (pass, friction, bug). A bug found on the way is fixed in the same round when it is small, or filed.

Round 1 walked handout 0.10.0 (the multi-member tenants are on `main`) on 2026-11-25.

| Walk | Journey | Result |
|---|---|---|
| [01-agent-report.md](01-agent-report.md) | An AI agent builds a report, publishes it, the user sends the link to a client | 15 steps: 11 pass, 3 friction, 1 bug (fixed) |
| [02-member-join.md](02-member-join.md) | An admin invites a member, the member joins and publishes | 15 steps: 14 pass, 1 friction; 2 findings (one docs fix, one filed) |
| [03-bar-daily-use.md](03-bar-daily-use.md) | Daily use of Handout Bar: publish by drag, copy a link, check visitors | CLI side walked; the app screens not walked (VM down); 1 finding filed |

## What a round runs

`bash docs/product/rehearsal/walk.sh [j1] [j2] [j3]` replays the CLI legs. It uses the suite's isolation (throwaway root, config and `HOME`, stubbed `launchctl`, `systemctl`, `security` and `op`) and the dry seams (`SHARE_R2_DRY`, `SHARE_ACCESS_DRY`, `SHARE_TUNNEL=0`), so it needs no account and touches no live profile. It needs `caddy`, `jq`, `curl` and `node` on `PATH`. Live legs (a real Cloudflare account, a real upload, DNS, any message) are never part of a rehearsal: `tests/e2e*.sh` own them.

The app screens run through the app's test hooks in a VM (`mac/Tests/fixtures/popover/popover-b-shots.sh`), never on a live desktop.

## Fixed in round 1

| Finding | Fix |
|---|---|
| `handout add <missing path>` printed the usage line | `bin/handout`, test section `add: a missing path is named`, proof [../../verification/add-missing-path.md](../../verification/add-missing-path.md) |
| README example said links last 7 days; the default is 30 | `README.md` |
| `docs/setup.md` 4i left out that a member needs Handout installed first | `docs/setup.md` |

## Filed, not fixed

Each finding became a GitHub issue labeled `ready`, in the Task form (Goal, Done when, Scope, Notes):

| Issue | Finding | From walk |
|---|---|---|
| [#92](https://github.com/consolelabs/handout/issues/92) | Handout Bar popover has no way to see a link's visitors | 3 |
| [#93](https://github.com/consolelabs/handout/issues/93) | `handout add` does not print when the link expires | 1 |
| [#94](https://github.com/consolelabs/handout/issues/94) | `handout add <port>` publishes a link to a port nothing listens on | 1 |
| [#95](https://github.com/consolelabs/handout/issues/95) | `handout join` ends on the internal member id and names no next step | 2 |
| [#96](https://github.com/consolelabs/handout/issues/96) | `handout hits` counts the owner's own requests | 1 |
