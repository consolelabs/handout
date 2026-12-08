# Security and Transparency

What Handout does on your machine, what it sends over the network, and how to verify
every claim here yourself. Audited against `bin/handout` and `mac/Sources/` at HEAD
`ac229fe`. Where this doc names a file and line, that is the code you can read.

## The short version

- **Handout has no telemetry, no analytics, no update check, and no phone-home.**
  There is no handout-operated server anywhere in the data path. The only outbound
  endpoints are Cloudflare's API and DNS, Cloudflare's own infrastructure features you
  turned on (tunnel, R2, Access, the Workers analytics dataset for hit counts), and
  your own hostname.
- **Your files stay in your Cloudflare account or on your Mac.** `handout` serves
  from `~/share` through your own Cloudflare Tunnel (or uploads to your own R2
  bucket). Nobody at Console Labs, or anywhere else, runs a relay that sees your
  bytes.
- **Credentials live in three places only:** your environment, the macOS Keychain, or
  `0600` files under `~/.config/share`. The Handout app never writes a token anywhere;
  keys you type into it exist only in the environment of the one CLI child that uses
  them.
- **Invite codes are sealed.** A member invite is AES-256-CBC encrypted (PBKDF2,
  200k iterations) with the code itself as the passphrase and HMAC-SHA256
  authenticated. The Worker stores only the sealed bytes and hands them out exactly
  once.
- **Everything is inspectable.** `bin/handout` is one auditable bash file. There is
  no binary blob and no build step between you and the code that runs.

## What the binaries talk to

Every outbound endpoint in the codebase, with the code that makes the call. `rg
'https?://' bin/handout mac/Sources` reproduces this list.

| Endpoint | Who calls it | Why | Evidence |
|---|---|---|---|
| `https://api.cloudflare.com/client/v4` | `bin/handout` | All Cloudflare API calls: tunnels, DNS, R2 buckets, Access apps, Worker deploys, token verify/mint/delete, analytics SQL | `bin/handout:250` (`api=`), call sites e.g. `:5396` (deploy PUT), `:5744` (bucket POST), `:3474` (`/user/tokens/verify`) |
| `https://<account>.r2.cloudflarestorage.com` | `bin/handout` | S3 API on your R2 bucket (member records, invite envelopes, cloud link payloads) | `bin/handout:5466`, `:5928` (`r2_endpoint=`) |
| `https://<your-hostname>/...` | `bin/handout`, your deployed Worker | Probes of your own origin: `/healthz`, share URLs, migrate nonce files | `bin/handout:1548`, `:1986`, `:3301` |
| `https://<your-team>.cloudflareaccess.com/cdn-cgi/access/certs` | your deployed Worker (inline JS) | Fetches your Access team's public signing keys to verify login JWTs at the gate | `bin/handout:3570` (Worker source emitted by setup) |
| `https://1.1.1.1/dns-query`, `https://cloudflare-dns.com/dns-query` | `bin/handout` | DNS-over-HTTPS fallback when system DNS is slow or filtered; used for probes and API calls | `bin/handout:2135` (`doh()`), probe sites `:1548`, `:3301` |
| Cloudflare's tunnel edge | `cloudflared` (spawned by `handout serve`) | The outbound tunnel connection that carries your links. `cloudflared` picks the edge addresses; `bin/handout` sets none | `bin/handout:1780`, `:1794` |
| `*.trycloudflare.com` | `cloudflared` (spawned by `handout setup --quick`) | Unnamed quick tunnels; the URL is read out of `cloudflared.log` | `bin/handout:1783`, `:1780` |
| `https://dash.cloudflare.com/...` | `bin/handout` | Token-creation pages it prints or opens in YOUR browser for you to mint a token by hand | `bin/handout:2557`, `:2566`, `:2579`, `:2825` |
| `http://127.0.0.1:<port>` and `:<metrics_port>` | `bin/handout`, `cloudflared`, `caddy` | Local-only: Caddy serves the files, cloudflared metrics `/ready` probe, live `add <port>` proxy target | `bin/handout:1684`, `:1756`, `:1780`, `:898` |

