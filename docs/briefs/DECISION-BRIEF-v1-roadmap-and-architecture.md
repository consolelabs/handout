# Decision brief: the road from v0.10.0 to v1.0

Status: LOCKED by Han on 2026-12-07 (defaults 1A 2A 3B 4A 5B 6B; v0.11 stabilization approved). Changed the same day by the [addendum](#addendum-2026-12-07-v0115-state-and-source-rename-72): the v0.11.5 rename wave.

**The short answer:** keep the bash CLI, fix the two data-loss bugs first, correct the "unguessable" claim, and launch self-hosted and free. Do not rewrite, host or price anything before v1.0. Six calls need you. They are in the [checklist](#decision-checklist-for-han) at the end, and one short reply locks them.

How to read it: the evidence is in the [CLI and Worker audit](../research/2026-12-07-cli-worker-sm-audit.md) (B01 to B42) and the [Handout Bar audit](../research/2026-12-07-handout-bar-sm-audit.md) (F1 to F12). **Brief's estimate** marks a judgment made here, not a measurement. D1 to D6 always mean the decisions in this brief, never the audit's own D1 to D9.

## 1. Where Handout stands

| Area | Today | Blunt read |
|---|---|---|
| Harness | Repokit M2, 32 of 32 | The files pass. GitHub does not enforce them yet: `main` is unprotected and the `repokit` workflow fails at startup |
| Tests | 1970 bash checks, 428 Swift tests, all green in the Phase 1 proof | The suite missed both P0s. A full local run takes about 25 minutes |
| Features | 37 tracked, 36 shipped | Wide for a product with one maintainer. The next gain is trust, not more features |
| CLI and Worker defects | 42: 2 P0, 14 P1, 26 P2 | 20 were reproduced, 22 found by reading. None was tried on a live Cloudflare account |
| Handout Bar defects | F1 to F4 are P1, F5 to F12 are P2 | All found by reading, none reproduced |
| Rehearsal round 1 | 5 issues filed, #92 to #96 | #94 looks already done (section 5). The app screens were never walked, because the test VM was down |
| Handout Bar UI | 10 parity gaps against CleanShot X, Reflex and Kiri; a prototype is ready | Four of its actions call CLI verbs that do not exist (D2) |
| Link privacy | A link id is 6 hex characters, 24 bits | The README and `site/` both say "unguessable". That is not true |

### The three things to fix first

| What | What a user sees | Until it is fixed |
|---|---|---|
| **B01 (P0), outage** | Two adds with the same `--host` name write a Caddyfile that Caddy refuses. New links do not serve, and after a restart none do | Never repeat a `--host` name |
| **B02 (P0), data loss** | `handout leave` on the default profile moves every other profile's files to the Trash | Never run `leave` on a default profile that sits beside named ones |
| **Link ids (trust)** | There are 16.7 million ids and Handout sets no request limit. With 50 live links, a scanner at 100 requests a second finds its first id in about an hour, on average | Put `--access` on anything private |

What a found id gives away depends on the link:

| Link | What a stranger needs |
|---|---|
| A live dev server (`add 3000`) | The id only. This is the worst case |
| A file named `index.html` or `README.html` | The id only |
| Any other file or folder | The id and the exact name |
| A `--host` share | No id: the hostname is the address |
| An `--access` link | The id, plus a Cloudflare login |

## 2. Track 1: code and architecture

### Would a rewrite have prevented the bugs?

Mostly no. This is the brief's own sort of the 16 P0 and P1 CLI defects:

| Cause | Count | Defects |
|---|---|---|
| Bash itself | 1 | B13 (a file name used as a regex) |
| Typed state might have caught it | 3 | B03, B06, B08 |
| Wrong order, missing check or wrong rule | 12 | B01, B02, B04, B05, B07, B09, B10, B11, B12, B14, B15, B16 |

Twelve of the 16 would survive a port. The audit found the member registry sound, and the bugs at the edges where older code meets it.

### D1: the CLI

| | A. Keep one bash file, patch it | B. Split the bash, build one file | C. Rewrite in Go now |
|---|---|---|---|
| What | Fix P0 and P1 in `bin/handout` | Source modules plus the Worker JS, joined into the same `bin/handout` | One static binary, typed state machines, as in `runnerpool` |
| Pros | Fastest fix. No install change. Keeps "one file you can read" | Easier review. The 410-line Worker gets its own file and linter | Windows becomes possible. Faster unit tests. No bash 3.2 floor |
| Cons | 8,633 lines stay in one file. The `chain` CI shard (11 minutes) stays | Adds a build step, so the security page's "no build step" promise must change. Fixes no bug by itself | Delays the P0 fixes or does them twice. Must match every wire format, Keychain name and refusal code |
| Cost (brief's estimate) | Small: 5 fix waves | Medium: 1 to 2 weeks | Large: 2 to 4 months, plus a period with two CLIs |
| Risk | Low | Low to medium | High: live tenants read these formats |
| Trigger | Now | v0.11 reviews keep colliding in one file | Any trigger below |

**Recommended: 1A.** Move to C only when one of these is true (proposed numbers, change them freely):

1. Ten separate outside users ask for Windows, or one paying team needs it.
2. Three released regressions in one quarter come from bash itself, not from logic.
3. `bin/handout` passes 12,000 lines, or a CI run passes 25 minutes. Recent runs take 12 to 17.

The trigger written in `docs/how-it-works.md` is stale. It says "Windows, or a distribution without a git checkout", and both Homebrew and `install.sh` already ship without one.

**Decision needed from Han (D1):** A, B or C, and are the three triggers right?

### D2: the desktop app and the prototype

The prototype shows `handout doctor`, `handout reconcile`, `handout extend` and `add --stdin`. None exists. Its invite text is also wrong: the real forms are `member add <name> --invite-ttl 7d` and `join <host> <code>`.

| | A. SwiftUI, real verbs only | B. SwiftUI, plus the missing verbs | C. Tauri 2, cross-platform |
|---|---|---|---|
| What | Build the new look. Cut or hide the four actions with no verb | Build the new look and add four CLI verbs first | Replace the app, as in `runnerpool` |
| Pros | Ships soonest. Touches `mac/` only | The full prototype works | Windows and Linux desktop |
| Cons | No extend, clipboard or doctor button yet | Four new contracts in `bin/handout`, a door path | Drops 13,800 lines of Swift and 428 tests. The CLI has no Windows support to drive |
| Cost (brief's estimate) | Medium | Medium to large | Large |
| Trigger | Now | Users ask for extend or clipboard | Windows or Linux desktop demand, after D1 C |

**Recommended: 2A.** Add `extend` first if one verb earns its place: renewing a link is a daily need.

**Decision needed from Han (D2):** A, B or C. This also approves the prototype's look, which the repo still lists as planned work.

## 3. Track 2: web, brand and repo

### D3: one landing page

Two pages exist, and they disagree about money in public.

| | `site/` in this repo | `consolelabs/handout-landing-page` |
|---|---|---|
| Stack | One static HTML file, no script, offline check | Vite, React, Wrangler; private repo |
| Live | No deploy workflow in this repo | Yes, on a default Workers address |
| Last change | 2026-11-25 | 2026-11-24 |
| On price | "Paid layers are planned" | "Free and open source" |
| Leads with | The CLI and your own domain | The Mac app and an interactive demo |

| | A. `site/` only | B. Landing repo is the product page | C. Keep both |
|---|---|---|---|
| Pros | One repo. Copy changes ship with the code | Better first impression. Already deploys with PR previews. Same split as `runnerpool-web` | No work |
| Cons | Loses the demo, or it must be ported | Copy can drift from the CLI | Two pages keep disagreeing |
| Cost (brief's estimate) | Medium | Small | Zero now, confusion later |

**Recommended: 3B.** Point the domain at the landing repo, keep `site/` until the new page is live and checked, then retire `site/`. Archive neither repo now.

**Decision needed from Han (D3):** A, B or C, and is `handout.so` the domain?

### Housekeeping that needs you

| Item | State | Recommended |
|---|---|---|
| `handout.so` | Owner item 306, tracked outside this repo. No file here uses the domain yet | Register it before any public page names it, this brief included. Run the trademark search before v1.0 |
| #72, rename | The rename shipped. The rest of its plan (new env prefix, new folders, new service label) conflicts with the kept-names door | Close it. Keep only the domain and trademark checks |
| #73, landing page | `site/` shipped in #90. The issue also asks for the product's own domain | Close it when the D3 page is live on the domain |
| #71, promo screenshots | Open | Wait for the v0.12 screens, or shoot them twice |
| Actions policy | `repokit.yml` uses `pull_request_target`, which GitHub blocks here until a policy allows it | Allow it for that one file. `repokit doctor --repo` prints the command |
| Branch protection (MRG-05) | Off. `AGENTS.md` says it is on | Turn it on after the policy works. Requiring checks that cannot start would block every PR |
| Apple Team ID | A default in `bin/release` and `mac/build.sh`. The signing entity is not the LICENSE holder | D6 |

## 4. Track 3: product, packaging and money

### D4: who runs it, and what is paid

Hosting comes first, because every paid layer depends on it. Three facts limit the choice:

- The whole repo is MIT, Handout Bar included. Released versions stay MIT, so a paid app sells a signed build and updates, not exclusive code.
- A per-seat plan has nothing to meter today: members run in the customer's own Cloudflare account, and there is no Handout account.
- There is no demand data. The repo has 6 stars and the product has no telemetry, by design.

| | A. Self-hosted, all free | B. Open core, paid Mac app | C. Hosted R2 tier |
|---|---|---|---|
| Free | Everything | CLI and Worker (MIT) | Self-hosted CLI and Worker |
| Paid | Nothing yet | Handout Bar, bought once. Team seats later, if there is something to meter | Links that stay up with no Cloudflare account |
| Pros | Fastest launch. Keeps "no Handout server" true | Income with no server to run | Removes the hardest setup step. Recurring income |
| Cons | Sets the app's price at zero in people's minds | Anyone can build the MIT app. Needs a seller, EULA, refunds and support | Breaks the "no Handout server" promise. Brings abuse reports, billing, privacy duties and on-call for one maintainer |
| User's first step | Quick tunnel with no account, or a Cloudflare account and a domain | The same | Sign up with us |
| Cost (brief's estimate) | Small | Medium | Large, and it never ends |

**Recommended: 4A through v1.0, then test B.** Look at B when ten outside users are active each week by their own report, or three ask to pay. Look at C only when setup is the proven reason people leave, and after reading Cloudflare's reseller terms.

The real cost of 4A: charging later for an app that launched free is harder. If you already know you will sell Handout Bar, choose 4B before launch.

**Decision needed from Han (D4):** A, B or C.

The other open calls in [DIRECTION.md](../product/DIRECTION.md) follow from D4:

| Open call | If A (default) | If B | If C |
|---|---|---|---|
| Licence | MIT for everything | MIT core; new app work in a separate paid repo | MIT core; hosted control code private or source-available |
| Pricing model | None | One-time app price; per seat or flat per team later | Per seat, per hostname, or by volume |
| Free tier | The whole product | The whole CLI, no caps | Self-hosted with no caps; a capped hosted trial |
| Tier names | None needed | Needed for the app and team plan | Needed |
| Selling entity and bank account | Not needed | Needed before the first sale | Needed before the first sale |
| Cloudflare reseller terms | Not needed | Not needed | Read before any build |
| Private links at scale, analytics | Not built | Later candidates | Later candidates |

### D5: link ids

| | A. Fix the words only | B. Fix the words now, then 12 hex | C. Rate limit only |
|---|---|---|---|
| What | README and `site/` stop saying "unguessable" and point to `--access` | A, then new links get 12 hex characters (48 bits) | Add a Cloudflare request limit |
| Time to first hit (50 live links, 100 requests a second) | About 1 hour | About 1,750 years | Slower, not safe: scanners spread across addresses |
| Pros | Ships today, no code | Makes the claim true for new links | Also helps against floods |
| Cons | The weakness stays | A wire-format door: new Worker version, `min_cli` raise, every admin reruns `setup --r2` | Plain tunnel profiles have no Worker. Needs more token rights |

**Recommended: 5B.** Three rules keep it safe:

1. **Order:** ship B06 and B10 first. A new Worker version sends every admin down the exact path those bugs break.
2. **Old links:** 6-hex links keep working until they expire. Links with no expiry stay weak until someone re-adds them.
3. **Switch-over:** on a tenant, the CLI makes 12-hex ids only after the deployed Worker accepts them.

16 hex (64 bits) costs the same work and makes a longer link. 12 is enough.

**Decision needed from Han (D5):** A, B or C. B needs your yes at the wire-format door.

### D6: signing and legal

The repo has no EULA, terms or privacy page. They are not in `door_paths` either, so add them there when they land: they need your sign-off.

| Page | Needed for 4A | Needed for 4B | Needed for 4C |
|---|---|---|---|
| Privacy | Yes, short: no telemetry, no server | Yes, plus the payment provider | Yes, full, with data processing terms |
| EULA | No, MIT covers it | Yes | Yes |
| Terms of service | No | Terms of sale | Yes, with an abuse policy |

| | A. Keep today's signing identity | B. Move to the publisher's identity before v1.0 |
|---|---|---|
| Pros | No work | macOS shows the same company as the licence. Cleaner before any sale |
| Cons | macOS names a company that is not the publisher | Needs an Apple Developer account for that entity. A changed identity can make macOS ask users for permissions again: test an upgrade first |

**Recommended: 6B, before v1.0 and not in v0.11.** After that, remove the default and read the Team ID from the environment. A lawyer reviews any EULA or terms before a sale.

**Decision needed from Han (D6):** A or B.

## 5. Proposed next waves

Nothing below is filed yet. Once you lock the calls, each wave becomes a milestone and each row becomes one or more issues. `bin/handout` is a door path, so every CLI fix takes the full lane.

```text
 v0.11 Trust                    v0.12 New look               v1.0 Launch
 -----------------------        ---------------------        ------------------------
 P0 fixes, honest words   -->   Handout Bar redesign   -->   domain, one landing page
 P1 fixes, F1 to F4             real verbs only (2A)         privacy page, signing
 longer ids last (5B)           promo screenshots            rehearsal round 2
```

### Wave v0.11: stabilize and earn trust

The order follows the audit, which puts B04 and B12 beside the P0s.

| Step | Work | Notes |
|---|---|---|
| 1. Stop the loss | B01, B02, B04, B12 | B12 is in the same code as B02. B04 leaves expired `--host` links public |
| 2. Honest words | README and `site/` link-id text | Docs only. Can ship first |
| 3. Tell the truth | B03, B05, B09 | B09 needs a spec change: DEC-37 and test JN-16 assert today's wrong rule |
| 4. Member edges | B06, B07, B08, B10 | Required before any new Worker version. One way to fix B07 changes the member record, a door; take the other |
| 5. Handout Bar | F1 to F4, #92 | Write a failing test for each F first: none has been reproduced |
| 6. Rehearsal fixes | #93, #95, #96 | **#94 looks done:** v0.10.0 already prints "nothing answers on 127.0.0.1:PORT yet" and the suite checks it. Only the "no warning when a server answers" test is missing. Trim or close it |
| 7. Tunnel and R2 | B13, B14, B15, B16, B11 | B11 changes what `--purge` may delete, a door: it needs your yes. It can slip |
| 8. Longer ids | D5 B, plus the Worker half of B42 | Last, or its own release |
| Repo settings | Actions policy, then branch protection | Yours to run; not tied to a release |

**Done when:** B01 to B10, B12 and F1 to F4 each have a test that failed before the fix, and the live legs pass on a real zone.

### Wave v0.12: Handout Bar, new look

| Work | Notes |
|---|---|
| Calm popover, 480px tall at most, no scrollbar | Max 4 recent links. Keep the #92 visitor count reachable |
| Settings with a 210px translucent sidebar | Replaces the top tabs |
| All Links and Members: Reflex cards or a Kiri grouped table | `⌘K` search first. A dashed amber outline only on items that need attention |
| Fix the prototype first | Correct the invite text. Mark or cut the four actions with no verb (D2) |
| Walk the real app screens, then take the #71 screenshots | Round 1 never saw the screens |

**Done when:** the four screen contracts in the [benchmark](../design/handout-bar-benchmark.md) pass on the real app, in light and dark.

### Wave v1.0: public launch

| Work | Depends on |
|---|---|
| Register the domain, search the trademark, close #72 | Han |
| One landing page on the domain, with one price message; close #73 | D3, D4 |
| Privacy page, plus EULA and terms if anything is sold | D4, D6 |
| Signing identity | D6 |
| Rehearsal round 2 on a release candidate (#70): a stranger gets a live link in under ten minutes | v0.11, v0.12 |
| A way to cut 1.0.0 | `bin/release` only goes to a new major version on a breaking commit. It needs a small override |

**Done when:** no P0 or P1 is open, round 2 has no bug left, and every public page says the same thing about price and privacy.

## Decision checklist for Han

| # | Decision | A | B | C | Default |
|---|---|---|---|---|---|
| **D1** | CLI code | Patch the one bash file | Split and build | Go rewrite now | **1A** |
| **D2** | Desktop app | SwiftUI, real verbs only | SwiftUI plus four new verbs | Tauri 2 | **2A** |
| **D3** | Landing page | `site/` only | Landing repo on `handout.so` | Keep both | **3B** |
| **D4** | Hosting and money | Self-hosted, all free | Paid Mac app | Hosted R2 tier | **4A** |
| **D5** | Link ids | Fix the words only | Words now, then 12 hex | Rate limit only | **5B** |
| **D6** | Signing identity | Keep | Move before v1.0 | n/a | **6B** |

Reply with one line, for example: `1A 2A 3B 4A 5B 6B, start v0.11`. Or just `defaults, start v0.11`.

Picking 1C, 2C or 4C reverses a written non-goal, so it also means an edit to `DIRECTION.md`, a door path.

`start v0.11` starts steps 1 to 7, without B11. B11 and the longer ids each wait for their own yes. If only one thing starts, make it step 1.

## Addendum, 2026-12-07: v0.11.5 State and Source Rename (#72)

Han added one wave after locking this brief. **The `share` to `handout` rename of state, config, services and source runs right after v0.11 and before any v0.12 screen work.** The text above stays as it was locked. D1 to D6 do not change.

```text
 v0.11 Trust  -->  v0.11.5 Rename (#72)  -->  v0.12 New look  -->  v1.0 Launch
```

| Above, the brief says | Now |
|---|---|
| Section 3: #72 conflicts with the kept-names door, "Close it" | **#72 stays open** until [SPEC-012](../specs/SPEC-012-handout-state-rename.md) ships and the live cutover passes |
| Section 5: three waves | Four. `v0.11.5 State & Source Rename (#72)` sits between v0.11 and v0.12 |
| v1.0: "Register the domain, search the trademark, close #72" | The domain and trademark checks stay in v1.0. #72 closes earlier |

**Why before v0.12:** the redesign edits the Swift files this wave moves.

**What it covers**

| Part | Change |
|---|---|
| On the machine | `HANDOUT_*`, `~/.config/handout`, `~/handout`, `handout-*` Keychain items and `so.console.handout*` services. The old names keep working |
| In the repo | `ShareBar*` becomes `HandoutBar*`, `tests/share.sh` becomes `tests/handout.sh`. The app's bundle id stays |
| On Cloudflare | Nothing. Live tenants, sent invites and older CLIs match those names |

**Still needs Han's own yes:** each build PR at its one-way door, and the cutover of each live machine. No upgrade migrates an install by itself.

"v0.11.5" names the milestone. `bin/release` picks the actual tag.
