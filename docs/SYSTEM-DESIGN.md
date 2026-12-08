---
rev: D
decided:
  - "Rev D draws the code at v0.10.0 (Worker v6). All six verbs Rev C called not built are shipped: `member pause`, `resume`, `invite`, `rotate`, `renew`, `adopt`."
  - "Amber means one thing: planned work, or an edge where the code is wrong today and a fix is planned. An amber edge names its defect (B01 to B16, F1 to F4) and shows the behavior of today, never the fix."
  - "Members serve from their own machines behind the one tenant hostname through Workers VPC bindings (beta, accepted behind --members)."
  - "The deploy is the routing table. The bucket registry is a journal that a verb resumes from."
  - "The Worker has one write: it claims, then deletes, a sealed invite."
  - "A removed member's cloud links stay until they expire, unless the admin passes `--cloud-links delete`."
  - "The reconcile is two machines: the origin never reads tombstones, the member does."
  - "The Handout app holds no state of its own about links. Every link read and write goes through the CLI, with an argv array and no shell."
  - "Still cut: member move, an edit verb, teardown --cascade, gated member links, a Worker hit count for member links."
---

# Handout system design

Handout publishes a file, a folder or a local port at `https://<host>/<id>/`. It is one bash CLI (`bin/handout`, v0.10.0), a Cloudflare Worker that the CLI deploys into the user's own account, and the Handout app, a macOS menu bar app that drives the CLI. There is no Handout server.

Rev D is drawn from the code, not from the specs. Two audits read the code first: `docs/research/2026-12-07-cli-worker-sm-audit.md` (CLI and Worker) and `docs/research/2026-12-07-handout-bar-sm-audit.md` (the app). They hold the `file:line` cites; this page holds the design. L1 is who uses it, L2 the structure, L3 the data and the flows, L4 the state machines.

Colors: blue is the owner's side, violet a member, green a publish or a write, gray Cloudflare or a derived state, rose a refusal or a delete. Amber is only for planned work and open gaps.

## L1: Use cases

Five people meet Handout. A solo creator and a team owner run the same CLI; the owner also turns on R2 and members. An invited member joins with a code, as a machine member or a cloud member. A recipient only opens links. A Handout app user drives the same verbs from the menu bar. A cloud publisher with a hand-made bucket token still works unregistered; `member adopt` puts that token in the registry.

```uml
id: use-cases
type: usecase
title: Use cases and actors
level: L1
system: Handout (one hostname per tenant)
actors:
  - {id: solo, name: Solo creator, kind: human, side: left, tone: blue}
  - {id: admin, name: Team owner, kind: human, side: left, tone: blue}
  - {id: bar, name: Handout app user, kind: human, side: left, tone: green}
  - {id: visitor, name: Recipient, kind: human, side: right, tone: gray}
  - {id: member, name: Invited member, kind: human, side: right, tone: violet}
  - {id: cloudflare, name: Cloudflare, kind: external, side: right}
cases:
  - {id: open, name: Open a link, actor: visitor, at: [1, 0]}
  - {id: access, name: Pass the Access login gate, extend: open, with: [cloudflare], at: [1, 1]}
  - {id: setup, name: "setup <host>, setup --quick", actor: solo, with: [cloudflare], at: [0, 3]}
  - {id: add, name: "add a file, folder or port", actor: solo, at: [0, 4]}
  - {id: manage, name: "ls, refresh, rm, prune, hits", actor: solo, at: [0, 5]}
  - {id: migrate, name: "migrate, teardown", actor: solo, at: [0, 6]}
  - {id: r2, name: "setup --r2, --alias", actor: admin, with: [cloudflare], at: [0, 8]}
  - {id: members-on, name: "setup --r2 --members", actor: admin, with: [cloudflare], at: [0, 9]}
  - {id: member-add, name: "member add, invite", actor: admin, at: [0, 10]}
  - {id: member-pause, name: "member pause, resume", actor: admin, at: [0, 11]}
  - {id: member-rotate, name: "member rotate, renew", actor: admin, at: [0, 12]}
  - {id: member-adopt, name: member adopt, actor: admin, at: [0, 13]}
  - {id: member-rm, name: "member rm, purge", actor: admin, at: [0, 14]}
  - {id: member-ls, name: "member ls, sync", actor: admin, at: [0, 15]}
  - {id: join, name: "join <host> <code>", actor: member, at: [1, 17]}
  - {id: member-add-link, name: "add, ls, refresh, rm own links", actor: member, at: [1, 18]}
  - {id: leave, name: "leave, leave --local", actor: member, at: [1, 19]}
  - {id: bar-drop, name: "Drop a file, get the link copied", actor: bar, at: [0, 21]}
  - {id: bar-undo, name: Undo a removal for 6 seconds, actor: bar, at: [0, 22]}
  - {id: bar-flows, name: Run setup and member flows, actor: bar, at: [0, 23]}
bands:
  - {name: visiting, rows: [0, 1]}
  - {name: solo and daily use, rows: [3, 6]}
  - {name: team owner, rows: [8, 15]}
  - {name: member side, rows: [17, 19]}
  - {name: Handout app, rows: [21, 23]}
```

## L1: System context

```text
  Solo creator   Team owner   Handout app user          Recipient
        \            |            /                         |
         v           v           v                          | HTTPS
      +-----------------------------+                       v
      |           HANDOUT           |   API, tunnel,  +------------------+
      |  CLI + Handout app (local)  |---------------->|    Cloudflare    |
      |  Worker (the user's own     |    R2, Access   | the user's own   |
      |  Cloudflare account)        |<----------------| account          |
      +-----------------------------+    requests     +------------------+
         ^                     |
         | join <host> <code>  | runs a token command, if one is set
  Invited member               v
                        Password manager (optional)
```

Everything Handout stores sits on the user's machines or in the user's own Cloudflare account. Nothing is sent to Console Labs.

```uml
id: c4-context
type: c4
view: context
title: System context
level: L1
elements:
  - {id: owner, name: Solo creator or team owner, c4: person, desc: Publishes and manages links. An owner also manages members., at: [0, 0], tone: blue}
  - {id: member, name: Invited member, c4: person, desc: Publishes under the same hostname from their own machine., at: [0, 2], tone: violet}
  - {id: handout, name: Handout, c4: system, desc: "CLI, menu bar app and tenant Worker. Open source, self-hosted.", at: [1, 1], tone: blue, zoom: c4-containers}
  - {id: recipient, name: Recipient, c4: person, desc: Opens a link in a browser. No account needed unless the link is gated., at: [2, 0], tone: gray}
  - {id: cf, name: Cloudflare, c4: system, ext: true, desc: "Tunnel, Worker, R2, Access, DNS, in the user's own account.", at: [2, 1]}
  - {id: vault, name: Password manager, c4: system, ext: true, desc: Optional. Prints the admin or minter token on request., at: [1, 2]}
relations:
  - {from: owner, to: handout, label: "Publishes, manages", via: [[1, 0]]}
  - {from: member, to: handout, label: "Joins, publishes", via: [[0.5, 2], [0.5, 1]]}
  - {from: recipient, to: cf, label: Opens a link, tech: HTTPS}
  - {from: handout, to: cf, label: "Sets up, serves through", tech: "REST, S3, tunnel"}
  - {from: handout, to: vault, label: Runs the token command, dashed: true}
```

## L2: Containers

```text
 ORIGIN MACHINE                         USER'S CLOUDFLARE ACCOUNT
 +------------------------------+       +----------------------------------+
 | Handout app --exec--> CLI    |--API->| DNS + route <host>/*             |
 |                        |     |       |   |                              |
 |  Keychain <------------+     |       |   v                              |
 |  ~/share  <------------+     |--S3-->| Worker v6 --GET--> R2 bucket     |
 |    ^                         |       |   |   |                          |
 |    | file_server             |       |   |   +-- M_<8hex> --> VPC       |
 |  Caddy <---- cloudflared ----|-dials>| Tunnel share-<host>    Service   |
 +------------------------------+       +---------------------------|------+
 MEMBER MACHINE                                                     |
 +------------------------------+       member tunnel, no hostname  |
 | CLI, ~/share, Caddy <- cloudflared <-----------------------------+
 +------------------------------+
 site/ : a static landing page. It shares no code or data with the rest.
```

A plain tunnel profile uses only Caddy, cloudflared and the tunnel. Turning R2 on adds the Worker and the bucket on the same hostname. Turning members on adds one VPC Service and one `M_<8hex>` binding per machine member, 20 at most.

```uml
id: c4-containers
type: c4
view: container
title: Containers
level: L2
boundaries:
  - {id: mac, name: Origin machine, kind: system, tone: blue}
  - {id: acct, name: "User's Cloudflare account", kind: account, tone: gray}
  - {id: mem, name: Member machine, kind: system, tone: violet}
elements:
  - {id: bar, name: Handout app, c4: container, tech: "SwiftUI, AppKit", desc: Menu bar app. Runs the CLI for every read and write., boundary: mac, at: [0, 0], zoom: c4-bar-components}
  - {id: cli, name: handout CLI, c4: container, tech: bash, desc: One file. Also carries the Worker source., boundary: mac, at: [0, 1], zoom: c4-cli-components}
  - {id: store, name: "~/share and config", c4: db, tech: files, desc: "index.tsv, pub/, ops/, r2-own.", boundary: mac, at: [0, 2], zoom: data-local}
  - {id: keys, name: Keychain, c4: db, tech: macOS, desc: Tunnel and publisher tokens., boundary: mac, at: [1, 0]}
  - {id: caddy, name: Caddy, c4: container, tech: "127.0.0.1:<port>", desc: Serves listed rows only., boundary: mac, at: [1, 2]}
  - {id: cfd, name: cloudflared, c4: container, tech: Go, desc: Dials out. No inbound port., boundary: mac, at: [1, 3]}
  - {id: r2, name: R2 bucket, c4: db, tech: "private, S3", desc: "Records, bytes, registry, invites.", boundary: acct, at: [3, 1], zoom: data}
  - {id: worker, name: Tenant Worker v6, c4: container, tech: JavaScript, desc: "Serves cloud links, passes or binds the rest.", boundary: acct, at: [3, 2], zoom: sm-worker}
  - {id: tunnel, name: "Tunnel share-<host>", c4: container, tech: Cloudflare Tunnel, desc: The origin's only way in., boundary: acct, at: [3, 3]}
  - {id: access, name: Access apps, c4: container, tech: Zero Trust, desc: One per gated link., boundary: acct, at: [4, 1]}
  - {id: hits, name: HITS dataset, c4: db, tech: Analytics Engine, desc: Cloud link hits only., boundary: acct, at: [4, 2]}
  - {id: vpc, name: VPC Service, c4: container, tech: Workers VPC, desc: One per machine member., boundary: acct, at: [4, 3]}
  - {id: mcfd, name: Member cloudflared, c4: container, tech: Go, desc: A tunnel with no hostname., boundary: mem, at: [4, 5]}
  - {id: mcaddy, name: Member Caddy, c4: container, tech: "127.0.0.1:<port>", desc: The member's listed rows., boundary: mem, at: [3, 5]}
  - {id: mcli, name: "handout CLI (role=member)", c4: container, tech: bash, desc: "Own links, hourly reconcile.", boundary: mem, at: [2, 5]}
  - {id: site, name: "site/", c4: container, tech: static HTML, desc: Landing page. Stands alone., at: [0, 5], tone: gray}
relations:
  - {from: bar, to: cli, label: Runs, tech: argv}
  - {from: cli, to: store, label: "Rows, bytes"}
  - {from: cli, to: keys, label: Reads tokens, via: [[0.5, 1], [0.5, 0]]}
  - {from: caddy, to: store, label: file_server}
  - {from: cfd, to: caddy, label: Proxies}
  - {from: cfd, to: tunnel, label: Dials out}
  - {from: cli, to: r2, label: "Records, bytes", tech: S3}
  - {from: worker, to: r2, label: "GET m/, o/"}
  - {from: worker, to: tunnel, label: "pass()"}
  - {from: worker, to: hits, label: Counts}
  - {from: worker, to: access, label: JWT keys, dashed: true, via: [[3.5, 2], [3.5, 1]]}
  - {from: worker, to: vpc, label: "M_<8hex>", via: [[3.5, 2], [3.5, 3]]}
  - {from: vpc, to: mcfd, label: Member tunnel}
  - {from: mcfd, to: mcaddy, label: Proxies}
  - {from: mcli, to: mcaddy, label: "Caddyfile, reload"}
```

## L2: CLI and Worker components

`bin/handout` is one file, so a component here is a group of functions with one owner. The Worker source sits inside it and is deployed by `setup` and, unchanged, by the member verbs.