**Not present anywhere:** crash reporting, usage statistics, version/update checks,
third-party CDNs, package registries at runtime, or any `github.com` fetch (the only
`github.com` string is a documentation URL in the header comment, `bin/handout:42`).
The Handout app contains no `URLSession` or other network code; it only spawns the CLI
and reads local files (`mac/Sources/HandoutBarCore/CLI.swift`).

## Cloudflare API permissions

Three distinct tokens, by design (least privilege per role):

| Token | Used for | Required scopes | Where it lives |
|---|---|---|---|
| Admin token (`CLOUDFLARE_API_TOKEN` or `admin_token_cmd`) | `setup`, `migrate`, member verbs, deploys | Workers scripts edit + settings read, Tunnel edit, DNS edit, Zone read, R2 edit, Access apps edit, connectivity directory read | Environment, or the `admin_token_cmd` you configure; held in the shell variable only, never exported, never stored (`bin/handout:2591-2600`) |
| Minter token (`SHARE_MINTER_TOKEN` or `minter_token_cmd`) | Member verbs that mint/revoke per-member publisher tokens | API Tokens Read + API Tokens Write | Environment or `minter_token_cmd` only, same in-shell-only rule (`bin/handout:2602-2608`) |
| Publisher/API token | `add`, `ls`, `rm`, `refresh` and `prune` on cloud links; Access apps for `--access` links | Cloud links: Workers R2 Storage Bucket Item Write on the share bucket only, plus Zone Read. `--access` links: the Access scopes in `docs/setup.md`, section 4g | Keychain item `share-api[.<profile>]:<host>` or `~/.config/share[/profiles/<p>]/api-token` mode 600 (`bin/handout:2463-2553`) |

Additionally: the cloudflared tunnel token lives in Keychain item
`share-tunnel[.<profile>]:<host>` or `~/.config/share[...]/tunnel-token` mode 600, or
behind a `token_cmd` you configure (`bin/handout:471-498`). The cloudflared login
cert is `cert.pem` mode 600 (`bin/handout:2157`).

### Rules the code enforces

- On a tunnel profile, the cleanup that `ls` runs takes a token from the **environment
  only**: it never runs your `api_token_cmd` or reads the Keychain. An r2 profile lists
  from the bucket, so its `ls` does use the stored publisher token (`bin/handout:1123-1129`).
- A member machine's hourly `prune --loop` runs with `env -u CLOUDFLARE_API_TOKEN`
  and uses only its own Keychain publisher key (`bin/handout:1761-1762`,
  `:1146-1152`) -- a member never holds the tenant admin token.
- `token_cmd` output is validated `^[A-Za-z0-9_-]+$` and its streams are never printed
  (`bin/handout:2584-2589`).
- A `0600` token file replaces a wider-permission one atomically; `token_forget`/
  `api_token_forget` move files to the Trash and delete the Keychain item on teardown
  (`bin/handout:494-498`, `:2551-2553`, `:1410`).

### Handout app (the macOS app)

- Never stores a token. `KeySourceStore` persists only the *source kind* plus a
  1Password item id or your command text in `NSUserDefaults` -- never a secret value
  (`mac/Sources/HandoutBarCore/Settings/KeySource.swift`).
- "Ask each time" keys exist only in the environment of the single CLI child that
  uses them (`AskedKeyCommand`, `mac/Sources/HandoutBarCore/Settings/AskKey.swift`);
  they are dropped when that child exits.
- 1Password integration runs `op item list --format json` -- item names/ids only,
  never `op read` on a secret (`mac/Sources/HandoutBar/Settings/SettingsStore.swift`);
  the `HANDOUTBAR_OP_BIN` binary override (the old `SHAREBAR_OP_BIN` still works) is honored in DEBUG builds only.
