# User Journey

Four end-to-end journeys through Handout, told as what you type, what comes back, and what the other side sees. Every step here is real today (feature status: [`docs/FEATURES.md`](../FEATURES.md)); the journeys were walked in rehearsal round 1 (`docs/product/rehearsal/`).

```text
Solo Creator:            install -> setup -> add -> send link -> hits -> expire/revoke
Team Owner (admin):      setup --r2 --members -> member add -> manage members -> reconcile
Invited Member:          join <host> <code> -> add -> leave
Handout Bar user:        drop on the menu bar -> link copied -> manage in the popover
```

## Journey 1: Solo Creator

A freelancer hands a client a link on her own domain.

```text
 brew install        handout setup        handout add         send link        handout hits
 consolelabs/tap/ -> s.agency.com   ->    ./proposal.pdf  ->  client opens  ->  4 requests,
 handout             (browser login)      https://...                       3 visitors
       |                    |                   |                  |                |
       v                    v                   v                  v                v
   CLI + deps        tunnel + DNS +      copied under        edge -> tunnel ->    counts from
   on PATH           login service       ~/share/pub         cloudflared -> caddy  access log
```

```sh
brew install consolelabs/tap/handout            # macOS and Linux
handout setup s.agency.com                      # browser opens for Cloudflare login; does the rest
handout add ./proposal.pdf                      # https://s.agency.com/62cb50/proposal.pdf (copied)
handout hits 62cb50                             # requests and unique visitors
handout ls                                      # every link with size, source, expiry
handout rm 62cb50                               # unpublish; the copy goes to the Trash
```

What she gets: the link lives on her domain, the file is a snapshot (deleting the source does not break it), and the link expires on its own (30 days by default, `--ttl` or `config ttl` to change). `handout add ./deck-folder` publishes a folder as a generated index page; `handout add 3000` proxies a running dev server instead of copying bytes; `--access email:client@their-co.com` puts a Cloudflare Access login gate on the link.

No domain? `handout setup --quick` serves at a random `trycloudflare.com` URL that changes every start.

Off duty: links live while her machine is awake. For links that outlive the laptop, `handout setup s.agency.com --r2 --bucket <name>` puts a Worker and a private R2 bucket in front; `handout add --cloud` lands a link in the bucket, `--local` keeps one on the machine.

Known rough edges (filed): `add` does not print the expiry ([#93](https://github.com/consolelabs/handout/issues/93)), `add <port>` publishes even with no listener ([#94](https://github.com/consolelabs/handout/issues/94)), and `hits` counts her own previews ([#96](https://github.com/consolelabs/handout/issues/96)).

## Journey 2: Team Owner (tenant admin)

An agency lead wants the whole team publishing under `f.agency.com`.

```text
 handout setup f.agency.com --r2 --bucket share-f --members --yes   (admin, once)
        |
        v
 handout member add ana --machine        handout member add bo --cloud
        |                                        |
        v                                        v
 "handout join f.agency.com <code>"       cloud-only publisher
        |                                        |
        v                                        v
 send the one line to Ana              Bo runs setup + api-token
        |
        v
 admin verbs over time: ls, sync, pause, resume, invite, rotate, renew, rm, purge, adopt
        |
        v
 drift checks: member sync reconciles record vs deploy
```

```sh
handout setup f.agency.com --r2 --bucket share-f --members --yes   # enables members (T2)
handout member add ana --machine          # prints the one join line for Ana
handout member ls                          # every member: name, id, status, mode
handout member pause ana                   # her links stop answering; bytes stay on her Mac
handout member resume ana
handout member rotate ana                  # new tunnel + binding + token + code (leaked connector)
handout member renew bo                    # extend a member token's expiry in place
handout member rm ana                      # remove; her cloud links live until they expire
handout member purge ana                   # after rm: forget the record and reserve the id
handout member adopt <name> --token-id <id>  # an R5 publisher's token becomes a member
handout member sync                        # reconcile: the deploy vs the registry
```

The admin verbs need only the admin token and the hostname, so they run from any machine. `handout admin-token --cmd '...'` and `handout minter-token --cmd '...'` store where the two tokens come from. Members are named teammates only: the bucket token cannot tell members apart, so strangers never get in.

## Journey 3: Invited Member

Ana gets a sealed invite: `handout join f.agency.com <code>`.

```text
 paste join line        join writes her profile      handout add ./shot.png
        |                      |                             |
        v                      v                             v
 Worker redeems          her own caddy +              https://f.agency.com/<id>/shot.png
 i/<hash> once           cloudflared on a             served from HER machine,
 (invite dies)           tunnel with no ingress        through the Worker's VPC binding
```

```sh
handout join f.agency.com <code>          # redeems the sealed invite, sets up her profile
handout add ./shot.png                    # her link on the tenant hostname
handout ls                                # the shared list, her rows marked
handout leave                             # removes her links, service, keys and profile
```

The invite is one-time and expires (default window; the admin re-issues with `member invite`). A died `join` resumes from its journal step with a bare `handout join`. On her machine nothing outside her own `pub` is reachable; a link the admin removed reads REVOKED, never silently deleted. `leave --local` makes no bucket call when she cannot reach the account.

Known rough edge (filed): `join` ends on an internal id like `m-ana-1a2b3c4d` without naming the next step ([#95](https://github.com/consolelabs/handout/issues/95)).

## Journey 4: Handout Bar (macOS menu bar)

The same CLI, driven from the menu bar. The app only ever calls `handout`; it keeps no state of its own (ADR-0003).

```text
 drop file/folder on the icon (or press the hotkey)
        |
        v
 popover opens, mutation queue runs `handout add`
        |
        v
 link copied to the clipboard            row appears in the list
        |                                        |
        v                                        v
 paste it anywhere                  row menu: Copy link, Open in browser,
                                     Show in Finder, Refresh from source,
                                     Remove link, Quick Look
        |
        v
 Settings window: General (ttl, storage_default), Members (invite, pause,
 rotate, remove), Tenants (per-profile health), Advanced
```

What she sees: drop-in publishes, a global hotkey publishes the clipboard's file, drag-out hands a `.webloc`, Quick Look previews a row. The popover shows app states (ready, serving, attention), the All Links window shows every profile's links in one list, and the refresh gate keeps reads cheap between mutations.

Setup: the app's first-run window walks the same `handout setup` the CLI runs; a second setup lands as another profile.

Known rough edge (filed): the popover has no visitor-count surface yet ([#92](https://github.com/consolelabs/handout/issues/92)).

## Related

- [`docs/FEATURES.md`](../FEATURES.md): every capability above, with code entrypoints and proofs.
- [`docs/product/ROADMAP.md`](ROADMAP.md): what shipped per milestone and what is next.
- [`docs/setup.md`](../setup.md): the admin guide behind the setup, R2 and member steps.
- [`docs/how-it-works.md`](../how-it-works.md): the architecture, security model and state JSON.