```uml
id: c4-cli-components
type: c4
view: component
title: CLI and Worker components
level: L2
boundaries:
  - {id: cli, name: bin/handout, kind: container, tone: blue}
  - {id: wk, name: Worker v6 source, kind: container, tone: gray}
elements:
  - {id: verbs, name: Verb dispatch, c4: component, tech: bash, desc: "--profile, then one function per verb.", boundary: cli, at: [0, 0]}
  - {id: role, name: Config and role, c4: component, tech: "config_put, profile_role", desc: Each writer owns a fixed key set., boundary: cli, at: [1, 0]}
  - {id: state, name: State and codes, c4: component, tech: "cmd_state, code_table", desc: "schema 1, codes_v 1. Read-only.", boundary: cli, at: [2, 0]}
  - {id: links, name: Links, c4: component, tech: "cmd_add, cmd_rm, cmd_prune", desc: "Stage, publish, refresh, expire.", boundary: cli, at: [0, 1]}
  - {id: gate, name: Access gate, c4: component, tech: "pending_state, access_sweep", desc: "App first, probe, then publish.", boundary: cli, at: [1, 1]}
  - {id: serve, name: Serve, c4: component, tech: "cmd_serve, write_caddyfile", desc: "Caddy, cloudflared, hourly prune.", boundary: cli, at: [2, 1]}
  - {id: setup, name: Setup and migrate, c4: component, tech: "cmd_setup, cmd_migrate", desc: "Tunnel, R2, alias, move, teardown.", boundary: cli, at: [0, 2]}
  - {id: ops, name: Step journal, c4: component, tech: "op_begin, op_step, op_done", desc: A die leaves a rerun line., boundary: cli, at: [1, 2]}
  - {id: rec, name: Reconcile, c4: component, tech: "r2_reconcile, _member", desc: Own pointers only., boundary: cli, at: [2, 2]}
  - {id: memb, name: Member registry, c4: component, tech: "member_can, reg_status", desc: The one gate for a status write., boundary: cli, at: [0, 3]}
  - {id: lease, name: Lease and invite, c4: component, tech: "lease_take, invite_seal", desc: "lock/admin, sealed i/ bundle.", boundary: cli, at: [1, 3]}
  - {id: s3, name: R2 client, c4: component, tech: "r2_call, r2_min_guard", desc: "Signed S3 calls, conditional writes.", boundary: cli, at: [2, 3]}
  - {id: route, name: "route()", c4: component, tech: JS, desc: "Alias, host, redeem, path guards.", boundary: wk, at: [4, 0]}
  - {id: decide, name: "decide()", c4: component, tech: JS, desc: "v:1, v:2 or v:3, expiry, pause.", boundary: wk, at: [4, 1]}
  - {id: redeem, name: "redeem()", c4: component, tech: JS, desc: "Claim i/<hash>, then delete it.", boundary: wk, at: [4, 2]}
  - {id: bucket, name: R2 bucket, c4: db, tech: S3, at: [4, 3], tone: gray}
relations:
  - {from: verbs, to: role, label: Loads}
  - {from: role, to: state, label: "role, tier"}
  - {from: verbs, to: links, label: Calls}
  - {from: links, to: gate, label: "--access"}
  - {from: gate, to: serve, label: "Row, reload"}
  - {from: setup, to: ops, label: Journals}
  - {from: rec, to: s3, label: "LIST, GET, PUT"}
  - {from: memb, to: lease, label: Under the lease}
  - {from: lease, to: s3, label: If-Match}
  - {from: s3, to: bucket, label: HTTPS}
  - {from: route, to: decide, label: id path}
  - {from: route, to: redeem, label: "/_share/redeem", via: [[3.5, 0], [3.5, 2]]}
  - {from: redeem, to: bucket, label: "Claim, delete", via: [[4.5, 2], [4.5, 3]]}
```

## L2: Handout app components

The app is a thin shell. Pure value types in `HandoutBarCore` hold the rules, so tests drive whole machines without a window. Only `CLI` starts a `handout` process, always with an argv array. Keys typed into a sheet live in the environment of that one child.

```uml
id: c4-bar-components
type: c4
view: component
title: Handout app components
level: L2
boundaries:
  - {id: ui, name: "HandoutBar (AppKit, SwiftUI)", kind: container, tone: green}
  - {id: core, name: "HandoutBarCore (rules, no UI)", kind: container, tone: blue}
elements:
  - {id: status, name: StatusItemController, c4: component, tech: main thread, desc: "Status item, 60 s poll, wake.", boundary: ui, at: [0, 0]}
  - {id: pop, name: "PopoverController, PopoverStore", c4: component, tech: "@MainActor", desc: "Window, hotkey, 250 ms clock.", boundary: ui, at: [0, 1]}
  - {id: links, name: AllLinksStore, c4: component, tech: "@MainActor", desc: "All links window, bulk remove.", boundary: ui, at: [0, 2]}
  - {id: settings, name: "SettingsStore, MembersStore", c4: component, tech: "@MainActor", desc: "Sheets, flows, roster.", boundary: ui, at: [0, 3]}
  - {id: setupw, name: SetupWindowModel, c4: component, tech: main thread, desc: First-run setup job., boundary: ui, at: [0, 4]}
  - {id: gate, name: RefreshGate, c4: component, tech: value type, desc: One read at a time., boundary: core, at: [2, 0]}
  - {id: reducer, name: PopoverState, c4: component, tech: pure reducer, desc: "Mode, undo, publishing, footer.", boundary: core, at: [2, 1]}
  - {id: queue, name: MutationQueue, c4: component, tech: actor, desc: "One write verb at a time, in order.", boundary: core, at: [2, 2]}
  - {id: flow, name: FlowRunner, c4: component, tech: NSLock, desc: "Multi-step verbs, SHARE_PROGRESS=1.", boundary: core, at: [2, 3]}
  - {id: snap, name: "Snapshot, MenuModel", c4: component, tech: value types, desc: "Decode, fold failures, derive.", boundary: core, at: [3, 0]}
  - {id: cli, name: CLI, c4: component, tech: "Process, argv", desc: "Finds handout, runs it, TERM then KILL.", boundary: core, at: [3, 2]}
  - {id: journal, name: JournalRun, c4: component, tech: value type, desc: Checks a rerun argv before it runs., boundary: core, at: [3, 4]}
  - {id: handout, name: handout CLI, c4: system, desc: "profiles --json, state, verbs.", at: [4, 2], tone: gray}
relations:
  - {from: status, to: gate, label: request}
  - {from: gate, to: snap, label: profiles read}
  - {from: pop, to: reducer, label: "send(event)"}
  - {from: reducer, to: queue, label: ".run(argv)"}
  - {from: links, to: queue, label: bulk rm}
  - {from: settings, to: flow, label: start a flow}
  - {from: setupw, to: cli, label: setup job, via: [[2.5, 4], [2.5, 2.6]]}
  - {from: queue, to: cli, label: serial}
  - {from: flow, to: cli, label: "spawn, stop", via: [[3, 3]]}
  - {from: journal, to: flow, label: rerun argv, dashed: true, via: [[3, 3.5], [2, 3.5]]}
  - {from: snap, to: cli, label: coalesced}
  - {from: cli, to: handout, label: exec}
```

## L2: Deployment

```text
 YOUR MAC OR LINUX BOX (origin)        CLOUDFLARE EDGE, YOUR ACCOUNT
   launchd foundation.d.share*           Worker share-<host>, route <host>/*
     handout serve                       R2 bucket (private)
       |- caddy       127.0.0.1:8787     Tunnel share-<host> --> 127.0.0.1:8787
       |- cloudflared metrics :8788      Tunnel + VPC Service share-<host>-<8hex>
       `- prune, once an hour            Access apps, Analytics Engine, DNS
   Handout.app (macOS only)
 A MEMBER'S MAC
   the same serve tree, role=member, reconcile with its own Keychain key
 HOMEBREW TAP: formula handout, cask handout
```

No machine opens an inbound port: both tunnels dial out. The login service is launchd on macOS and systemd --user on Linux; members need a Mac, because their keys live in the Keychain. Labels, paths and object names keep the old product name `share`; renaming one breaks live installs.

```uml
id: c4-deployment
type: c4
view: deployment
title: Deployment (tenant with R2 and members)
level: L2
boundaries:
  - {id: origin, name: Origin machine, kind: system, tone: blue}
  - {id: edge, name: Cloudflare account, kind: account, tone: gray}
  - {id: member, name: "Member's Mac", kind: system, tone: violet}
elements:
  - {id: app, name: Handout.app, c4: node, tech: "macOS, cask handout", desc: Optional., boundary: origin, at: [0, 0]}
  - {id: svc, name: "launchd foundation.d.share*", c4: node, tech: handout serve, desc: "Caddy, cloudflared, hourly prune.", boundary: origin, at: [0, 1]}
  - {id: disk, name: "~/share, ~/.config/share", c4: node, tech: files, desc: "Tokens in the Keychain, or in files with mode 600.", boundary: origin, at: [0, 2]}
  - {id: wk, name: "Worker share-<host>", c4: node, tech: "route <host>/*", desc: "VERSION 6, PAUSED, M_<8hex>.", boundary: edge, at: [2, 0]}
  - {id: tun, name: "Tunnel share-<host>", c4: node, tech: "CNAME, ingress rule 0", desc: "To 127.0.0.1:<port>.", boundary: edge, at: [2, 1]}
  - {id: bucket, name: R2 bucket, c4: node, tech: private, desc: One per tenant., boundary: edge, at: [2, 2]}
  - {id: mtun, name: "VPC Service and tunnel", c4: node, tech: "share-<host>-<8hex>", desc: "No hostname, no ingress rule.", boundary: edge, at: [3, 0]}
  - {id: acc, name: "Access, Analytics, DNS", c4: node, tech: account services, boundary: edge, at: [3, 2]}
  - {id: msvc, name: "launchd foundation.d.share*", c4: node, tech: handout serve, desc: "role=member, own tunnel token.", boundary: member, at: [5, 0]}
  - {id: mdisk, name: "~/share, Keychain", c4: node, tech: files, desc: Machine links are served from this disk., boundary: member, at: [5, 1]}
relations:
  - {from: app, to: svc, label: "start, stop"}
  - {from: svc, to: disk, label: Serves}
  - {from: svc, to: tun, label: Dials out, tech: cloudflared}
  - {from: wk, to: tun, label: "pass()"}
  - {from: wk, to: mtun, label: Binding}
  - {from: wk, to: bucket, label: "GET, claim", via: [[1.5, 0], [1.5, 2]]}
  - {from: wk, to: acc, label: "JWT keys, hits", dashed: true, via: [[2.5, 0], [2.5, 2]]}
  - {from: msvc, to: mtun, label: Dials out, tech: cloudflared}
  - {from: msvc, to: mdisk, label: Serves}
```

## L3: Data on the machine

`config` is key=value lines; each writer owns a fixed key set and keeps every other line. `state` is computed on each read and never stored. `.health` holds the last token, Worker and marker checks, never a secret. `member_mode` (machine or cloud) is a different key from `mode` (the tunnel mode).

```uml
id: data-local
type: erd
title: Config, rows and the state output
level: L3
caption: "A crow's foot marks the many side, a circle marks zero or optional, double bars mark exactly one. PK is the key, FK points at another record."
tables:
  - name: config
    at: [0, 0]
    cols: [[hostname, PK], [tunnel_id, NULL], [tunnel_name, NULL], [auth, NULL], [token_cmd, NULL], [hosts], [port], [zone], [mode, NULL], [backend, NULL], [bucket, NULL], [r2_endpoint, NULL], [r2_key_id, NULL], [storage_default, NULL], [aliases, NULL], [ttl, NULL], [migrated, NULL], [api_token_cmd, NULL], [r2_token_cmd, NULL], [admin_token_cmd, NULL], [minter_token_cmd, NULL], [token_expires, NULL], [members, NULL], [role, NULL], [member_id, NULL], [member_mode, NULL]]
  - name: state (schema 1)
    at: [1, 0]
    cols: [[schema = 1], [codes_v = 1], [state], [ready], [mode], [host, NULL], [hosts], [serves_here], [service], [role], [tier, NULL], [tier_drift, NULL], ["serve {phase, reason}"], [token, NULL], [compat, NULL], [member, NULL], ["ops []"], [r2], [storage_default, NULL], [access_pending], [access_inflight], [access_bad], [cloud_error, NULL], [cloud_error_code, NULL], [cloud_more, NULL], [skipped, NULL]]
  - name: "state.shares[] row"
    at: [2, 0]
    cols: [[id, PK], [name], [url], [kind], [own_host, NULL], [expires], [access, NULL], [storage], [type], [by], [origin, NULL], [link_state], [reason, NULL]]
  - name: index.tsv row
    at: [0, 1]
    cols: [[id, PK], [name], [src], [added], [exp], [opts]]
  - name: access-pending line
    at: [1, 1]
    cols: [[id, FK], ["app (uuid or -:nonce)"], [owner pid], [owner start], [created]]
  - name: r2-own line
    at: [2, 1]
    cols: [[id, FK], [prefix], [src]]
  - name: "ops/<verb>.<pid>.json"
    at: [0, 2]
    cols: [[verb, PK], [pid, PK], [v = 1], [step], [of], [name], [start], [started], [id, NULL], [rerun], [rerun_argv], [rollback, NULL], [rollback_argv, NULL]]
  - name: .serve-exit
    at: [1, 2]
    cols: [[code], [at]]
  - name: .health
    at: [2, 2]
    cols: [[token, NULL], [worker, NULL], [marker, NULL]]
rels:
  - {from: config, to: index.tsv row, cardinality: "1:N"}
  - {from: config, to: state (schema 1), cardinality: "1:1", label: computed}
  - {from: state (schema 1), to: "state.shares[] row", cardinality: "1:N"}
  - {from: index.tsv row, to: access-pending line, cardinality: "1:0..1", label: gated}