- Every CLI spawn is `exec` of the located `handout` binary with an argv array -- no
  shell, so no injection surface (`mac/Sources/HandoutBarCore/CLI.swift:118`). Journal
  rerun/rollback argv read from CLI-written journal files is shape-validated against
  a per-verb allowlist before exec (`mac/Sources/HandoutBarCore/JournalRun.swift`).

## Invite codes (member flow)

- The admin's `handout member add` mints a code, seals the join bundle (host, member
  id, mode, port, tunnel id, connector token, bucket, R2 endpoint, publisher token)
  with `openssl enc -aes-256-cbc -pbkdf2 -iter 200000`, passphrase
  `share-invite-key:<code>` fed on fd 3 (never on argv), plus an HMAC-SHA256 MAC
  (`bin/handout:6956-6967`, `:7130`).
- The sealed envelope goes to an R2 key `i/<sha256-of-code>`; the Worker hands it out
  once via `POST /_share/redeem`, a conditional-put claim then delete
  (`bin/handout:3718-3790`).
- The joining machine POSTs only the code *hash*, never the code (`bin/handout:8180+
  `: "redeem h, never the code (DEC-22)"), verifies the MAC before decrypting
  (`invite_open` `:6963-6967`), and validates the decrypted bundle's every field
  against strict regexes before writing any config (`:8196-8206`).
- Codes expire (7 days by default, 30 at most, `invite_ttl_bad` code at `bin/handout:102`), are
  single-use (`invite_unknown_or_used` on replay, `:110`), and a tampered envelope
  dies at the MAC check (`invite_tampered`, `:113`).

## What's on your disk

| Path | Contents | Sensitivity |
|---|---|---|
| `~/share` (or `~/share/profiles/<name>`) | `pub/<id>/` your published files; `index.tsv` (share registry); `access-pending`; `ops/*.json` journals; `serve.log`, `caddy.log`, `cloudflared.log`; `quick.url`, `metrics_port`, `.serve-exit`, `state`; `migrated/` | Your files and logs. Anyone logged in as you can read them. Logs can contain URLs and hostnames |
| `~/.config/share` (or `.../profiles/<name>`) | `config` (key=value settings, never a token value; mode 644); `api-token`, `tunnel-token`, `cert.pem` (mode 600) | Tokens: readable by any process running as your user, but not other users |
| `~/Library/LaunchAgents/foundation.d.share*.plist` | launchd service definition | Low |
| macOS Keychain | Items `share-tunnel[.<profile>]:<host>`, `share-api[.<profile>]:<host>` under account `share` | Keychain access controls apply; `security` CLI reads them |
| Handout app `NSUserDefaults` | Preferences only: current profile, scope, recent count, key-source metadata | Low; no secrets |

What leaves the machine: your files (to your tunnel origin or your R2 bucket), share
metadata to your own Worker/bucket, hit counts to your own Analytics Engine dataset
(`bin/handout:4816`, `:5324` -- `analytics_engine` binding `HITS`, in YOUR account),
and Cloudflare API calls. Tokens go to Cloudflare only: in the authorization of an API
call and, for a member, inside the sealed invite in your own bucket. What never leaves:
invite codes in cleartext (only the hash is POSTed), and file contents anywhere but
your own Cloudflare resources.

## Threat model

**Protected against:**

- *Casual link guessing*: share ids are random (`rand_id`, `bin/handout:330`). An id is
  6 hex characters (24 bits), and `handout` sets no request rate limit, so a patient
  scanner can find ids. Put `--access` on anything that must stay private.
- *Replayed/stolen invite codes*: single-use redeem (conditional put + delete), TTL,
  MAC-then-decrypt order.
- *Forged member records*: `u/` records that fail validation are never used
  (`record_invalid`, `bin/handout:98`).
- *Credential leakage to members*: member machines get only a scoped publisher key;
  admin/minter tokens never touch member disks.
- *Command injection*: no shell anywhere in the app's spawn path; journal argv is
  allowlist-shaped; member names and ids are regex-validated (including
  leading-dash guards).