```

## L3: Data in the bucket

One key `m/<id>` holds exactly one of v:1, v:2 or v:3. A member id is never reused: `u/purged.json` keeps the ids of purged members. Every shape on this sheet is a one-way door, because an older CLI or a deployed Worker reads it. The wire table near the end of this page lists the headers, the bindings and the invite format.

```uml
id: data
type: erd
title: Bucket records
level: L3
caption: "A crow's foot marks the many side, a circle marks zero or optional, double bars mark exactly one. PK is the key, FK points at another record."
tables:
  - name: share.json marker
    at: [0, 0]
    cols: [[host, PK], [v = 1], [aliases, NULL], [members, NULL], [min_cli, NULL]]
  - name: "m/<id> pointer v:2"
    at: [1, 0]
    cols: [[id, PK], [v = 2], [storage = machine], [name], [by], [added], [expires], [opts], [type], [own_host, NULL]]
  - name: "m/<id> cloud record v:1"
    at: [2, 0]
    cols: [[id, PK], [v = 1], [name], [src], [added], [expires], [opts], [prefix, FK], [by], [type], [aud, NULL], [origin, NULL]]
  - name: "o/<id>.<nonce8>/ bytes"
    at: [3, 0]
    cols: [[prefix, PK], [path], [body]]
  - name: "u/<member_id>.json"
    at: [0, 1]
    cols: [[member_id, PK], [v = 1], [name], [mode], [status], [prev_status, NULL], [step, NULL], [step_name, NULL], [rotation], [tunnel_id, NULL], [tunnel_name, NULL], [vpc_service_id, NULL], [port, NULL], ["token {id, name, expires_on}"], [token_unreachable_until, NULL], ["invite {hash, expires}", NULL], [by], [added], [joined, NULL], [updated]]
  - name: "m/<id> pointer v:3"
    at: [1, 1]
    cols: [[id, PK], [v = 3], [storage = machine], [origin, FK], [name], [by], [added], [expires], [opts], [type]]
  - name: "t/<id> tombstone"
    at: [2, 1]
    cols: [[id, PK], [v = 1], [origin, FK], [by], [at]]
  - name: u/purged.json
    at: [3, 1]
    cols: [[member ids]]
  - name: "i/<invite hash>"
    at: [0, 2]
    cols: [[hash, PK], [v = 1], [member_id, FK], [expires], [sealed, NULL], [mac, NULL], [claimed, NULL]]
  - name: lock/admin lease
    at: [1, 2]
    cols: [[v = 1], [holder], [verb], [member], [step], [taken]]
rels:
  - {from: "m/<id> pointer v:2", to: "m/<id> cloud record v:1", cardinality: "0..1:0..1", label: one or other}
  - {from: "m/<id> cloud record v:1", to: "o/<id>.<nonce8>/ bytes", cardinality: "1:1", label: prefix}
  - {from: "u/<member_id>.json", to: "m/<id> pointer v:3", cardinality: "1:N", label: origin}
  - {from: "m/<id> pointer v:3", to: "t/<id> tombstone", cardinality: "0..1:0..1", label: revoked}
  - {from: "u/<member_id>.json", to: "i/<invite hash>", cardinality: "1:0..1", label: one live code}
```

## L3: Solo publish

A plain tunnel profile skips steps 3, 4, 6 and 7. With R2 on, the pointer is written before any byte is served, so the Worker passes the id to the tunnel from the first request. The row and the Caddy reload come last, under the index lock.

```uml
id: seq-add
type: sequence
title: Solo publish on the origin
level: L3
participants:
  - {name: Creator, tone: blue}
  - {name: handout CLI, tone: blue}
  - {name: "~/share", tone: blue}
  - {name: R2 bucket, tone: gray}
  - {name: Caddy, tone: blue}
messages:
  - {from: Creator, to: handout CLI, text: handout add report.pdf, kind: call}
  - {from: handout CLI, to: handout CLI, text: draw a random id, kind: call}
  - {from: handout CLI, to: R2 bucket, text: "R2 on: GET m/<id>, LIST o/<id>.", kind: call}
  - {from: R2 bucket, to: handout CLI, text: "404, empty: the id is free", kind: return}
  - {from: handout CLI, to: "~/share", text: "stage the copy, open the add journal", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "R2 on: PUT m/<id> v:2, If-None-Match *", kind: call}
  - {from: R2 bucket, to: handout CLI, text: "200 (412: new id, 5 tries)", kind: return}
  - {from: handout CLI, to: "~/share", text: "move bytes to pub/<id>", kind: call}
  - {from: handout CLI, to: "~/share", text: "index lock, append the row", kind: call}
  - {from: handout CLI, to: Caddy, text: "write Caddyfile, reload", kind: call}
  - {from: handout CLI, to: Creator, text: "B01: prints the link even if the reload failed", kind: return, tone: amber}
```

## L3: A visit

The Worker answers every request on an R2-on hostname. A cloud record is served from the bucket. A v:2 pointer, a miss or a path that is not an id passes to the tunnel. A failed or slow bucket read counts as a miss, so it also passes. Passed answers are never counted as hits.

```uml
id: seq-visit
type: sequence
title: Recipient opens a link (R2 on)
level: L3
participants:
  - {name: Recipient, tone: gray}
  - {name: Worker, tone: gray}
  - {name: R2 bucket, tone: gray}
  - {name: Tunnel, tone: gray}
  - {name: Origin Caddy, tone: blue}
messages:
  - {from: Recipient, to: Worker, text: "GET /<id>/file", kind: call}
  - {from: Worker, to: Worker, text: "alias 301, host, path guards", kind: call}
  - {from: Worker, to: R2 bucket, text: "get m/<id> (2 s cap)", kind: call}
  - {from: R2 bucket, to: Worker, text: record or absent, kind: return}
  - {from: Worker, to: Worker, text: "v:1: valid, not expired, JWT if gated", kind: call}
  - {from: Worker, to: R2 bucket, text: "v:1: get o/<id>.<nonce8>/file", kind: call}
  - {from: R2 bucket, to: Worker, text: bytes, kind: return}
  - {from: Worker, to: Recipient, text: "v:1: 200, no-store, hit counted", kind: return}
  - {from: Worker, to: Tunnel, text: "v:2 or miss: pass()", kind: call}
  - {from: Tunnel, to: Origin Caddy, text: "cloudflared, 127.0.0.1:<port>", kind: call}
  - {from: Origin Caddy, to: Worker, text: "pub/<id>/file", kind: return}
  - {from: Worker, to: Recipient, text: "that answer, or the 503 offline page", kind: return}
```

## L3: Invite a member

`member add` runs under the admin lease and in the one write order: intent, Cloudflare, final. The record notes the invite hash before the sealed object exists. A die leaves `adding`; the rerun deletes the old token and mints a new one, so an older code can never open a live token.

```uml
id: seq-member-add
type: sequence
title: member add (machine mode)
level: L3
participants:
  - {name: Team owner, tone: blue}
  - {name: handout CLI, tone: blue}
  - {name: R2 bucket, tone: gray}
  - {name: Cloudflare API, tone: gray}