- *Half-finished mutations*: journals + `op_begin`/`op_done` + refusal codes
  (`code_table`, `bin/handout:49-114`); interrupted multi-step ops are resumable or
  roll back, never silent.

**NOT protected against (by design):**

- *A compromised local account*: any process running as you can read `~/share`,
  `~/.config/share`, and (subject to Keychain ACLs) call `security`. Handout cannot
  defend against malware on your own Mac.
- *A compromised Cloudflare account*: your tokens, bucket, Worker, and Access
  configuration are only as safe as your Cloudflare account and API tokens.
- *Link forwarding*: a shared link is a bearer capability. Anyone you send it to can
  open it and can forward it. `--access` adds an email/OTP gate via Cloudflare
  Access on top of the bearer URL; without it, possession is access.
- *DoS on your tunnel*: quick tunnels and named tunnels are public ingress; there is
  no rate limiting or WAF rule management in `handout`.
- *Cloudflare as an adversary*: your tunnel terminates TLS at Cloudflare's edge;
  Cloudflare can technically read transit traffic. The Worker source it runs is in
  the repo for you to read.

## Prove it yourself

1. **List every outbound endpoint.** `rg -n 'https?://' bin/handout` and
   `rg -n 'URLSession|NSURLError|\.data\b.*http' mac/Sources`. Pass: you find only
   the endpoints in the table above; no third-party host.
2. **Grep for telemetry.** `rg -ni 'telemetry|analytics|sentry|segment|amplitude|
   mixpanel|phone.?home|crashlytics' bin/handout mac/Sources`. Pass: the only hits
   in `bin/handout` name your own Cloudflare Analytics Engine dataset for link hit
   counts, configured by your own setup (`bin/handout:4816`, `:5324`); the hits in
   `mac/Sources` are segmented controls.
3. **Check for update checks.** `rg -ni 'update.?check|auto.?update|latest.?version|
   github.com/.*(release|download)' bin/handout mac/Sources`. Pass: no version-
   polling code; `cloudflared` runs with `--no-autoupdate` (`bin/handout:1780`).
4. **Watch the socket traffic.** `sudo tcpdump -n -i any 'host api.cloudflare.com or
   host 1.1.1.1' -c 50` while you run `handout profiles` and `handout add`. Pass:
   destinations match the table.
5. **Firewall it.** Little Snitch / LuLu: allow `handout` -> `api.cloudflare.com`,
   `*.r2.cloudflarestorage.com`, `1.1.1.1:443`, `cloudflare-dns.com:443`, and your
   own hostname; deny everything else. Pass: `handout profiles`, `add`, `rm`, `ls`
   still work; a transient DoH fallback may warn if you block system DNS.
6. **Verify token storage.** `security find-generic-password -a share -l
   "share-tunnel" 2>/dev/null` / `find ~/.config/share -type f -name '*token*'
   -exec ls -l {} +`. Pass: tokens are in the Keychain or mode-600 files; nothing
   world-readable.
7. **Read the member token isolation.** `sed -n '1761,1762p' bin/handout` shows the
   member prune loop running `env -u CLOUDFLARE_API_TOKEN`; `sed -n '1123,1129p'`
   shows the `ls` cleanup on a tunnel profile resolving from env only. Pass: confirmed by reading.
8. **Read the invite crypto.** `sed -n '6956,6967p' bin/handout` (seal/open) and
   `sed -n '3718,3790p'` (single-use redeem). Pass: the code itself is the
   passphrase and only its hash is stored as the R2 key.
9. **Verify the app spawns no shell.** `rg -n 'Process|spawnCancellable|exec'
   mac/Sources/HandoutBarCore/CLI.swift`. Pass: `Process` with an argv array; no
   `/bin/sh -c` anywhere.

## Reporting

Report security issues privately to the maintainers before public disclosure. For
the refusal/error contract the app and CLI share, see `code_table`
(`bin/handout:49-114`) and the `SHARE_ERROR_JSON=1` machine-readable error line.