messages:
  - {from: Team owner, to: handout CLI, text: "member add ana", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT lock/admin, If-None-Match *", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT u/<id> status=adding", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "minter: delete the old token, mint a new one", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "tunnel with no hostname, connector token", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "VPC Service to 127.0.0.1:<port>", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "B10: Worker version tested only here", kind: call, tone: amber}
  - {from: handout CLI, to: Cloudflare API, text: "deploy: settings carried, plus M_<8hex>", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT u/<id> invite hash, If-Match", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT i/<hash>, sealed bundle", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT u/<id> status=invited", kind: call}
  - {from: handout CLI, to: R2 bucket, text: DELETE lock/admin, kind: call}
  - {from: handout CLI, to: Team owner, text: "join line with the code, shown once", kind: return}
```

## L3: Join with a code

The CLI sends the hash, never the code. The Worker checks the expiry on its own clock, claims the object with a conditional write, then deletes it, so only one redeem wins. The version and port checks run after the redeem, because both values sit inside the sealed bundle.

```uml
id: seq-join
type: sequence
title: "join <host> <code> (redeem once)"
level: L3
participants:
  - {name: Invited member, tone: violet}
  - {name: handout CLI, tone: violet}
  - {name: Worker, tone: gray}
  - {name: R2 bucket, tone: gray}
  - {name: "Caddy, cloudflared", tone: violet}
messages:
  - {from: Invited member, to: handout CLI, text: "join <host> <code>", kind: call}
  - {from: handout CLI, to: Worker, text: "POST /_share/redeem, hash only", kind: call}
  - {from: Worker, to: R2 bucket, text: "get i/<hash>, check expiry", kind: call}
  - {from: Worker, to: R2 bucket, text: "claim (etag), then delete", kind: call}
  - {from: Worker, to: handout CLI, text: "sealed, mac", kind: return}
  - {from: handout CLI, to: handout CLI, text: "check the MAC, unseal", kind: call}
  - {from: handout CLI, to: handout CLI, text: "min_cli, tools, port (B07: code already spent)", kind: call, tone: amber}
  - {from: handout CLI, to: handout CLI, text: "two Keychain items, then config", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT u/<id> status=joining, If-Match", kind: call}
  - {from: handout CLI, to: "Caddy, cloudflared", text: start the service, kind: call}
  - {from: handout CLI, to: Worker, text: "probe link: 3 good answers in a row", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "PUT u/<id> prev_status, else active", kind: call}
  - {from: handout CLI, to: Invited member, text: joined, kind: return}
```

## L3: Pause, rotate, renew, adopt

These four verbs share one frame: lease, intent, change, final, release. Pause and resume move one suffix in or out of `PAUSED`. Rotate replaces the tunnel, the service and the token, and the binding name stays. Renew moves the token's expiry in place. Adopt registers a token that this minter already made; it writes no intent and deploys nothing.

```uml
id: seq-member-maintain
type: sequence
title: "member pause, rotate, renew and adopt"
level: L3
participants:
  - {name: Team owner, tone: blue}
  - {name: handout CLI, tone: blue}
  - {name: R2 bucket, tone: gray}
  - {name: Cloudflare API, tone: gray}
messages:
  - {from: Team owner, to: handout CLI, text: "member pause ana", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "lease, u/<id> status=pausing", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "deploy: suffix into PAUSED", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "status=paused, release", kind: call}
  - {from: Team owner, to: handout CLI, text: "member rotate ana", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "lease, status=rotating, keep prev_status", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "new tunnel and service, name -r<n>", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "deploy: M_<8hex> to the new service", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "delete the old ones, replace the token", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "new i/<hash>, status=invited, release", kind: call}
  - {from: handout CLI, to: Team owner, text: "new code; the join restores prev_status", kind: return}
  - {from: Team owner, to: handout CLI, text: "member renew ana", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "token expires_on moved in place", kind: call}
  - {from: Team owner, to: handout CLI, text: "member adopt bo --token-id <id>", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "check the scope, rename the token", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "create u/<id>, mode cloud, active", kind: call}
```

## L3: Remove a member

Removal cuts routing first: the deploy without the binding makes every machine link of that member 404 before any object is deleted. Bytes on the member's machine are never touched from outside.

```uml
id: seq-member-rm
type: sequence
title: member rm
level: L3
participants:
  - {name: Team owner, tone: blue}
  - {name: handout CLI, tone: blue}
  - {name: R2 bucket, tone: gray}
  - {name: Cloudflare API, tone: gray}
messages:
  - {from: Team owner, to: handout CLI, text: member rm ana, kind: call}
  - {from: handout CLI, to: R2 bucket, text: "lease, u/<id> status=removing", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "deploy without M_<8hex>, off PAUSED", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: delete the VPC Service, kind: call}
  - {from: handout CLI, to: Cloudflare API, text: "delete connections, then the tunnel", kind: call}
  - {from: handout CLI, to: Cloudflare API, text: delete the publisher token, kind: call}
  - {from: handout CLI, to: R2 bucket, text: "each v:3 of this origin: PUT t/<id>, DELETE m/<id>", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "cloud links: keep, or delete if asked", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "delete every i/ naming this member", kind: call}
  - {from: handout CLI, to: R2 bucket, text: "status=removed, release the lease", kind: call}
  - {from: handout CLI, to: Team owner, text: removed, kind: return}
```

## L3: A visit to a member's link

The request never touches the origin's tunnel. The Worker strips the Access headers itself, because a binding passes headers through unchanged. A live row also carries a WebSocket upgrade. The spike measured 150 to 350 ms for the extra hop.

```uml
id: seq-visit-member
type: sequence
title: Recipient opens a member's link
level: L3
participants:
  - {name: Recipient, tone: gray}
  - {name: Worker, tone: gray}
  - {name: R2 bucket, tone: gray}
  - {name: VPC Service, tone: gray}
  - {name: Member Caddy, tone: violet}
messages:
  - {from: Recipient, to: Worker, text: "GET /<id>/file", kind: call}
  - {from: Worker, to: R2 bucket, text: "get m/<id>", kind: call}
  - {from: R2 bucket, to: Worker, text: "v:3 {origin}", kind: return}
  - {from: Worker, to: Worker, text: "past expires: 404", kind: call}
  - {from: Worker, to: Worker, text: "suffix in PAUSED: 503 paused", kind: call}
  - {from: Worker, to: Worker, text: "no M_<8hex> binding: 404", kind: call}
  - {from: Worker, to: VPC Service, text: "env.M_<8hex>.fetch(), no Access headers", kind: call}
  - {from: VPC Service, to: Member Caddy, text: "member tunnel, listed rows only", kind: call}
  - {from: Member Caddy, to: Worker, text: "answer with X-Share-Served", kind: return}
  - {from: Worker, to: Worker, text: "header missing or 10 s: offline", kind: call}
  - {from: Worker, to: Recipient, text: "the answer, or a generic 503", kind: return}
```

## L3: Revoke and reconcile

The owner cannot reach a member's disk. The tombstone plus the pointer delete makes the link 404 at once. The member's next hourly reconcile flags the row, drops the Caddy handle and deletes the tombstone. The bytes wait for the member's own `rm` or the row's expiry.

```uml
id: seq-revoke
type: sequence
title: "Owner revokes a member's link, member reconciles"
level: L3
participants:
  - {name: Team owner, tone: blue}
  - {name: Owner CLI, tone: blue}
  - {name: R2 bucket, tone: gray}
  - {name: Member CLI, tone: violet}
  - {name: Member Caddy, tone: violet}
messages:
  - {from: Team owner, to: Owner CLI, text: "handout rm <id>", kind: call}
  - {from: Owner CLI, to: R2 bucket, text: "GET m/<id>: v:3, other origin", kind: call}
  - {from: Owner CLI, to: R2 bucket, text: "PUT t/<id>, If-None-Match *", kind: call}
  - {from: Owner CLI, to: R2 bucket, text: "DELETE m/<id>, GET proves 404", kind: call}
  - {from: Owner CLI, to: Team owner, text: "revoked; bytes stay", kind: return}
  - {from: Member CLI, to: R2 bucket, text: "hourly: own u/ record, LIST m/, then t/", kind: call}
  - {from: R2 bucket, to: Member CLI, text: "t/<id> present, m/<id> absent", kind: return}
  - {from: Member CLI, to: Member CLI, text: "row: revoked, revoked_by", kind: call}
  - {from: Member CLI, to: Member Caddy, text: "drop the handle, reload", kind: call}
  - {from: Member CLI, to: R2 bucket, text: "DELETE t/<id>", kind: call}
```

## L3: Handout app drop to link

A drop becomes one `handout add` in the MutationQueue. Progress lines on stderr move the placeholder row. After the verb ends, a fresh profiles read goes through RefreshGate, so the list never shows a read that began before the add.

```uml
id: seq-bar-drop
type: sequence
title: "Handout app: drop, queue, CLI, refresh"
level: L3
participants:
  - {name: User, tone: green}
  - {name: PopoverStore, tone: green}
  - {name: MutationQueue, tone: blue}
  - {name: RefreshGate, tone: blue}
  - {name: handout CLI, tone: gray}
messages:
  - {from: User, to: PopoverStore, text: "drop file: dragEnter, drop", kind: call}
  - {from: PopoverStore, to: PopoverStore, text: "reducer adds a Publish row", kind: call}
  - {from: PopoverStore, to: MutationQueue, text: "run(add argv)", kind: call}
  - {from: MutationQueue, to: MutationQueue, text: wait for the job in front, kind: call}
  - {from: MutationQueue, to: handout CLI, text: "exec, SHARE_PROGRESS=1, SHARE_ERROR_JSON=1", kind: call}
  - {from: handout CLI, to: PopoverStore, text: "progress lines: publishStep", kind: async}
  - {from: handout CLI, to: MutationQueue, text: "exit code, link or error JSON", kind: return}
  - {from: MutationQueue, to: PopoverStore, text: result, kind: return}
  - {from: PopoverStore, to: RefreshGate, text: "request(fresh)", kind: call}
  - {from: RefreshGate, to: handout CLI, text: "profiles --json", kind: call}
  - {from: handout CLI, to: PopoverStore, text: new snapshot, kind: return}
  - {from: PopoverStore, to: PopoverStore, text: "F4: no printed link, guess from the new row", kind: call, tone: amber}
  - {from: PopoverStore, to: User, text: "link copied, toast", kind: return}
```

## L4: Profile role

A profile is exactly one role, worked out from its config; the first match wins. R4 lasts only for the admin's setup run and saves the same shape as R5. R6 is a stored flag (`migrated=`) and not an end state. R7 has two modes, machine and cloud. After `--no-r2` the Worker keeps `PASS=1` (B11), and `teardown` of R3 leaves the Worker and bucket. R0 again is the same state as R0. In `state.role`: R0 `none`, R1 `quick`, R2 `origin`, R3 `tenant_origin`, R4 and R5 `r2_profile`, R6 `migrated`, R7 `member`.

```uml
id: sm-profile
type: state
title: Profile role (R0 to R7)
level: L4
states:
  - {name: R0 none, initial: true, at: [0, 3]}
  - {name: R7 member, at: [1, 0], tone: violet}
  - {name: R1 quick, at: [1, 1], tone: blue}
  - {name: R2 origin, at: [1, 3], tone: blue}
  - {name: R3 tenant origin, at: [3, 3], tone: blue}
  - {name: R6 migrated, at: [1, 5], tone: gray}
  - {name: R4 r2 admin, at: [1, 6], tone: green}
  - {name: R5 r2 publisher, at: [3, 6], tone: green}
  - {name: R0 again, final: true, at: [5, 3], tone: gray}
transitions:
  - {from: R0 none, to: R7 member, event: "join <host> <code>", tone: violet, via: [[0, 0]]}
  - {from: R0 none, to: R1 quick, event: "setup --quick", via: [[0.5, 3], [0.5, 1]]}
  - {from: R0 none, to: R2 origin, event: "setup <host>"}
  - {from: R0 none, to: R4 r2 admin, event: "--backend r2", guard: "200 or 404", via: [[0, 6]]}
  - {from: R0 none, to: R5 r2 publisher, event: "setup --backend r2", guard: "settings 401 or 403", via: [[0, 6.5], [3, 6.5]]}
  - {from: R2 origin, to: R3 tenant origin, event: "setup --r2"}
  - {from: R3 tenant origin, to: R2 origin, event: "--no-r2, no alias (B11)", tone: amber}
  - {from: R2 origin, to: R6 migrated, event: "migrate --to T", guard: "no --host row"}
  - {from: R6 migrated, to: R2 origin, event: "setup <host>"}
  - {from: R4 r2 admin, to: R5 r2 publisher, event: config written}
  - {from: R7 member, to: R0 again, event: "leave (B02, B12)", tone: amber, via: [[5, 0]]}
  - {from: R1 quick, to: R0 again, event: teardown, via: [[4.5, 1], [4.5, 3]]}
  - {from: R2 origin, to: R0 again, event: teardown, via: [[1, 2], [4.5, 2], [4.5, 3]]}
  - {from: R3 tenant origin, to: R0 again, event: teardown, guard: not T2}
  - {from: R6 migrated, to: R0 again, event: teardown, via: [[4.5, 5], [4.5, 3]]}
  - {from: R5 r2 publisher, to: R0 again, event: teardown, via: [[5, 6]]}
```

## L4: Tenant tier

T2 is true when the config says `members=on` or the marker says `members:true`. A disagreement shows as `tier_drift`. While any member record or binding exists, every verb that could drop a binding is refused and writes nothing, and so is a `setup --force` that lowers the Worker version. `setup --r2` takes the bucket from `--bucket`.

```uml
id: sm-tenant
type: state
title: Tenant tier (T0 to T2)
level: L4
states:
  - {name: T0 R2 off, initial: true, at: [0, 0], tone: blue}
  - {name: T1 R2 on, at: [2, 0], tone: blue}
  - {name: T2 members on, at: [4, 0], tone: violet}
  - {name: refused (stays T2), at: [6, 0], tone: rose}
  - {name: marker half lost, at: [4, 2], tone: amber}
transitions:
  - {from: T0 R2 off, to: T1 R2 on, event: "setup --r2"}
  - {from: T1 R2 on, to: T0 R2 off, event: "setup --no-r2", guard: no alias}
  - {from: T1 R2 on, to: T2 members on, event: "setup --r2 --members", guard: "Worker equal, scopes, a yes"}
  - {from: T2 members on, to: T1 R2 on, event: "--no-members", guard: every record removed}
  - {from: T2 members on, to: refused (stays T2), event: "teardown, migrate, --no-r2", guard: members_present, tone: rose}
  - {from: T2 members on, to: marker half lost, event: "B06: setup --r2 rerun", guard: tenant has an alias, tone: amber}
  - {from: marker half lost, to: T2 members on, event: "setup --members again", tone: amber}
```

## L4: Serve phase

The phase is worked out on each read and never stored. `state.serve` shows the phase and a reason code. `starting` becomes `tunnel_down` after 30 seconds without an answer from cloudflared. The check asks cloudflared only, so a dead Caddy still reads `serving`.

```uml
id: sm-serve
type: state
title: Serve phase
level: L4
states:
  - {name: not_setup, initial: true, at: [0, 1], tone: gray}
  - {name: stopped, at: [1, 1]}
  - {name: elsewhere, at: [1, 3], tone: gray}
  - {name: starting, at: [2, 1], tone: blue}
  - {name: serving, at: [3, 1], tone: green}
  - {name: tunnel_down, at: [3, 3], tone: rose}
  - {name: failed, at: [2, 4], tone: rose}
  - {name: worker_down, at: [4, 1], tone: rose}
  - {name: "Caddy dead, reads serving", at: [4, 3], tone: amber}
transitions:
  - {from: not_setup, to: stopped, event: setup}
  - {from: stopped, to: elsewhere, event: "host not in hosts="}
  - {from: stopped, to: starting, event: "start, login"}
  - {from: starting, to: serving, event: "/ready answers"}
  - {from: starting, to: tunnel_down, event: 30 s}
  - {from: serving, to: tunnel_down, event: edge lost}
  - {from: tunnel_down, to: serving, event: "/ready again"}
  - {from: serving, to: stopped, event: stop, via: [[3, 0], [1, 0]]}
  - {from: tunnel_down, to: failed, event: "serve dies, any running phase", via: [[3, 4]]}
  - {from: failed, to: starting, event: start}
  - {from: serving, to: worker_down, event: "r2 profile: not 200"}
  - {from: worker_down, to: serving, event: "/healthz 200"}
  - {from: serving, to: "Caddy dead, reads serving", event: "B05: Caddy dies", tone: amber, via: [[3, 2], [4, 2]]}
```

## L4: Step journal

Every multi-step verb writes `ops/<verb>.<pid>.json` and names the step it is about to run. A die leaves the file, and `status`, `state.ops` and the Handout app show the rerun line. A rerun starts at step 1 and skips what is in place; `join` resumes at its step.

```uml
id: sm-op
type: state
title: Step journal (one multi-step verb)
level: L4
states:
  - {name: no journal, initial: true, at: [0, 0], tone: gray}
  - {name: running (step n), at: [2, 0], tone: blue}
  - {name: dead, at: [2, 2], tone: rose}
  - {name: refused, at: [0, 2], tone: rose}
  - {name: rolled back or finished, final: true, at: [4, 2], tone: gray}
  - {name: done, final: true, at: [4, 0], tone: green}
transitions:
  - {from: no journal, to: running (step n), event: op_begin}
  - {from: no journal, to: refused, event: op_begin, guard: "same verb alive: op_running", tone: rose}
  - {from: running (step n), to: done, event: op_done, guard: "also clears other dead journals"}
  - {from: running (step n), to: dead, event: "die, signal, kill"}
  - {from: dead, to: running (step n), event: "same verb again (B08: rerun drops --tenant)", tone: amber}
  - {from: dead, to: rolled back or finished, event: "prune, hourly loop", guard: add only}
```

## L4: Machine link

Caddy serves listed rows only, so bytes in `pub/` without a row are not reachable. A gated link keeps its bytes outside `pub/` until the login gate answers three probe rounds. A paused link's expiry clock keeps running. With R2 off there is no pointer step.

```uml
id: sm-machine-link
type: state
title: Machine link lifecycle
level: L4
states:
  - {name: STAGED, initial: true, at: [0, 0]}
  - {name: POINTER, at: [1, 0], tone: blue}
  - {name: PUBLISHED unlisted, at: [2, 0], tone: blue}
  - {name: GATING, at: [1, 1], tone: blue}
  - {name: REAPED, final: true, at: [3, 0], tone: rose}
  - {name: LISTED, at: [2, 2], tone: green}
  - {name: PAUSED (503), at: [0, 2], tone: gray}
  - {name: EXPIRED, at: [3, 2], tone: gray}
  - {name: REVOKED, at: [2, 4], tone: violet}
  - {name: MIGRATED, final: true, at: [0, 4], tone: gray}
  - {name: TRASHED, final: true, at: [3, 4], tone: rose}
transitions:
  - {from: STAGED, to: POINTER, event: "PUT m/<id>", guard: R2 on}
  - {from: POINTER, to: PUBLISHED unlisted, event: bytes to pub/}
  - {from: STAGED, to: PUBLISHED unlisted, event: bytes to pub/, guard: R2 off, via: [[0, -0.5], [2, -0.5]]}
  - {from: POINTER, to: GATING, event: "--access"}
  - {from: GATING, to: LISTED, event: 3 probe rounds, via: [[1, 1.5], [2, 1.5]]}
  - {from: GATING, to: REAPED, event: no gate in 900 s, via: [[3, 1]]}
  - {from: PUBLISHED unlisted, to: REAPED, event: "die, then prune"}
  - {from: PUBLISHED unlisted, to: LISTED, event: row appended}
  - {from: LISTED, to: PAUSED (503), event: member paused}
  - {from: PAUSED (503), to: LISTED, event: resumed}
  - {from: LISTED, to: EXPIRED, event: expiry passes}
  - {from: EXPIRED, to: TRASHED, event: "prune (B04: --host row stuck)", tone: amber}
  - {from: LISTED, to: REVOKED, event: "owner rm, member rm", tone: violet}
  - {from: REVOKED, to: TRASHED, event: "rm, expiry, leave"}
  - {from: LISTED, to: TRASHED, event: rm}
  - {from: LISTED, to: MIGRATED, event: migrate, via: [[2, 3], [0, 3]]}
```

## L4: Cloud link

One conditional PUT of the record publishes the link. Bytes go to a fresh prefix first, so nothing overwrites bytes in place. The Worker answers 404 at expiry; deleting the bytes needs a person to run `ls` or `prune`.

```uml
id: sm-cloud-link
type: state
title: Cloud link lifecycle
level: L4
states:
  - {name: STAGED, initial: true, at: [0, 0]}
  - {name: UPLOADED, at: [1, 0], tone: blue}
  - {name: PUBLISHED, at: [3, 0], tone: green}
  - {name: EXPIRED (404), at: [4, 0], tone: gray}
  - {name: APP PENDING, at: [1, 2], tone: blue}
  - {name: ENFORCED, at: [2, 2], tone: blue}
  - {name: DELETED, final: true, at: [4, 2], tone: rose}
  - {name: SWEPT, final: true, at: [1, 4], tone: rose}
transitions:
  - {from: STAGED, to: UPLOADED, event: "PUT o/ bytes"}
  - {from: UPLOADED, to: PUBLISHED, event: "PUT m/<id> v:1", guard: ungated}
  - {from: UPLOADED, to: PUBLISHED, event: "B15: PUT retried, link live, says failed", tone: amber, via: [[1, -0.5], [3, -0.5]]}
  - {from: UPLOADED, to: APP PENDING, event: access_create, guard: gated}
  - {from: APP PENDING, to: ENFORCED, event: 3 probe rounds}
  - {from: ENFORCED, to: PUBLISHED, event: "PUT v:1 with aud", via: [[3, 2]]}
  - {from: UPLOADED, to: SWEPT, event: "die, 412", via: [[1, 1], [0, 1], [0, 4]]}
  - {from: APP PENDING, to: SWEPT, event: gate fails}
  - {from: PUBLISHED, to: EXPIRED (404), event: expiry passes}
  - {from: EXPIRED (404), to: DELETED, event: "ls, prune"}
  - {from: PUBLISHED, to: DELETED, event: "rm, member rm", via: [[3.5, 0], [3.5, 2]]}
```

## L4: Access pending line

One line in `access-pending` tracks an Access app that no finished row backs yet. The line exists before the app does, so a die never leaks an app that nobody can find.

```uml
id: sm-access-pending
type: state
title: Access pending line
level: L4
states:
  - {name: no line, initial: true, at: [0, 0], tone: gray}
  - {name: intent, at: [1, 0], tone: blue}
  - {name: bound, at: [2, 0], tone: blue}
  - {name: published, final: true, at: [3, 0], tone: green}
  - {name: deferred, at: [0, 2], tone: gray}
  - {name: orphan, at: [1, 2], tone: rose}
  - {name: swept, final: true, at: [2, 2], tone: rose}
transitions:
  - {from: no line, to: intent, event: gated add starts}
  - {from: intent, to: bound, event: app created}
  - {from: bound, to: published, event: "add done, line dropped"}
  - {from: intent, to: orphan, event: owner died}
  - {from: bound, to: orphan, event: owner died, via: [[2, 1], [1.5, 1], [1.5, 1.5], [1, 1.5]]}
  - {from: no line, to: deferred, event: prune with no token}
  - {from: orphan, to: swept, event: "sweep: bytes, then app"}
  - {from: deferred, to: swept, event: sweep with a token, via: [[0, 2.5], [2, 2.5]]}
```

## L4: Member lifecycle

The status lives in `u/<member_id>.json` and changes only through `member_can`. This sheet shows the resting states; every admin edge passes through an intent state, drawn on the next sheet. EXPIRED and OFFLINE are derived and never stored. `prev_status` brings a paused member back paused after a rotate. `rotate` also runs from INVITED and joining, and `invite` from joining. INVITED again is the same state as INVITED.

```uml
id: sm-member
type: state
title: Member lifecycle
level: L4
states:
  - {name: none, initial: true, at: [0, 2], tone: gray}
  - {name: EXPIRED (derived), at: [1, 0], tone: gray}
  - {name: INVITED, at: [1, 2], tone: violet}
  - {name: joining, at: [2, 2], tone: violet}
  - {name: ACTIVE, at: [4, 2], tone: violet}
  - {name: OFFLINE (derived), at: [4, 0], tone: gray}
  - {name: PAUSED, at: [4, 4], tone: violet}
  - {name: LEFT, at: [5, 2], tone: violet}
  - {name: INVITED again, at: [6, 2], tone: violet}
  - {name: REMOVED, at: [5, 4], tone: rose}
  - {name: purged, final: true, at: [5, 5], tone: rose}
transitions:
  - {from: none, to: INVITED, event: member add}
  - {from: INVITED, to: EXPIRED (derived), event: invite expires, tone: gray}
  - {from: EXPIRED (derived), to: INVITED, event: member invite}
  - {from: INVITED, to: joining, event: "join <host> <code>"}
  - {from: joining, to: ACTIVE, event: probe passes, guard: not paused before}
  - {from: joining, to: PAUSED, event: probe passes, guard: prev_status paused, via: [[2, 4]]}
  - {from: none, to: ACTIVE, event: "member adopt (cloud)", via: [[0, 1], [3.5, 1], [3.5, 1.5], [4, 1.5]]}
  - {from: ACTIVE, to: INVITED, event: member rotate, via: [[4, 2.5], [1, 2.5]]}
  - {from: PAUSED, to: INVITED, event: member rotate, via: [[4, 4.5], [1, 4.5]]}
  - {from: ACTIVE, to: PAUSED, event: member pause}
  - {from: PAUSED, to: ACTIVE, event: member resume}
  - {from: ACTIVE, to: OFFLINE (derived), event: no connector, tone: gray}
  - {from: OFFLINE (derived), to: ACTIVE, event: connector back, tone: gray}
  - {from: ACTIVE, to: LEFT, event: leave}
  - {from: PAUSED, to: LEFT, event: leave, via: [[4.5, 4], [4.5, 2]]}
  - {from: LEFT, to: INVITED again, event: member invite}
  - {from: LEFT, to: REMOVED, event: "member rm (from any state)", tone: rose}
  - {from: REMOVED, to: purged, event: member purge}
```

## L4: Member intent and repair

One frame holds for every admin verb. The record states the intent, Cloudflare changes, and the record states the result. A die leaves the intent; the same verb resumes it. `member rm` wins over any other intent. `member sync` repairs pause drift and reports the rest.

```uml
id: sm-member-intent
type: state
title: "Member intent, rerun and repair"
level: L4
states:
  - {name: resting status, initial: true, at: [0, 1], tone: violet}
  - {name: "intent (adding, pausing, ...)", at: [2, 1], tone: blue}
  - {name: Cloudflare changed, at: [4, 1], tone: blue}
  - {name: new resting status, final: true, at: [4, 3], tone: violet}
  - {name: stuck in intent, at: [2, 3], tone: rose}
  - {name: "member_busy, nothing written", at: [0, 3], tone: rose}
  - {name: "removing (member rm wins)", at: [2, 5], tone: rose}
  - {name: repaired by member sync, at: [4, 5], tone: green}
transitions:
  - {from: resting status, to: "intent (adding, pausing, ...)", event: "reg_status, If-Match", guard: "lease held, member_can"}
  - {from: "intent (adding, pausing, ...)", to: Cloudflare changed, event: "deploy, token, tunnel"}
  - {from: Cloudflare changed, to: new resting status, event: "reg_status, lease released"}
  - {from: "intent (adding, pausing, ...)", to: stuck in intent, event: "die (B10: old Worker found here)", tone: amber}
  - {from: stuck in intent, to: "intent (adding, pausing, ...)", event: same verb again}
  - {from: stuck in intent, to: "member_busy, nothing written", event: another verb, tone: rose}
  - {from: stuck in intent, to: "removing (member rm wins)", event: member rm}
  - {from: stuck in intent, to: repaired by member sync, event: "pausing, resuming: deploy wins", via: [[3, 3], [3, 5]]}
```

## L4: Admin lease

Every admin verb that writes the registry holds `lock/admin` and renews it at each step. Its age comes from R2's `LastModified`. `member ls`, an owner's `rm <id>` of a member link, `--no-r2` and `teardown` take no lease; `setup --r2` takes it only on T2.

```uml
id: sm-lease
type: state
title: Admin lease (lock/admin)
level: L4
states:
  - {name: free, initial: true, at: [0, 0], tone: gray}
  - {name: held, at: [2, 0], tone: blue}
  - {name: stale, at: [2, 2], tone: gray}
  - {name: lease_held, final: true, at: [4, 0], tone: rose}
  - {name: lease_lost, final: true, at: [4, 2], tone: rose}
transitions:
  - {from: free, to: held, event: lease_take, guard: "If-None-Match *"}
  - {from: held, to: free, event: "release, exit trap"}
  - {from: held, to: lease_held, event: another verb waits 60 s, tone: rose}
  - {from: held, to: stale, event: "900 s, or holder dead here"}
  - {from: stale, to: held, event: "lease_take, If-Match"}
  - {from: stale, to: lease_lost, event: old holder renews, guard: "412 after a takeover", tone: rose}
```

## L4: Sealed invite

The CLI writes the object and the Worker redeems it once. The object key is the SHA-256 of `share-invite-id:` plus the code. A newer code, `member rm` or `member sync` past the expiry also deletes it.

```uml
id: sm-invite
type: state
title: "Sealed invite (i/<hash>)"
level: L4
states:
  - {name: none, initial: true, at: [0, 1], tone: gray}
  - {name: sealed, at: [1, 1], tone: violet}
  - {name: claimed, at: [3, 1], tone: blue}
  - {name: "redeemed, deleted (200)", final: true, at: [4, 1], tone: green}
  - {name: "expired, deleted (410)", final: true, at: [3, 2], tone: rose}
  - {name: "replaced, deleted", final: true, at: [3, 3], tone: gray}
  - {name: "spent, not deleted (503)", at: [4, 0], tone: rose}
  - {name: "unknown or used (404)", at: [0, 3], tone: rose}
transitions:
  - {from: none, to: sealed, event: "add, invite, rotate"}
  - {from: sealed, to: claimed, event: "POST redeem, etag matches"}
  - {from: claimed, to: "redeemed, deleted (200)", event: delete works}
  - {from: claimed, to: "spent, not deleted (503)", event: delete fails, via: [[3, 0]], tone: rose}
  - {from: sealed, to: "expired, deleted (410)", event: POST redeem past expiry, via: [[1.5, 1], [1.5, 2]]}
  - {from: sealed, to: "replaced, deleted", event: "new code, member rm, sync", via: [[1, 3]]}
  - {from: none, to: "unknown or used (404)", event: POST redeem, tone: rose}
```

## L4: Join

A die in steps 1 to 5 has spent the code, so the owner runs `member invite` again. From step 6 a bare `join` resumes from the journal. A 404 at the redeem names `member rotate` instead, because someone else may hold the connector token.

```uml
id: sm-join
type: state
title: Join progress (9 steps)
level: L4
states:
  - {name: "1 redeem", initial: true, at: [0, 0], tone: violet}
  - {name: "2 unseal, check", at: [1, 0], tone: violet}
  - {name: "3 to 5 keys, config", at: [2, 0], tone: violet}
  - {name: "6 record joining", at: [3, 0], tone: violet}
  - {name: "7 service", at: [1, 2], tone: violet}
  - {name: "8 probe", at: [2, 2], tone: violet}
  - {name: "9 active or paused", final: true, at: [3, 2], tone: green}
  - {name: needs a new code, at: [0, 4], tone: rose}
  - {name: bare join resumes, at: [1, 4], tone: blue}
transitions:
  - {from: "1 redeem", to: "2 unseal, check", event: "200, MAC holds"}
  - {from: "2 unseal, check", to: "3 to 5 keys, config", event: all checks pass}
  - {from: "3 to 5 keys, config", to: "6 record joining", event: written}
  - {from: "6 record joining", to: "7 service", event: "If-Match ok", via: [[3, 1], [1.2, 1]]}
  - {from: "7 service", to: "8 probe", event: serving}
  - {from: "8 probe", to: "9 active or paused", event: 3 good answers}
  - {from: "1 redeem", to: needs a new code, event: "404, 410, 503", tone: rose}
  - {from: "2 unseal, check", to: needs a new code, event: "B07: port busy", tone: amber, via: [[1, 0.5], [0.5, 0.5], [0.5, 4]]}
  - {from: "7 service", to: bare join resumes, event: "die in steps 6 to 9"}
```

## L4: Leave

`leave --local` skips steps 2 and 3 and makes no bucket call; the owner then runs `member rm`. The record moves to `left` only from ACTIVE or PAUSED.

```uml
id: sm-leave
type: state
title: Leave
level: L4
states:
  - {name: member profile, initial: true, at: [0, 0], tone: violet}
  - {name: "1 service removed", at: [1, 0], tone: blue}
  - {name: "2 own pointers deleted", at: [2, 0], tone: blue}
  - {name: "3 record LEFT", at: [3, 0], tone: blue}
  - {name: "4 keys, root, config gone", at: [3, 2], tone: blue}
  - {name: R0 none, final: true, at: [4, 2], tone: gray}
  - {name: other profiles trashed, at: [1, 2], tone: amber}
transitions:
  - {from: member profile, to: "1 service removed", event: leave}
  - {from: "1 service removed", to: "2 own pointers deleted", event: has a key}
  - {from: "2 own pointers deleted", to: "3 record LEFT", event: proof GET 404}
  - {from: "3 record LEFT", to: "4 keys, root, config gone", event: If-Match ok}
  - {from: "1 service removed", to: "4 keys, root, config gone", event: "--local", via: [[1, 1], [2.5, 1], [2.5, 1.5], [3, 1.5]]}
  - {from: "4 keys, root, config gone", to: R0 none, event: done}
  - {from: "4 keys, root, config gone", to: other profiles trashed, event: "B02: default profile root", tone: amber}
```

## L4: Reconcile on the origin

The origin pass runs on `prune` and on an `ls` with an exported token. It never reads `t/` and, with no token, the hourly loop skips it. Its own pointer is any valid v:2.

```uml
id: sm-reconcile-origin
type: state
title: Reconcile on the origin
level: L4
caption: "A decision drawn as states: the left boxes are tests, the right boxes are the one action per id."
states:
  - {name: one id, initial: true, at: [0, 2]}
  - {name: no local row, at: [1, 0], tone: blue}
  - {name: unexpired row, at: [1, 3], tone: blue}
  - {name: "skip, prune owns it", at: [3, 5], tone: gray}
  - {name: delete the pointer, at: [3, 0], tone: rose}
  - {name: "skip, add may be writing", at: [3, 1], tone: gray}
  - {name: keep, at: [3, 2], tone: gray}
  - {name: write the pointer, at: [3, 3], tone: green}
  - {name: report shadowed, at: [3, 4], tone: gray}
transitions:
  - {from: one id, to: no local row, event: own pointer only, via: [[0, 0]]}
  - {from: one id, to: unexpired row, event: row, via: [[0, 3]]}
  - {from: one id, to: "skip, prune owns it", event: row expired, via: [[0, 5]]}
  - {from: no local row, to: delete the pointer, event: "over 10 min, not held"}
  - {from: no local row, to: "skip, add may be writing", event: "younger, or held", via: [[1, 1]]}
  - {from: unexpired row, to: keep, event: own pointer, via: [[1, 2]]}
  - {from: unexpired row, to: write the pointer, event: key absent}
  - {from: unexpired row, to: report shadowed, event: any other record, via: [[1, 4]]}
  - {from: write the pointer, to: report shadowed, event: "412"}
```

## L4: Reconcile on a member

The member pass runs every hour with its own Keychain key. It reads its own record first and writes nothing when that says removing, removed or left. It lists `m/` before `t/`. Its own pointer is a v:3 with its `origin`. An unreadable tombstone skips the id.

```uml
id: sm-reconcile
type: state
title: Reconcile on a member
level: L4
caption: "A decision drawn as states. Read left to right: the local row, the record at m/<id>, then the one action. First match wins."
states:
  - {name: one id, initial: true, at: [0, 4]}
  - {name: no local row, at: [1, 1], tone: blue}
  - {name: live row, at: [1, 7], tone: blue}
  - {name: expired or revoked row, at: [1, 4], tone: blue}
  - {name: "skip (prune, or nothing)", at: [3, 4], tone: gray}
  - {name: delete the pointer, at: [3, 0], tone: rose}
  - {name: "skip, or not ours", at: [3, 1], tone: gray}
  - {name: delete old tombstone, at: [3, 2], tone: rose}
  - {name: own pointer, at: [2, 5], tone: blue}
  - {name: key absent, at: [2, 7], tone: blue}
  - {name: other record, at: [2, 9], tone: blue}
  - {name: keep, at: [3, 5], tone: gray}
  - {name: "delete t/ over 10 min, else skip", at: [3, 6], tone: rose}
  - {name: "write pointer, re-read t/", at: [3, 7], tone: green}
  - {name: "flag revoked, drop handle", at: [3, 8], tone: violet}
  - {name: report shadowed, at: [3, 9], tone: gray}
transitions:
  - {from: one id, to: no local row, event: no row, via: [[0, 1]]}
  - {from: one id, to: expired or revoked row, event: row}
  - {from: one id, to: live row, event: row, via: [[0, 7]]}
  - {from: expired or revoked row, to: "skip (prune, or nothing)", event: any}
  - {from: no local row, to: delete the pointer, event: "own, over 10 min, not held", via: [[1, 0]]}
  - {from: no local row, to: "skip, or not ours", event: "own but younger, or other origin"}
  - {from: no local row, to: delete old tombstone, event: "key absent, own t/", via: [[1, 2]]}
  - {from: live row, to: own pointer, event: "m/", via: [[1, 5]]}
  - {from: live row, to: key absent, event: "m/"}
  - {from: live row, to: other record, event: "m/", via: [[1, 9]]}
  - {from: own pointer, to: keep, event: no t/}
  - {from: own pointer, to: "delete t/ over 10 min, else skip", event: t/ present, via: [[2, 6]]}
  - {from: key absent, to: "write pointer, re-read t/", event: no t/}
  - {from: key absent, to: "flag revoked, drop handle", event: t/ present, via: [[2, 8]]}
  - {from: other record, to: "flag revoked, drop handle", event: t/ present, via: [[2.5, 9], [2.5, 8]]}
  - {from: other record, to: report shadowed, event: no t/}
```

## L4: Worker request, before the bucket read

`route()` runs these tests in order, before any bucket read. Every 404 has one body, and no header names the rule that answered.

```uml
id: sm-worker-route
type: state
title: "Worker v6: route(), before the bucket read"
level: L4
caption: "Tests run down the left column. A match answers on the right; no match falls to the next test."
states:
  - {name: host in ALIASES, initial: true, at: [0, 0], tone: blue}
  - {name: "301 to HOST", at: [2, 0], tone: gray}
  - {name: host is not HOST, at: [0, 1], tone: blue}
  - {name: "404 (host)", at: [2, 1], tone: rose}
  - {name: "/_share/redeem", at: [0, 2], tone: blue}
  - {name: "redeem (POST), else 405", at: [2, 2], tone: violet}
  - {name: "other /_share path", at: [0, 3], tone: blue}
  - {name: "404 (path)", at: [2, 3], tone: rose}
  - {name: bad method or path, at: [0, 4], tone: blue}
  - {name: "405 or 400", at: [2, 4], tone: rose}
  - {name: "/healthz", at: [0, 5], tone: blue}
  - {name: "200, or 503 tunnel down", at: [2, 5], tone: gray}
  - {name: first segment not 6 hex, at: [0, 6], tone: blue}
  - {name: "origin (PASS), else 404", at: [2, 6], tone: gray}
  - {name: "read m/<id>, decide()", final: true, at: [0, 7], tone: green}
transitions:
  - {from: host in ALIASES, to: "301 to HOST", event: ALIAS_301}
  - {from: host in ALIASES, to: host is not HOST, event: "no"}
  - {from: host is not HOST, to: "404 (host)", event: WRONG_HOST}
  - {from: host is not HOST, to: "/_share/redeem", event: "no"}
  - {from: "/_share/redeem", to: "redeem (POST), else 405", event: "REDEEM_*"}
  - {from: "/_share/redeem", to: "other /_share path", event: "no"}
  - {from: "other /_share path", to: "404 (path)", event: SHARE_PATH_UNKNOWN}
  - {from: "other /_share path", to: bad method or path, event: "no"}
  - {from: bad method or path, to: "405 or 400", event: BAD_PATH}
  - {from: bad method or path, to: "/healthz", event: "no"}
  - {from: "/healthz", to: "200, or 503 tunnel down", event: HEALTHZ}
  - {from: "/healthz", to: first segment not 6 hex, event: "no"}
  - {from: first segment not 6 hex, to: "origin (PASS), else 404", event: PASS_NON_ID}
  - {from: first segment not 6 hex, to: "read m/<id>, decide()", event: an id}
```

## L4: Worker request, after the bucket read

`decide()` picks by record version. Expiry is tested before pause, so an expired paused link is 404. An unexpected throw answers 404. Only cloud answers under 400 count as hits.

```uml
id: sm-worker
type: state
title: "Worker v6: decide(), after the bucket read"
level: L4
caption: "Left: the record that was read. Middle: the v:3 tests in order. Right: the answer."
states:
  - {name: "read m/<id>", initial: true, at: [0, 3], tone: blue}
  - {name: "miss, error or over 2 s", at: [1, 0], tone: gray}
  - {name: "v:2 pointer", at: [1, 1], tone: blue}
  - {name: "v:3 pointer", at: [1, 3], tone: violet}
  - {name: "v:1 record", at: [1, 7], tone: green}
  - {name: "bad JSON or record", at: [1, 8], tone: rose}
  - {name: "origin (PASS), else 404", at: [3, 0], tone: gray}
  - {name: "origin, or 404 if expired", at: [3, 1], tone: gray}
  - {name: "404 expired", at: [3, 2], tone: rose}
  - {name: "503 paused", at: [3, 3], tone: gray}
  - {name: "404 no binding", at: [3, 4], tone: rose}
  - {name: "503 offline, Retry-After 60", at: [3, 5], tone: gray}
  - {name: "member's answer, or 101", at: [3, 6], tone: violet}
  - {name: "bytes from o/, hit counted", at: [3, 7], tone: green}
  - {name: "404", at: [3, 8], tone: rose}
transitions:
  - {from: "read m/<id>", to: "miss, error or over 2 s", via: [[0, 0]]}
  - {from: "read m/<id>", to: "v:2 pointer", via: [[0, 1]]}
  - {from: "read m/<id>", to: "v:3 pointer"}
  - {from: "read m/<id>", to: "v:1 record", via: [[0, 7]]}
  - {from: "read m/<id>", to: "bad JSON or record", via: [[0, 8]]}
  - {from: "miss, error or over 2 s", to: "origin (PASS), else 404", event: PASS_MISS}
  - {from: "v:2 pointer", to: "origin, or 404 if expired", event: "PASS_V2, V2_EXPIRED"}
  - {from: "v:3 pointer", to: "404 expired", event: V3_EXPIRED, via: [[1, 2]]}
  - {from: "v:3 pointer", to: "503 paused", event: V3_PAUSED}
  - {from: "v:3 pointer", to: "404 no binding", event: "V3_UNBOUND (B03: cloud member's add)", tone: amber, via: [[1, 4]]}
  - {from: "v:3 pointer", to: "503 offline, Retry-After 60", event: V3_DOWN, via: [[1, 5]]}
  - {from: "v:3 pointer", to: "member's answer, or 101", event: V3_SERVED, via: [[1, 6]]}
  - {from: "v:1 record", to: "bytes from o/, hit counted", event: CLOUD_OBJECT}
  - {from: "v:1 record", to: "404", event: "expired, GATE_DENIED", via: [[2, 7], [2, 8]]}
  - {from: "bad JSON or record", to: "404", event: "BAD_JSON, BAD_RECORD"}
```

## L4: Handout app lifecycle

`AppState` is worked out from the latest `profiles --json` read; nothing is stored. Any new read can move it to any state, first match wins. `cliMissing` and `cliTooOld` replace the list with a panel that copies the brew command.

```uml
id: sm-bar-lifecycle
type: state
title: "Handout app: app lifecycle"
level: L4
states:
  - {name: loading, initial: true, at: [0, 2], tone: gray}
  - {name: cliMissing, at: [2, 0], tone: rose}
  - {name: cliTooOld, at: [2, 1], tone: rose}
  - {name: noTenant, at: [2, 2], tone: blue}
  - {name: ready, at: [2, 3], tone: green}
  - {name: "ready, list kept, stale mark", at: [4, 3], tone: gray}
transitions:
  - {from: loading, to: cliMissing, event: handout not found, via: [[0, 0]]}
  - {from: loading, to: cliTooOld, event: "old CLI, or cli_below_min", via: [[0.5, 2], [0.5, 1]]}
  - {from: loading, to: noTenant, event: no profile has a role}
  - {from: loading, to: ready, event: a tenant is set up, via: [[0, 3]]}
  - {from: noTenant, to: ready, event: first setup}
  - {from: ready, to: "ready, list kept, stale mark", event: a read fails}
  - {from: "ready, list kept, stale mark", to: ready, event: next good read}
```

## L4: Handout app popover

`PopoverState` is a pure reducer with one mode; undo, publishing and the footer run beside it. Menu, Quick Look and drop target remember the mode under them and go back to it. Effects are values that `PopoverStore` runs, so the reducer never starts a verb.

```uml
id: sm-bar-popover
type: state
title: "Handout app: popover mode"
level: L4
states:
  - {name: firstRun, initial: true, at: [0, 2], tone: gray}
  - {name: list, at: [2, 2], tone: green}
  - {name: menu, at: [2, 0], tone: blue}
  - {name: issues, at: [2, 4], tone: blue}
  - {name: quickLook, at: [4, 2], tone: blue}
  - {name: dropTarget, at: [4, 4], tone: blue}
  - {name: the mode under it, at: [4, 6], tone: gray}
transitions:
  - {from: firstRun, to: list, event: "profilesChanged(true)"}
  - {from: list, to: firstRun, event: "profilesChanged(false)"}
  - {from: list, to: menu, event: openMenu}
  - {from: menu, to: list, event: "menuClosed, escape"}
  - {from: list, to: issues, event: showIssues}
  - {from: issues, to: list, event: "back, escape, hotkey"}
  - {from: list, to: quickLook, event: Space}
  - {from: quickLook, to: list, event: "Space, escape, copy"}
  - {from: list, to: dropTarget, event: dragEnter, guard: not our own drag, via: [[3, 2], [3, 4]]}
  - {from: dropTarget, to: the mode under it, event: "drop, dragLeave"}
```

## L4: Handout app undo

A removal waits 6 seconds before the verb runs. Keyboard focus on Undo holds the clock, and leaving it restarts every window. Closing the popover commits single removals; a bulk removal belongs to the All links window.

```uml
id: sm-bar-undo
type: state
title: "Handout app: undo window"
level: L4
states:
  - {name: row shown, initial: true, at: [0, 0]}
  - {name: pending 6 s, at: [1, 0], tone: blue}
  - {name: held, at: [1, 2], tone: gray}
  - {name: committed, at: [3, 0], tone: rose}
  - {name: verb run, final: true, at: [4, 0], tone: rose}
  - {name: link still live, final: true, at: [3, 2], tone: amber}
transitions:
  - {from: row shown, to: pending 6 s, event: remove}
  - {from: pending 6 s, to: row shown, event: undo}
  - {from: pending 6 s, to: held, event: Undo has focus}
  - {from: held, to: pending 6 s, event: "focus leaves, 6 s again"}
  - {from: pending 6 s, to: committed, event: "6 s, popover closed, quit"}
  - {from: committed, to: verb run, event: MutationQueue}
  - {from: committed, to: link still live, event: "F1: quit, queue busy over 10 s", tone: amber}
```

## L4: Handout app mutation queue

The queue runs one write verb at a time, in order, for the popover and Settings together. A job has no timeout, because a gated add can wait for minutes. After 60 seconds the app offers Stop Waiting, which ends only the job it was shown for.

```uml
id: sm-bar-mutation-queue
type: state
title: "Handout app: MutationQueue"
level: L4
states:
  - {name: idle, initial: true, at: [0, 0], tone: gray}
  - {name: running, at: [2, 0], tone: blue}
  - {name: next job waits, at: [2, 2], tone: gray}
  - {name: Stop Waiting offered, at: [4, 0], tone: blue}
  - {name: "TERM, then KILL at 3 s", at: [4, 2], tone: rose}
  - {name: no working mark, at: [0, 2], tone: amber}
transitions:
  - {from: idle, to: running, event: "run(argv)"}
  - {from: running, to: idle, event: "exit, fresh read"}
  - {from: running, to: next job waits, event: "run(argv) again"}
  - {from: next job waits, to: running, event: job in front ends}
  - {from: running, to: Stop Waiting offered, event: 60 s}
  - {from: Stop Waiting offered, to: "TERM, then KILL at 3 s", event: "confirm, token matches"}
  - {from: next job waits, to: no working mark, event: "F3: first job clears both", tone: amber}
```

## L4: Handout app refresh gate

One profiles read runs at a time. A plain request during a read is dropped. A fresh request is remembered, because it needs a read that began after its verb ended. Below the gate, `ProfilesCoalescer` gives callers of `CLI.profiles` the same guarantee.

```uml
id: sm-bar-refresh-gate
type: state
title: "Handout app: RefreshGate"
level: L4
states:
  - {name: idle, initial: true, at: [0, 0], tone: gray}
  - {name: reading, at: [2, 0], tone: blue}
  - {name: "reading, fresh wanted", at: [4, 0], tone: green}
transitions:
  - {from: idle, to: reading, event: "request: poll 60 s, wake, open"}
  - {from: reading, to: idle, event: finish}
  - {from: reading, to: "reading, fresh wanted", event: "request(fresh)"}
  - {from: "reading, fresh wanted", to: reading, event: "finish: read again"}
```

## L4: Handout app publish flow

Each dropped or picked path is one `handout add`, run in order. The app copies the link the CLI prints. When the CLI prints none, the app polls for a new row for 3 seconds and takes the first one it sees.

```uml
id: sm-bar-publish-flow
type: state
title: "Handout app: publish flow"
level: L4
states:
  - {name: drop or pick, initial: true, at: [0, 0]}
  - {name: placeholder row, at: [1, 0], tone: blue}
  - {name: adding, at: [2, 0], tone: blue}
  - {name: "copied, toast", final: true, at: [4, 0], tone: green}
  - {name: look for a new row, at: [2, 2], tone: blue}
  - {name: wrong or no link copied, final: true, at: [4, 2], tone: amber}
  - {name: failure in the footer, final: true, at: [0, 2], tone: rose}
transitions:
  - {from: drop or pick, to: placeholder row, event: "drop, publishStarted"}
  - {from: drop or pick, to: failure in the footer, event: tenants not read yet, tone: rose}
  - {from: placeholder row, to: adding, event: queue reaches it}
  - {from: adding, to: "copied, toast", event: "exit 0, link printed"}
  - {from: adding, to: failure in the footer, event: "exit not 0: sentence, next", tone: rose, via: [[2, 1], [0, 1]]}
  - {from: adding, to: look for a new row, event: "exit 0, no link"}
  - {from: look for a new row, to: "copied, toast", event: row name matches, via: [[3, 2], [3, 0.4]]}
  - {from: look for a new row, to: wrong or no link copied, event: "F4: first new row, or 3 s", tone: amber}
```

## L4: Handout app settings flows

Settings has one sheet slot. A confirm sheet makes Cancel the default button. Verbs that need a key ask for it one sheet at a time, then pass it in the child's environment only. Esc closes every sheet except progress. The four step flows are join, tunnel setup, R2 setup and members setup.

```uml
id: sm-bar-settings-flows
type: state
title: "Handout app: settings sheets and flows"
level: L4
states:
  - {name: no sheet, initial: true, at: [0, 1], tone: gray}
  - {name: "add, invite, picker", at: [1, 0], tone: blue}
  - {name: confirm, at: [1, 1], tone: blue}
  - {name: askKey, at: [2, 1], tone: violet}
  - {name: running, at: [3, 1], tone: blue}
  - {name: stopping, at: [3, 3], tone: rose}
  - {name: done, final: true, at: [4, 0], tone: green}
  - {name: failed or refused, at: [4, 1], tone: rose}
  - {name: "stopped at step n", at: [4, 3], tone: rose}
transitions:
  - {from: no sheet, to: "add, invite, picker", event: "add tenant, invite", via: [[0, 0]]}
  - {from: no sheet, to: confirm, event: a tenant or member verb}
  - {from: confirm, to: no sheet, event: "Cancel, Esc"}
  - {from: confirm, to: askKey, event: needs a key}
  - {from: askKey, to: no sheet, event: "Esc: verb dropped", via: [[2, 2], [0, 2]]}
  - {from: askKey, to: running, event: all keys}
  - {from: "add, invite, picker", to: running, event: start, via: [[3, 0]]}
  - {from: running, to: done, event: exit 0, via: [[3.5, 1], [3.5, 0]]}
  - {from: running, to: failed or refused, event: exit not 0}
  - {from: running, to: stopping, event: "Stop: TERM, KILL at 3 s"}
  - {from: stopping, to: "stopped at step n", event: exit}
```

## L4: Handout app setup window

The first-run window runs one setup job. Closing the window or quitting the app ends the job. A late result from a cancelled job can land on the next run.

```uml
id: sm-bar-setup-window
type: state
title: "Handout app: setup window"
level: L4
states:
  - {name: form, initial: true, at: [0, 0], tone: gray}
  - {name: running, at: [2, 0], tone: blue}
  - {name: done, final: true, at: [4, 0], tone: green}
  - {name: failed, at: [2, 2], tone: rose}
  - {name: "cancelled, form again", at: [0, 2], tone: rose}
  - {name: window stuck, at: [4, 2], tone: amber}
transitions:
  - {from: form, to: running, event: Set Up, guard: "hostname valid, or quick"}
  - {from: running, to: done, event: "exit 0, opens at login"}
  - {from: running, to: failed, event: exit not 0}
  - {from: running, to: "cancelled, form again", event: "Cancel, close: TERM", via: [[2, 1], [0, 1]]}
  - {from: "cancelled, form again", to: window stuck, event: "F2: Set Up again, then the old job's result lands", tone: amber, via: [[0, 2.5], [4, 2.5]]}
```

## L4: Handout app member roster

The roster loads when the Members tab opens and after a member verb, never on the 60 second poll. Each request takes a number, and only the newest answer is shown.

```uml
id: sm-bar-members
type: state
title: "Handout app: member roster"
level: L4
states:
  - {name: no roster, initial: true, at: [0, 0], tone: gray}
  - {name: "loading (request n)", at: [2, 0], tone: blue}
  - {name: loaded, at: [4, 0], tone: green}
  - {name: failed, at: [4, 2], tone: rose}
  - {name: answer dropped, at: [2, 2], tone: gray}
transitions:
  - {from: no roster, to: "loading (request n)", event: "tab opens, 1 s debounce"}
  - {from: "loading (request n)", to: loaded, event: "answer n, n is newest"}
  - {from: "loading (request n)", to: answer dropped, event: a newer request exists}
  - {from: "loading (request n)", to: failed, event: "error, or Esc on askKey", via: [[2, 1], [4, 1]]}
  - {from: loaded, to: "loading (request n)", event: a member verb ran}
```

## L4: Handout app hit counts

Hit counts load only in the classic menu, one row submenu at a time. The cache lives as long as the menu is open. A killed job never fills the cache.

```uml
id: sm-bar-hits
type: state
title: "Handout app: hit counts (classic menu)"
level: L4
states:
  - {name: empty, initial: true, at: [0, 0], tone: gray}
  - {name: reading one row, at: [2, 0], tone: blue}
  - {name: cached, at: [4, 0], tone: green}
transitions:
  - {from: empty, to: reading one row, event: row submenu opens}
  - {from: reading one row, to: cached, event: "handout hits exits"}
  - {from: reading one row, to: empty, event: "menu closes: killed"}
  - {from: cached, to: empty, event: menu closes or reopens, via: [[4, -0.5], [0, -0.5]]}
```

## L4: Handout app notices

The app posts a notice for a machine gone offline, a link that expires within a day, or a member that needs a look. The first read only primes the list, so starting the app never posts old news.

```uml
id: sm-bar-attention
type: state
title: "Handout app: notices"
level: L4
states:
  - {name: not primed, initial: true, at: [0, 0], tone: gray}
  - {name: "primed (facts seen)", at: [2, 0], tone: blue}
  - {name: notice posted, at: [4, 0], tone: green}
transitions:
  - {from: not primed, to: "primed (facts seen)", event: "first read, no notice"}
  - {from: "primed (facts seen)", to: notice posted, event: a fact not seen before}
  - {from: notice posted, to: "primed (facts seen)", event: added to seen}
```

## Gaps on one sheet

Each amber box is a P0 or P1 defect from the two audits of v0.10.0. None is fixed in Rev D. The table in the next section says what each one does.

```uml
id: gaps
type: component
title: Known P0 and P1 gaps
level: L4
caption: "Amber boxes are stabilization targets, grouped by the machine they break. P0 boxes lose links or data from a normal command."
lanes:
  - {id: serve, name: Serve and host rows}
  - {id: setup, name: Setup and migrate}
  - {id: member, name: Members}
  - {id: r2, name: R2 and journal}
  - {id: bar, name: Handout app}
nodes:
  - {id: B01, name: "B01 (P0)", note: "repeated --host breaks every link", lane: serve, tone: amber, at: [0, 0]}
  - {id: B04, name: B04, note: "expired --host link stays public", lane: serve, tone: amber, at: [0, 1]}
  - {id: B05, name: B05, note: "Caddy dead, state says serving", lane: serve, tone: amber, at: [0, 2]}
  - {id: B14, name: B14, note: "setup rerun drops --host rules", lane: serve, tone: amber, at: [0, 3]}
  - {id: B06, name: B06, note: "setup --r2 drops members marker", lane: setup, tone: amber, at: [1, 0]}
  - {id: B11, name: B11, note: "no purge after --no-r2", lane: setup, tone: amber, at: [1, 1]}
  - {id: B13, name: B13, note: "migrate rerun dies on a file name", lane: setup, tone: amber, at: [1, 2]}
  - {id: B16, name: B16, note: "migrate copies expired rows", lane: setup, tone: amber, at: [1, 3]}
  - {id: B02, name: "B02 (P0)", note: "leave trashes other profiles", lane: member, tone: amber, at: [2, 0]}
  - {id: B03, name: B03, note: "cloud member's add is a 404", lane: member, tone: amber, at: [2, 1]}
  - {id: B07, name: B07, note: "join spends the code, port busy", lane: member, tone: amber, at: [2, 2]}
  - {id: B10, name: B10, note: "intent written before version test", lane: member, tone: amber, at: [2, 3]}
  - {id: B12, name: B12, note: "leave fails with no trash command", lane: member, tone: amber, at: [2, 4]}
  - {id: B08, name: B08, note: "rerun line loses --tenant", lane: r2, tone: amber, at: [3, 0]}
  - {id: B09, name: B09, note: "cloud add works with no route", lane: r2, tone: amber, at: [3, 1]}
  - {id: B15, name: B15, note: "retried PUT reads as a failure", lane: r2, tone: amber, at: [3, 2]}
  - {id: F1, name: F1, note: "quit can drop a pending removal", lane: bar, tone: amber, at: [4, 0]}
  - {id: F2, name: F2, note: "old setup result hits the new run", lane: bar, tone: amber, at: [4, 1]}
  - {id: F3, name: F3, note: "two verbs share one working flag", lane: bar, tone: amber, at: [4, 2]}
  - {id: F4, name: F4, note: "the wrong link can be copied", lane: bar, tone: amber, at: [4, 3]}
edges: []
```

## Open Design-vs-Code Gaps and Stabilization Targets (Planned / Amber)

Nothing in this table is fixed yet. B rows are in [the CLI and Worker audit](research/2026-12-07-cli-worker-sm-audit.md), section 6, with a reproduction and a fix for each, plus 26 P2 rows. F rows are in [the Handout app audit](research/2026-12-07-handout-bar-sm-audit.md), section 3. Evidence: ran means reproduced with real verbs in a throwaway home (some on a built or patched state), read means found by reading the code.

| ID | Level | What happens today | Machine | Evidence |
|---|---|---|---|---|
| B01 | P0 | A second add with the same `--host` writes a Caddyfile that Caddy refuses; after a restart nothing serves | `seq-add` | ran |
| B02 | P0 | `leave` on the default profile moves every named profile's data to the Trash | `sm-leave` | ran |
| B03 | P1 | A cloud member's plain `add` prints a link that is always 404 | `sm-worker` | ran |
| B04 | P1 | An expired `--host` link stays public when the profile has a login cert and no API token | `sm-machine-link` | ran |
| B05 | P1 | Caddy can die while `state` says serving and ready | `sm-serve` | ran |
| B06 | P1 | `setup --r2` on a members tenant with an alias drops `members` and `min_cli` from the marker | `sm-tenant` | ran |
| B07 | P1 | Joining into a named profile with the default port fails after the code is spent | `sm-join` | ran |
| B08 | P1 | The journal's rerun line loses `--tenant`, so it can act on another tenant | `sm-op` | ran |
| B09 | P1 | A cloud add works while `setup --r2` is dead at its route step; the link has no route | `sm-op` | ran |
| B10 | P1 | Member verbs write the intent before they test the Worker version, so a removal can stop half way | `sm-member-intent` | ran |
| B11 | P1 | After `--no-r2`, the Worker and bucket can never be purged | `sm-profile` | ran |
| B12 | P1 | `leave` never finishes on a Mac with no `trash` command | `sm-leave` | ran |
| B13 | P1 | A `migrate` rerun dies on a file name with regex characters | `sm-op` | ran |
| B14 | P1 | A `setup <host>` rerun drops every `--host` ingress rule | `sm-machine-link` | read |
| B15 | P1 | A conditional PUT is retried after a 5xx, so a live link can be reported as not published | `sm-cloud-link` | read |
| B16 | P1 | `migrate` copies expired rows, then fails its own check after DNS moved | `sm-machine-link` | read |
| F1 | P1 | Quitting the app while the queue is busy can drop a pending removal; the link stays live | `sm-bar-undo` | read |
| F2 | P1 | A cancelled setup job's late result can end the next run and leave the window stuck | `sm-bar-setup-window` | read |
| F3 | P1 | Two overlapping verbs share one working flag and one Stop Waiting timer | `sm-bar-mutation-queue` | read |
| F4 | P1 | When the CLI prints no link, the app can copy another member's link, or none | `sm-bar-publish-flow` | read |

Planned order for v0.11: stop the loss (B01, B02, B04, B12), tell the truth (B03, B05, B09), member edges (B06, B07, B08, B10), tunnel edits (B13, B14, B16), R2 housekeeping (B11, B15). The Handout app fixes F1 to F4 have no wave yet. The Handout app redesign in [the benchmark](design/handout-bar-benchmark.md) and [the prototype](design/handout-bar-prototype.html) is also planned work.

## Wire and on-disk contract

Every row is a one-way door: an older CLI or a deployed Worker reads it.

| Object | Shape |
|---|---|
| `share.json` | `{v: 1, host, aliases?, members?, min_cli?}` |
| `m/<id>` | v:1 cloud record (never a `storage` key), v:2 origin pointer, v:3 member pointer with `origin`; a v:3 takes only the opts `noindex` and `live` |
| `i/<hash>` | hash is SHA-256 of `share-invite-id:` plus the code. Sealed `{v: 1, member_id, expires, sealed, mac}`, claimed `{v, member_id, expires, claimed}` |
| Sealed bundle | host, bucket, R2 endpoint, member id, name, mode, publisher token, key id, token expiry, `min_cli`; a machine member also gets port, tunnel id and connector token |
| Seal | AES-256-CBC, PBKDF2 with 200,000 rounds, key from `share-invite-key:`; HMAC-SHA256, key from `share-invite-mac:` |
| `lock/admin` | `{v: 1, holder, verb, member, step, taken}`; live for 900 s from R2 `LastModified` |
| `state` | `schema: 1`, keys are only added; `codes_v: 1` |
| Worker bindings | `BUCKET`, `HITS`, `HOST`, `TEAM`, `VERSION`, `SHA`, `PASS`, `ALIASES`, `MEMBERS`, `PAUSED`, `DEPLOY`, `M_<8hex>`, secret `SALT` |
| `X-Share-Worker`, `X-Share-Gate`, `X-Share-Deploy`, `X-Share-Tunnel` | on `/healthz` only |
| `X-Share-Served` | Caddy adds it; the Worker removes it, except on a passed WebSocket 101 |
| `min_cli` | the client checks it before its first PUT or DELETE; an unreadable marker refuses nothing |
| Error line | `SHARE_ERROR_JSON=1` adds `{"error": {"code", "message", "next"}}` as the last stderr line |
| Progress line | `SHARE_PROGRESS=1` adds `{"progress": {"verb", "step", "of", "name"}}` per step |

Refusal codes are a contract too: a renamed or removed code bumps `codes_v`. The full table with the next step of each is `code_table` in `bin/handout`.

| Group | Codes |
|---|---|
| Serving | `ok`, `not_in_hosts`, `already_serving`, `no_tunnel_token`, `port_busy`, `metrics_port_busy`, `server_not_started`, `tunnel_down`, `worker_down`, `stopped`, `cloudflared_died`, `caddy_failed` |
| Setup and config | `profile_migrated`, `op_running`, `op_interrupted`, `quick_has_named_tunnel`, `tenant_rollback`, `config_value_bad`, `config_key_unknown`, `members_present` |
| Tokens and versions | `cloud_token_missing`, `admin_token_missing`, `admin_token_cmd_failed`, `admin_token_not_admin`, `admin_token_scope`, `minter_token_missing`, `minter_token_cmd_failed`, `minter_token_scope`, `token_limit`, `token_missing`, `token_expired`, `token_invalid`, `cli_below_min`, `worker_older`, `worker_mismatch` |
| Members | `member_no_tenant`, `members_off`, `member_name_bad`, `member_name_taken`, `member_cap`, `member_unknown`, `member_busy`, `member_not_allowed`, `member_cloud`, `member_changed`, `adopt_token_scope`, `revoke_needs_admin`, `record_invalid`, `lease_held`, `lease_lost` |
| Invite and join | `invite_ttl_bad`, `invite_unknown_or_used`, `invite_expired`, `invite_unavailable`, `invite_tampered`, `member_needs_keychain`, `profile_not_empty` |
| Drift | `config_drift`, `deploy_paused_record_active`, `deploy_bound_record_removed`, `deploy_unpaused_record_paused`, `deploy_unbound_record_live`, `extra_connector`, `token_unreachable` |

## Member verbs

All verbs ship in v0.10.0. The tests are in `tests/members.sh`.

| Verb | From | Intent | To | Deploys the Worker |
|---|---|---|---|---|
| `member add` | none, adding, invited | adding | invited | yes |
| `member invite` | invited, joining, left | inviting | invited | only when the binding changed |
| `member pause` | active | pausing | paused | yes |
| `member resume` | paused | resuming | active | yes |
| `member rotate` | active, paused, invited, joining | rotating | invited, `prev_status` kept | yes |
| `member renew` | invited, active, paused | renewing | where it began | no |
| `member adopt` | none | none | active (cloud) | no |
| `member rm` | all but removed | removing | removed | yes |
| `member purge` | removed | none | record deleted, id kept | no |
| `member sync` | active, pausing, resuming, paused | none | what the deploy says; a paused record pauses the deploy again | at most once |
| `join` | invited | joining | `prev_status`, else active | no |
| `leave` | active, paused | none | left | no |

`pause`, `resume` and `rotate` run on machine members only. `member add` makes a machine member by default (`--machine`); `--cloud` deploys nothing new, because a cloud member has no binding.

## Review questions closed in Rev D

Rev C carried 25 open questions. The code answers all of them.

| # | Sheet | Question | Answer |
|---|---|---|---|
| 1 | use-cases | Force a cloud publisher through `adopt`? | No. An unregistered publisher keeps working behind `min_cli` |
| 2 | use-cases | May an active member run `leave --local`? | Yes. It makes no bucket call and names `member rm` for the owner |
| 3 | containers | One service and binding per member? | Yes, 20 at most. A deploy with no change is skipped |
| 4 | containers | Where does the minter token live? | The owner's choice: `SHARE_MINTER_TOKEN` or `minter_token_cmd`. Handout never stores the token |
| 5 | data | Is drift report plus repair enough, when any publisher can write `u/`? | Routing holds. Two accepted holes: a forged `paused` record makes `member sync` pause a member, and a forged cloud mode blocks pause and rotate |
| 6 | data | Should the invite carry port and mode? | Yes, it does, with the tunnel id |
| 7 | seq-member-add | Is delete and re-mint safe while an old code lives? | Yes. The old token is dead before the new code exists, and join checks the invite hash |
| 8 | seq-member-add | Fixed lease expiry or per verb? | Fixed: 900 s, renewed at each step |
| 9 | seq-join | Is `member invite` the right recovery after a spent code? | Yes for steps 1 to 5. From step 6 a bare `join` resumes. A 404 names `rotate` |
| 10 | seq-join | Is a probe of three good answers enough? | Yes. A member coming back paused also accepts 503, which does not prove the binding |
| 11 | seq-member-rm | Sweep tombstones after 30 days? | Yes, only by `member sync`, only for removed or purged members. Nothing runs it on a timer |
| 12 | seq-member-rm | Refuse `rm` while the member is online? | No, it always proceeds |
| 13 | seq-visit-member | Keep the offline page generic? | Yes. `member ls` names who is offline |
| 14 | seq-visit-member | Paused link: 503 or 404? | 503 with its own text. Expiry is tested first |
| 15 | seq-revoke | Alert the owner on a forged tombstone? | No. Only the member's log says so |
| 16 | seq-revoke | Is one hour to drop the handle fine? | Yes. The link is already 404 at the Worker |
| 17 | sm-profile | Is a member its own role? | Yes, R7, first match |
| 18 | sm-tenant | Check the publishers instead of asking? | Not built. `--members` asks, or takes `--yes` |
| 19 | sm-tenant | Refuse `teardown` while records exist? | Yes. `--no-members` must run first, even with no member left |
| 20 | sm-member | LEFT straight to REMOVED? | No. LEFT waits for `member rm`, or returns through `member invite` |
| 21 | sm-member | Store EXPIRED? | No, derived |
| 22 | sm-machine-link | May a row with no expiry stay REVOKED? | Yes, until `rm` or `leave` |
| 23 | sm-machine-link | Does a pause stop the expiry clock? | No |
| 24 | sm-reconcile | Is the own pointer enough proof that a link is wanted? | Yes, after 10 minutes the tombstone is deleted and reported |
| 25 | sm-reconcile | Can a forged tombstone plus a forged v:1 record revoke a live link? | Yes. The member sees `revoked` in `ls` and adds it again. Accepted risk |

## Cross-cutting concepts

- One origin per pointer. A v:2 pointer is the tenant origin's, a v:3 pointer names its member. Every reconcile acts on its own pointers only.
- The deploy is the routing table; the registry is a journal. A member verb carries the deployed settings forward and adds its own change. Only `member sync --rebind` rebuilds bindings, from the services on the account.
- Status flows from the deploy to the record, with one exception: a `paused` record missing from the deploy makes `member sync` pause the deploy again.
- One write order for an admin status change: intent, Cloudflare, final. `adopt`, `purge` and `leave` have no intent status.
- The lease covers every admin verb that writes the registry. `member ls`, the owner's revoke by `rm <id>`, `--no-r2` and `teardown` do not take it. `setup --r2` takes it only on T2.
- A tombstone never deletes bytes. Only the owner of the machine does, by `rm`, `leave` or the row's expiry.
- Caddy serves listed rows only. A snapshot row gets `/<id>` and `/<id>/*`; a revoked row gets nothing. Probe files at the root of `pub/` are also served.
- Conditional writes in R2 (`If-None-Match: *`, `If-Match`) are the only control across machines. Local locks are `index`, `host`, `config`, `ops` and `add-<id>`.
- Publishing is the record PUT. Bytes go to a fresh prefix, and a refresh swaps the record with `If-Match`.
- Setup verbs refuse before the first write. Member verbs do not yet: the Worker version test runs after the intent is written (B10).
- The Worker denies a bad record, a failed gate and an expired link with one 404 body. A failed or slow bucket read is a miss, so it passes to the origin.
- The admin and minter tokens come from the environment or a command in the config. Handout never stores either one. Member tokens travel once, inside the sealed invite, into the member's Keychain.
- The Handout app never classifies a link. It shows what `state` says, and an unknown word never hides a link.

## Risks and technical debt

- B01 and B02 lose links or data from a normal command. Until they ship: never repeat a `--host` name, and never run `leave` on a default profile that sits beside named ones.
- Workers VPC is beta. It bites if Cloudflare changes the binding API, the price or loopback routing. Members stay behind `--members`, and cloud members need no binding.
- Every member serves under one origin, so one member's page can read another's same-origin data. The Worker strips Access headers and sandboxes HTML, which lowers the risk and does not isolate members.
- The bucket token cannot tell members apart. A leaked token can write any `u/`, `m/` or `t/` key. The damage is visible and repairable, and routing does not change. Members are named teammates only.
- Member tokens belong to the Cloudflare user who minted them. If that user leaves the account, every member token dies.
- A connector token never expires. A leaked one lets another machine join the tunnel. `member ls` flags an extra connector, and `member rotate` ends it.
- `by` is an unauthenticated host name, and any publisher may `rm` any cloud link.
- The origin's hourly prune uses no bucket token, so expired cloud bytes and orphan pointers wait for a person to run `ls` or `prune`.
- `teardown` on an R2 origin removes the tunnel and DNS and leaves the route, the Worker, the pointers and the marker.

## Related documents and rebuild

- The drawing set is [design/architecture-uml.html](design/architecture-uml.html), with one 2x PNG for the cover and for each diagram sheet beside it (`design/architecture-uml-NN-<sheet id>.png`). The sheet numbers follow the order of the blocks on this page.
- [design/multi-member-uml.html](design/multi-member-uml.html) is the Rev C set, kept as it was reviewed.
- [SECURITY-TRANSPARENCY.md](SECURITY-TRANSPARENCY.md) lists every endpoint, token and file. [QUALITY.md](QUALITY.md) holds the measurable qualities.
- Rebuild: copy this page without its `text` fences, run the agent kit's `lib/system-design/build` on the copy, then inline js-yaml and the fonts, so the page opens offline.
