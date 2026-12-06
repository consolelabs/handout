# Handout Bar (`mac/` Swift): Architecture and State Machine Audit

Date: 2026-12-07. Audited HEAD: `ac229fe`. Author: Phase 2B worker.
Scope: every file under `mac/Sources/ShareBar/`, `mac/Sources/ShareBarCore/`, and
`mac/Tests/`. The `bin/handout` side is covered here only where the app depends on its
contract (`profiles --json` schema, journal lines, refusal codes); its own state machines
are the Phase 2A audit's job (`docs/research/2026-12-07-cli-worker-sm-audit.md`).

Prior art this doc supersedes or extends, verified against live code:
`docs/research/2026-09-27-menu-bar-architecture.md` (ADR-0003: the app reads only through
`handout` verbs and `profiles --json`, additive `schema` int) and
`docs/research/2026-11-13-implicit-state-machines.md` (D1-D5 proposals).

Reading order for Builder 2C: section 1 (L2 view), section 2 (one subsection per state
machine, each self-contained), section 3 (ranked findings), section 4 (Rev D handoff
notes). Every claim carries a `file:line` citation.

## 1. L2 Component View

### 1.1 Process and dependency map

```
 +------------------------- Handout Bar.app (accessory, LSUIElement) -------------------------+
 |                                                                                           |
 |  AppDelegate (mac/Sources/ShareBar/AppDelegate.swift)                                     |
 |    | sets .accessory policy; DEBUG-only screenshot hooks; willTerminate kills setup job   |
 |    v                                                                                      |
 |  StatusItemController (mac/Sources/ShareBar/StatusItemController.swift, 1240 lines)       |
 |    @unchecked Sendable, main-thread-only convention                                       |
 |    | owns: NSStatusItem, plain NSMenu OR popover path, MutationQueue, RefreshGate,        |
 |    |       60 s pollTimer, wake observer, hits cache, Working flag, Stop Waiting timer    |
 |    |                                                                                     |
 |    +--(legacy path)--> MenuModel + NSMenu/RowMenu  (mac/Sources/ShareBarCore/MenuModel.swift)
 |    |                                                                                     |
 |    +--(popover path)--> PopoverController (mac/Sources/ShareBar/Popover/PopoverController.swift)
 |    |                     | NSPopover, key/scroll monitors, 250 ms clock, Carbon hotkey    |
 |    |                     v                                                               |
 |    |                   PopoverStore (@MainActor) (mac/Sources/ShareBar/Popover/PopoverStore.swift)
 |    |                     | owns PopoverState reducer + view-local flags                   |
 |    |                     v                                                               |
 |    |                   PopoverState (pure reducer) (mac/Sources/ShareBarCore/PopoverState.swift)
 |    |                                                                                     |
 |    +--> SettingsWindowController.shared -> SettingsStore (@MainActor)                     |
 |    |      (mac/Sources/ShareBar/Settings/SettingsWindowController.swift,                  |
 |    |       mac/Sources/ShareBar/Settings/SettingsStore.swift, 851 lines)                 |
 |    |      | owns: SheetContent slot, FlowRun (via FlowRunner), MembersStore, KeySourceStore|
 |    |      v                                                                               |
 |    |    FlowRunner (@unchecked Sendable + NSLock)                                         |
 |    |      (mac/Sources/ShareBarCore/Settings/FlowRunner.swift)                             |
 |    |                                                                                     |
 |    +--> AllLinksWindowController.shared -> AllLinksStore (@MainActor)                     |
 |           (mac/Sources/ShareBar/AllLinks/AllLinksWindowController.swift,                  |
 |            mac/Sources/ShareBar/AllLinks/AllLinksStore.swift)                              |
 |           | shares the popover's PopoverStore for undo + clock                            |
 |                                                                                           |
 |    +--> SetupWindowController -> SetupWindowModel (@unchecked Sendable, main-thread)      |
 |           (mac/Sources/ShareBar/SetupWindowController.swift,                               |
 |            mac/Sources/ShareBar/SetupWindowModel.swift)                                    |
 |                                                                                           |
 |  Out of process: every read/write goes through CLI (mac/Sources/ShareBarCore/CLI.swift)   |
 |    CLI.run / CLI.spawnCancellable / CLI.profiles (ProfilesCoalescer)                      |
 |    --> /usr/bin/env handout (bin/handout, located via PATH search + fallback PATH)         |
 +--------------------------------------------------------------------------------------------+
```

### 1.2 Component responsibility table

| Component | File | Owns | Persistence touched | Threading |
|---|---|---|---|---|
| AppDelegate | `mac/Sources/ShareBar/AppDelegate.swift` | activation policy; quit hook that kills a running setup job (`applicationWillTerminate`) | none | main |
| StatusItemController | `mac/Sources/ShareBar/StatusItemController.swift` | status item, menu model rebuilds, mutation orchestration (`performMutation` :797), `working` flag, `runningIsAdd` (:87), Stop Waiting timer (:840), hits cache (:1025+), poll timer (:141), wake observer (:151) | reads `SMAppService` for open-at-login per render | `@unchecked Sendable`, main only |
| MenuModel | `mac/Sources/ShareBarCore/MenuModel.swift` | pure view-model: header precedence (:284), Icon connected rule, `Health.of` table, `Working` enum (:66-68) | none | value type |
| PopoverController | `mac/Sources/ShareBar/Popover/PopoverController.swift` | NSPopover lifecycle, local key/scroll monitors (:209-236), 250 ms clock (:220), hotkey registration (:45), Quick Look panel coordination | none | `@MainActor` |
| PopoverStore | `mac/Sources/ShareBar/Popover/PopoverStore.swift` | the one source of truth for popover views: `profiles`, `failure`, `state` (PopoverState), focus/hover/flash, `stepNames`, `members`; effect executor (:485-517) | `PopoverPrefs` (UserDefaults: currentProfile, per-profile scope, recentCount) | `@MainActor` |
| PopoverState | `mac/Sources/ShareBarCore/PopoverState.swift` | pure reducer: `mode` (6 kinds :136-154), `pending` undos, `publishing`, `footer`; spec table (:398-408) and executable transition table (:411-443) | none | value type |
| MutationQueue | `mac/Sources/ShareBarCore/MutationQueue.swift` | serial execution of mutating verbs via chained `Task`s (:42-48); `running` job + `JobToken` for targeted cancel (:25, 73-76); `SHARE_ERROR_JSON=1` env (:30) | none | `actor` |
| RefreshGate | `mac/Sources/ShareBarCore/RefreshGate.swift` | one profiles read at a time; drop plain, remember `fresh` (:11-29) | none | value type, mutated on main |
| CLI / CLIJob / ProfilesCoalescer | `mac/Sources/ShareBarCore/CLI.swift` | binary locate (:23), child env/PATH (:48-63), `run` (:78), `profiles` coalescer (:106, 271-303), `spawnCancellable` (:118), TERM-then-KILL (:242-252, 331-352) | none | async; `CLIJob` `@unchecked Sendable` |
| CLIResult / ErrorLine / CLIPrefix | `mac/Sources/ShareBarCore/CLIResult.swift` (+ `ErrorLine.swift`) | `handout:`/`share:` prefix strip; `lastErrorLine` prefers `{"error":...}` JSON; `hitsText` | none | value types |
| Snapshot / fold | `mac/Sources/ShareBarCore/Snapshot.swift` | `ProfilesSnapshot` decode; `fold` failure classification (:497+): `cliNotFound`/`oldCLI`/`other` keep-or-replace semantics | none | value types |
| Derivation | `mac/Sources/ShareBarCore/Derivation.swift` | `Role`, `ServeSentence` (trusts `serve.phase` only when it agrees with `Health`, SB-02 :28-46), `LinkView`, `MemberID` | none | value types |
| PopoverViewModel / RowModel | `mac/Sources/ShareBarCore/Popover/PopoverViewModel.swift` | header/search/scope/footer models, `RowModel` flags (own, servesHere, isMemberLink, isAdmin), expiry fallback | none | value types |
| RowActions / RowMenu | `mac/Sources/ShareBarCore/Popover/RowActions.swift` | `RowAction` set per row, `LinkClick.outcome`, `LinkRemoval.allowed` (leading-dash guard), `FinderPath.pub`, `LegacyMenu` default | `LegacyMenu` flag | value types |
| IssueList / IssueAction | `mac/Sources/ShareBarCore/Popover/IssueList.swift` | "needs a look" rows, `IssueKind` ordering, `finishVerb` map, member line guards | none | value types |
| PublishFlow | `mac/Sources/ShareBarCore/Popover/PublishFlow.swift` | `PublishProgress` journal-line parse, `ProgressScanner` chunk walker (:55-77, 4 KB cap), `PublishOutcome.result` (:105-118), `DropOverlayModel`, `UploadRow` | none | value types |
| DragOut | `mac/Sources/ShareBarCore/Popover/DragOut.swift` | `DragPayload` nil-gating; `reduceRestoringFocus` appends `.focus` on Quick Look exit | none | value types |
| QuickLook | `mac/Sources/ShareBarCore/Popover/QuickLook.swift` | `PreviewSource`: local `pub/<id>/<title>` reads only; never network | reads `~/share[/profiles/<p>]/pub/<id>` | value types |
| Hotkey | `mac/Sources/ShareBarCore/Popover/Hotkey.swift` | `HotkeyRegistrar` seam + `CarbonHotkeyRegistrar` for Ctrl-Opt-S; no Accessibility permission needed | none | main |
| AttentionNotify | `mac/Sources/ShareBarCore/Popover/AttentionNotify.swift` | diff-based notify facts (`offline:`, `expiry:`, `member:` keys); priming semantics (:33-47, 103-108); `expirySoon = 86400` (:47) | none | value type |
| SettingsStore | `mac/Sources/ShareBar/Settings/SettingsStore.swift` | `sheet` slot (:94), `flow` (:95), pane/entries, `collectKeys` chain (:543), `runKeyed`/`runForCode`/`runWith` (:555-622), `confirm` dispatch (:636), stopFlow/closeProgress (:774-783), dismissSheet + askKey-Esc rule (:789-795) | `KeySourceStore` UserDefaults (source kind + item metadata only, never a token); `GeneralPrefs` UserDefaults | `@MainActor` |
| FlowRunner + FlowRun | `mac/Sources/ShareBarCore/Settings/FlowRunner.swift`, `AddFlow.swift` | spawn with `SHARE_PROGRESS=1`, `ProgressStream` -> `FlowRun.phase` (`running`/`stopping`/`stopped`/`done`/`failed` :85-92); `stop()` = TERM then KILL 3 s (:58-63) | none | `@unchecked Sendable` + NSLock |
| AddFlow | `mac/Sources/ShareBarCore/Settings/AddFlow.swift` | `FlowKind` 4 flows + `stepNames` (:5-19), `StepCopy` w/ raw-name fallback, `ProfileName.slug`/`bucket` (:178-196), `JoinInput.parse`, `FlowArgv` (:220-239) | none | value types |
| MembersStore + MembersModel | `mac/Sources/ShareBar/Settings/MembersStore.swift`, `mac/Sources/ShareBarCore/Settings/MembersModel.swift` | roster + newest-write-wins `requestCounter` (:22-32), 1 s `shouldRequest` debounce (:36), `point(at:)` (:67); `MemberVerb` 8 cases, `needsLook`, `menu(for:)` = `can[]` intersection | none | `@MainActor` store |
| TenantDetail / ImpactSheet | `mac/Sources/ShareBarCore/Settings/TenantDetail.swift`, `ImpactSheet.swift` | `TenantAction` 9 cases, `TenantRemoval` by role+tier+memberStatus, `Impact` confirm bodies, `RefusalSheet` code map, `CodeSheet`, `InviteForm` (ttl 1/7/30) | none | value types |
| KeySource / AskKey / OnePasswordClient | `mac/Sources/ShareBarCore/Settings/KeySource.swift`, `AskKey.swift`, `SettingsStore.swift` | per-kind source: `onePassword`/`command`/`askEachTime`; `op item list` only (never secret values); `AskedKeyCommand` puts asked keys in child env only | UserDefaults (source + item id/command text, never token) | `@MainActor` |
| JournalRun | `mac/Sources/ShareBarCore/JournalRun.swift` | shape-checks `rerun_argv`/`rollback_argv` from a journal file before exec; per-verb `Shape` allowlist (:32-77); `isProfileName` regex | reads CLI journal files | value type |
| AllLinksStore / AllLinksModel | `mac/Sources/ShareBar/AllLinks/AllLinksStore.swift`, `mac/Sources/ShareBarCore/AllLinksModel.swift` | tabs all/live/needsLook/expired; `bulkRemove` joins popover's `pending` (:54-57); `pendingToast` mirrors `undoVisible` (:64) | none | `@MainActor` |
| SetupWindowModel / Controller | `mac/Sources/ShareBar/SetupWindowModel.swift`, `SetupWindowController.swift` | single setup window (`static active` :20); `isRunning` stale-result guard (:64-68); `windowShouldClose` -> cancel (:100-104) | `SMAppService.mainApp.register()` on success | main, `@unchecked Sendable` |
| AppRouter | `mac/Sources/ShareBar/Router/AppRouter.swift` | opens Settings pane/AllLinks window/add sheet; os.log category `router` | none | main |
| Notifier | `mac/Sources/ShareBar/Notifier.swift` | `UNUserNotificationCenter`, `.alert` only, silent refusal, no-op without `.app` bundle | none | main |
| DropView | `mac/Sources/ShareBar/DropView.swift` | status-button drag destination: fileURL -> `onFiles`, filePromise -> refusal | none | main |
| ShareBarIdentity | `mac/Sources/ShareBarCore/ShareBarIdentity.swift` | bundle id constant for os.log subsystems | none | n/a |

### 1.3 Threading contract

- `@MainActor`: `PopoverStore`, `PopoverController`, `SettingsStore`, `MembersStore`,
  `AllLinksStore`, `SettingsWindowController`, `AllLinksWindowController`.
- `@unchecked Sendable` by main-thread convention (documented in-file):
  `StatusItemController`, `SetupWindowModel`, `ProgressRelay` (lock-guarded,
  `PopoverStore.swift:548`), `AlertForm` (`StatusItemController.swift:1192`),
  `FlowRunner` (NSLock-guarded, `FlowRunner.swift:6-7`), `CLIJob` (`CLI.swift:331`).
- `actor`: `MutationQueue` (serial via task chaining, not actor reentrancy),
  `ProfilesCoalescer` (private to `CLI.swift`).
- Pure value types: everything in `ShareBarCore` not listed above. This is why the test
  suite can drive whole state machines without a UI (`mac/Tests/ShareBarCoreTests/`).

### 1.4 What the app never does (security-relevant negations)

- Never shells out: all child spawns are `exec` of the located `handout` binary; argv is
  `[String]`, never a shell string. Journal rerun/rollback argv is shape-validated first
  (`JournalRun.swift`).
- Never stores a Cloudflare token. Asked keys live only in the child's environment
  (`AskedKeyCommand`, `AskKey.swift`); `KeySourceStore` persists source kind + 1Password
  item metadata/command text only.
- `OnePasswordClient` runs `op item list --format json` (names/ids only, never
  `op read`); `SHAREBAR_OP_BIN` override honored only in DEBUG.
- Quick Look reads local `pub/<id>` files only; no network fetch.
- DEBUG-only: `ShareBarShots*`, `SHAREBAR_DEBUG_ADD_PATHS` (not compiled into release).

## 2. L4 State Machines

Notation: `--event [guard] / effects-->`. "Commit" below means "emit `.run(argv)`".

### 2.1 `sm-bar-lifecycle` -- AppState (app bootstrap panel selector)

Source: `mac/Sources/ShareBarCore/Popover/AppState.swift:5-58`. Not a stored machine:
`AppState.of(profiles:failure:)` (:15-26) is recomputed from the latest snapshot fold on
every `PopoverStore.update` (`PopoverStore.swift:98, 129-154`).

```
 states: loading, cliMissing, cliTooOld(minimum), noTenant, ready

                     +-----------+   profiles==nil, failure==nil
        (start) ---->|  loading  |<-----------------------------+
                     +-----------+                              |
                          |                                     |
   +----------------------+---------------------+               |
   |                      |                     |               |
   v                      v                     v               |
 cliMissing         cliTooOld(min)          profiles!=nil       |
 failure==          failure==oldCLI,         |                  |
 .cliNotFound       or every set-up          v                  |
                    tenant reports           +--> setUp.isEmpty -> noTenant
                    compat=cli_below_min     |       (firstRun panel)
                                             +--> else ---------> ready
                                             (failure==.other w/ nil
                                              profiles also -> ready)
```

Transition rules (precedence order, first match wins):

| # | Condition | Result |
|---|---|---|
| 1 | `failure == .cliNotFound` | `cliMissing` |
| 2 | `failure == .oldCLI` | `cliTooOld(minimum: "0.10")` (`defaultMinimum` :28) |
| 3 | `profiles == nil` | `loading` if `failure == nil`, else `ready` |
| 4 | no profile with `role != .unset` | `noTenant` |
| 5 | every set-up profile reports `compat.status == "cli_below_min"` | `cliTooOld(minimum: minorVersion(minCLI) ?? "0.10")` (:21-24) |
| 6 | else | `ready` |

Panels (:41-58): `loading`/`cliMissing`/`cliTooOld` replace the list body with a panel
whose button copies `brew install|upgrade consolelabs/tap/handout` (:29-30).
`noTenant`/`ready` return nil panel (the first-run panel is `PopoverState.Mode.firstRun`).

Related fold classification (`mac/Sources/ShareBarCore/Snapshot.swift`, `fold` at
:497-537): detection order is `"handout: CLI not found"` stderr sentinel -> `.cliNotFound`;
status 1 with help-banner stdout prefix (`handout:|share: publish snapshots`) ->
`.oldCLI`; status 0 with non-`{` stdout -> `.oldCLI`; else decode -> success or
`.other(lastErrorLine)`. `.other` keeps the previous snapshot and marks stale;
`cliNotFound`/`oldCLI` clear it. `schema > 1` surfaces as `oldCLI` downstream ("Update
Handout Bar").

### 2.2 `sm-bar-popover` -- PopoverState.Mode

Source: `mac/Sources/ShareBarCore/PopoverState.swift:133-379`. One navigation `mode`
plus orthogonal fields `pending: [Undo]`, `publishing: [Publish]`, `footer: Footer?`,
`undoHeld`, `draggingOut`. `reduce` is pure (:204-209); effects are values
(`PopoverEffect` :122-129). The executable spec is `transitions` (:411-443); tests
iterate it against `specTable` (:398-408).

```
                         +----------+
   profilesChanged       | firstRun |<-- profilesChanged(hasRole: false)
   (hasRole: true) ----->+----------+
        |                     ^
        v                     | (entered when every profile role==none)
   +---------+  showIssues   +--------+
   |  list   | ------------> | issues |
   |(scope,q)| <------------ +--------+
   +---------+   back/escape/hotkey
     | ^  |\
     | |  | \ dragEnter (guard draggingOut==nil, mode!=firstRun)
     | |  |  \
     | |  |   v
     | |  |  +-----------+  drop(file,of) -> append Publish, back to prev
     | |  |  |dropTarget |  dragLeave   -> back to prev
     | |  |  |(prev)     |
     | |  |  +-----------+
     | |  |
     | |  | openMenu(id)                 toggleQuickLook(id) / Space
     | |  v                              (list<->quickLook toggle)
     | | +------------------+           +-------------------+
     | +-| menu(id,prev)    |           | quickLook(id,prev)|
     |   +------------------+           +-------------------+
     |      left by menuClosed, escape,    left by escape, closeQuickLook,
     |      or item pick                    quickLookCopy/Open (->copy/open effect),
     +-------------------------------------+  toggleQuickLook
```

Transition table (mirrors `transitions` :411-443; "prev" = the remembered underlying mode):

| Event | Guard (mode / other) | Result mode | Effects |
|---|---|---|---|
| `profilesChanged(false)` | any | `firstRun` | - |
| `profilesChanged(true)` | `firstRun` | `list(.mine,"")` | - |
| `setQuery` / `setScope` | `list` | `list` updated | - |
| `showIssues` | `list` | `issues` | - |
| `back` | `issues` | `list(.mine,"")` | - |
| `escape` | `issues` -> list; `menu`/`quickLook` -> prev | - | - |
| `hotkey` | `!= firstRun` | `list` (preserves `listContext` scope/query :192-202) | `.focus("search")` |
| `dragEnter` | `draggingOut==nil`, mode != `firstRun`/`dropTarget`; `quickLook` unwraps to its prev (:251) | `dropTarget(prev)` | - |
| `dragLeave` | `dropTarget` | `prev` | - |
| `drop(file,of)` | `dropTarget` -> append `Publish`, `prev`; `firstRun` -> `.reveal`; else no-op | see left | `.reveal` only in firstRun |
| `publishStarted(file)` | `firstRun` -> `.reveal`; else append `Publish` if not already present | unchanged | `.reveal` in firstRun |
| `dragOutBegan(id)` | any (also exits `dropTarget`) | prev if `dropTarget` | sets `draggingOut` |
| `dragOutEnded` | any | unchanged | clears `draggingOut` |
| `openMenu(id)` | `list` only | `menu(id,prev)` | - |
| `menuClosed` | `menu` | `prev` | - |
| `toggleQuickLook(id)` | `list` -> `quickLook`; `quickLook` -> prev | toggle | - |
| `closeQuickLook` | `quickLook` | `prev` | - |
| `quickLookCopy/Open(url)` | `quickLook` | `prev` | `.copy`/`.open` |
| `copyLink(url)` | any | unchanged | `.copy` |
| `remove(...)` | any | unchanged; append `Undo(deadline: now+6s)` (:312-314) | - |
| `undo` | any | unchanged | removes newest `pending` |
| `holdUndo(held)` | any | unchanged | `held:false` restarts ALL pending deadlines + re-arms footer expiry to now+6 s (:319-324) |
| `tick(now)` | `undoHeld && !pending.isEmpty` -> skip entirely (:327) | unchanged | runs due undos (`.run`), clears expired toast, clears `undoHeld` when pending empties |
| `close` (quit) | any | `firstRun` stays, else `list` w/ preserved context | commits ALL pending (:334-343) |
| `popoverClosed` | any | same as `close` | commits pending EXCEPT `.bulkRemove` (:345-355) |
| `commitBulk` | any | unchanged | commits only `.bulkRemove` (:357-361) |
| `publishStep(file,step,of)` | `publishing` contains file | update entry | - |
| `publishFinished(file,result,now)` | any | removes entry; sets footer toast/failure (:368-376) | `.copy(url)` on `.copied` non-empty |

Invariants worth encoding in Rev D:
- `dropTarget`/`menu`/`quickLook` are `indirect` wrappers carrying `prev`; `base` (:185-190)
  and `listContext` (:193-202) unwrap for `back`/`hotkey`/`close`.
- `.escape` in `list`/`dropTarget`/`firstRun` is a no-op (the controller decides whether
  Esc closes the window, `PopoverController.swift:258-268`).
- The reducer never runs a verb itself; `PopoverEffect.run` is executed by
  `PopoverStore.execute` (:507-517) through `runCLI` = `MutationQueue.run`
  (wired at `StatusItemController.swift:211-216`).

### 2.3 `sm-bar-undo` -- pending Undo window

Source: `PopoverState.swift:5-28` (`Undo`, `window = 6 s`), events `.remove`, `.undo`,
`.holdUndo`, `.tick`, `.close`, `.popoverClosed`, `.commitBulk` (:312-361); clock driven
by `PopoverController`'s 250 ms timer (:220-226) gated on `PopoverStore.needsClock`
(:301).

```
 remove(action,ids,argv,now)            tick / close / popoverClosed / commitBulk
  +---------------+      undo pops      +----------+
  | appended      | <------------------ | pending  | --+-- tick: deadline<=now --> .run(argv)
  | Undo          |                     | (FIFO)   |   |-- popoverClosed: non-bulk --> .run
  +---------------+                     +----------+   |-- commitBulk: bulk only --> .run
        ^                                   |          |-- close: ALL --> .run
        |   holdUndo(false): every pending  v
        |   deadline reset to now+6 s       undone (removed, never run)
```

Rules:
- `.tick` is fully skipped while `undoHeld && !pending.isEmpty` (:327): no commit and no
  toast expiry while the Undo button is focused (TASK-4b9).
- Releasing Undo focus restarts every pending window (:322) and re-arms the footer expiry
  to `now + 6 s` (:323).
- `.bulkRemove` undos survive `popoverClosed` (they belong to the All links window) and
  are committed by `AllLinksWindowController.windowWillClose` -> `send(.commitBulk)`
  (`AllLinksWindowController.swift:58-63`), or by `.close` on quit.
- Quit path: `willTerminate` -> `store.closed(commitSynchronously: true)`
  (`PopoverController.swift:49-53`) -> `.close` -> the `.run` effects are executed
  sequentially in a detached task bounded by a 10 s semaphore
  (`PopoverStore.swift:319-332`).

### 2.4 `sm-bar-mutation-queue` -- MutationQueue serialization + Stop Waiting

Source: `mac/Sources/ShareBarCore/MutationQueue.swift:20-77`;
orchestration `StatusItemController.swift:797-905`.

```
 queue state:     idle --run--> running(job=CLIJob, token=JobToken) --finish--> idle
                 run() while running: chain onto lastTask (serialized, FIFO)
                 cancel(job: token): if token == running.token -> TERM group, KILL +3 s
```

- Serialization: `run` chains onto `lastTask` so the previous run fully completes before
  the next starts (:42-48). Actors alone would be reentrant; the comment at :13-19 says
  why.
- Every mutation carries `SHARE_ERROR_JSON=1` (:30) so refusals parse through
  `ErrorLine`.
- `Stop Waiting`: `beginMutating` (:835-845) starts a 60 s timer
  (`StopWaiting.delay`, `MutationOutcome.swift:188`); when it fires,
  `showStopWaitingItem` appears; confirming reads `currentJob()` then
  `cancel(job:)` (:588-599). Token check at :73-76 makes a stale confirm a no-op.
- `performMutation` (:797-833): `beginMutating` -> `await mutationQueue.run(args)` ->
  `CLI.profiles(fresh: true)` -> `applyResult` -> `handleOutcome` -> `endMutating`.
  `handleOutcome` covers: exit-0-but-reread-failed alert, `.newShare` diff -> copy URL +
  `flashCheckmark` (1.5 s, :953-966), `notServingHere`, `MutationAlert` kinds
  failure/notServingHere/privateWarning (privateWarning offers a destructive Remove
  re-dispatch), `appendingNotPublished` for partial batches.
- `Working.plain | .gatedAdd` (`MenuModel.swift:66-68`): `gatedAdd` when argv contains
  `--access` (:806); the gated header string beats even `isLoading` in precedence
  (`MenuModel.swift:284`).

### 2.5 `sm-bar-refresh` -- RefreshGate + ProfilesCoalescer

Sources: `mac/Sources/ShareBarCore/RefreshGate.swift:4-30` (controller level),
`mac/Sources/ShareBarCore/CLI.swift:271-303` (process level).

```
 RefreshGate (StatusItemController.swift:71, triggerRefresh :167, startRefresh :172):
   idle --request(fresh)--> running
   running: request(plain) -> dropped; request(fresh) -> pendingFresh=true, dropped
   running -> finish(): pendingFresh ? (keep running, caller re-runs fresh) : ->idle
```

```
 ProfilesCoalescer (CLI.swift:271-303):
   inFlight: (gen, Task) or nil
   run(fresh:false) + inFlight -> joins in-flight task
   run(fresh:true)  + inFlight -> awaits it, then joins a newer run or starts new
                                  (generation counter prevents reusing a pre-call result)
   run completes -> clears inFlight iff same gen
```

Trigger sources for `triggerRefresh`: 60 s `pollTimer` (:141-147), `didWakeNotification`
(:151-156), `menuNeedsUpdate` on every menu open (:1167-1174), popover `onChanged`
(:209), hits completion (:1097), mutation post-read path (direct `CLI.profiles(fresh:)`,
:808 -- bypasses the gate but still deduped by the coalescer).

Semantics: a `fresh` request demands a read that began after its caller's verb exited.
Two layers cooperate: the gate dedupes at the UI level, the coalescer dedupes at the
spawn level and guarantees ordering (a fresh caller can never be served a result that
predates its call).

### 2.6 `sm-bar-publish` -- drag/drop/pick -> copy URL -> toast

Sources: `PopoverState.swift:30-49, 258-272, 363-376`;
`mac/Sources/ShareBar/Popover/PopoverStore.swift:353-429`;
`mac/Sources/ShareBarCore/Popover/PublishFlow.swift`.

```
 dragEnter -> dropTarget --drop(file,of)--> publishing += Publish(step 0)
        OR  publishStarted (the "+" picker, no drop in front)
        |
        v
 PopoverStore.runAdd (per path, serial Task :374-376):
   PublishChoice.args -> argv | nil -> .failed("not a file path")
   runPublish = queue.run(argv, env SHARE_PROGRESS=1, onOutput=relay)
        (wired StatusItemController.swift:215-216)
   relay -> ProgressScanner.feed (4 KB cap, PublishFlow.swift:55-77)
        -> PublishProgress.parse (verb "add" only) -> .publishStep -> placeholder row
   await result:
     status==0 && no printed http(s) line -> newRowURL diff (12 x 250 ms, :422-429)
     PublishOutcome.result(status, stdout, stderr, fallbackURL) (:105-118):
        status==0 -> .copied(last http(s) line ?? fallbackURL ?? "")
        else      -> .failed(ErrorLine sentence + " Next: <cmd>" | last non-JSON stderr)
   send(.publishFinished) -> .copy(url) effect + toast, or sticky failure footer
   prefs: copyAfterSharing toggles the copy (:402); notifyAfterSharing posts a
   notification (:406-409); fresh row flash (:405)
```

File/line notes: dedup by file path at `publish()` (:354-355) and in the reducer
(:260, 270); `isFirstRun` publish produces `.reveal` instead of a publish (:360-362);
`currentProfile == nil` produces a footer failure (:364-368).

### 2.7 `sm-bar-sheets` -- SettingsStore sheet slot + keyed-run chains

Sources: `mac/Sources/ShareBar/Settings/SettingsStore.swift` (851 lines),
`mac/Sources/ShareBar/Settings/Sheets.swift`, `MembersActions.swift`.

```
 sheet: SheetContent?   (single slot, :94)
 cases: add | progress | confirm(Impact,ConfirmAction) | refusal | code | invite | askKey | picker
                          (enum at SettingsStore.swift:7; SheetKind.escCloses: only .progress refuses Esc,
                           FlowRunner.swift:71-72)

 lifecycle:
   present*: sheet = .<case>
   Esc / Cancel / success -> dismissSheet (:789) [blocked for .progress]
   confirm(action) (:636) -> sheet=nil -> run ConfirmAction
   ConfirmAction cases (:32): run(argv,done) | runKeyed(kinds) | runChoice | runForCode |
                              flow(FlowStepPlan) | stopServing | rollBack(op)
```

`collectKeys` (:543-553): chains one `.askKey` sheet per `KeyKind`, accumulating
`[envName: value]`; each sheet's `onSubmit` recurses into the next; cancel leaves
`then` un-called (action silently dropped). `runWith` (:555-558): no keys ->
`writeCLI` (= `MutationQueue.run`, wired `StatusItemController.swift:214`); keys ->
`AskedKeyCommand.spawn` (keys in child env only). `runKeyed` (:560-572) refreshes after
the verb and reloads members when `argv` contains `"member"`.

`dismissSheet` askKey-Esc rule (:794-795): if a roster request is pending and never
loaded, Esc marks `members.failed` so the Members tab does not spin forever.

Destructive confirms render Cancel as the `.defaultAction` (Return cancels, never
confirms; `Sheets.swift:240-246`).

### 2.8 `sm-bar-flow` -- FlowRunner / FlowRun (multi-step flows)

Sources: `mac/Sources/ShareBarCore/Settings/FlowRunner.swift:6-63`,
`mac/Sources/ShareBarCore/Settings/AddFlow.swift:84-170`,
`SettingsStore.swift:736-783`.

```
 FlowRun.phase (:85-92):
   running --line {"progress":...}--> running (step pointer advances, of-total corrected :117)
   running --stop()--> stopping --exit--> stopped(at: step)
   running --exit 0--> done | --exit !=0--> failed(sentence,next)
   isActive = running | stopping (:167)
```

- Spawn: `CLI.spawnCancellable(argv, env = SHARE_ERROR_JSON + SHARE_PROGRESS=1 + asked
  keys)` (:37-56). Output chunks -> `ProgressStream.feed` under `lock`; each line ->
  `mutate { apply(line) }`.
- `mutate` calls `onChange` **inside the NSLock** (:29-34) so snapshots arrive in order.
- `stop()` (:58-63): marks `.stopping`, then `job.cancel()` = TERM group, KILL after 3 s.
- `SettingsWindowController` 8 s refresh timer skips while `flow?.isActive`
  (`SettingsWindowController.swift:55-60`) so a progress sheet is not torn mid-flow.
- `FlowKind` 4 flows with fixed `stepNames` (join 6, setup-tunnel 8, setup-r2 16,
  setup-members 5; `AddFlow.swift:5-19`); unknown/newer CLI step names fall back to the
  raw journal name (`StepCopy`).
- `FlowRun` staleness guard at `SettingsStore.swift:746`: `guard flow?.kind == run.kind
  || flow == nil` before `flow = run`.

### 2.9 `sm-bar-members` -- MembersStore request generation

Source: `mac/Sources/ShareBar/Settings/MembersStore.swift` (76 lines).

```
 states per request: (none) -> newRequest() -> requestCounter++
 loadMembers: request = newRequest() -> await CLI -> isCurrent(request)? -> loaded/failed
 newest-write-wins: a stale response is dropped by `isCurrent` (:32)
 shouldRequest: 1 s debounce (:36-41)
 loaded() then applies point(at:) if a Needs-a-look highlight is pending (:51)
```

Loads happen on tab open and after member verbs (`MembersActions.swift:20-51`); never on
the 60 s poll. `member ls --json` runs through `AskedKeyCommand` when keys were asked
(:41).

### 2.10 `sm-bar-hits` -- lazy per-row hits reads

Source: `StatusItemController.swift:1025-1097`, `menuNeedsUpdate`/`menuWillOpen`/
`menuDidClose` (:1167-1190).

```
 menu open -> menuNeedsUpdate: cancelHits + hitsCache.removeAll + triggerRefresh
 row submenu open (menuWillOpen): requestHits(profile,rowID)
   -> spawnCancellable("hits") -> on finish: cache[(profile,id)] = line
      (a job cancelled mid-flight never caches: "killed-process garbage" guard ~:1067)
 top-level menuDidClose -> cancelHits + hitsCache.removeAll
   (row submenu close does NOT clear: boundary is the top-level menu)
```

### 2.11 `sm-bar-attention` -- AttentionNotifier priming

Source: `mac/Sources/ShareBarCore/Popover/AttentionNotify.swift` (116 lines).

Fact keys: `offline:<profile>:<machine>`, `expiry:<profile>:<id>` (within `expirySoon =
86400` s :47), `member:<lineID>`.

```
 first read -> primed=true, seen=current facts, NO announcements (:103-104)
 later reads -> announce facts in keys-not-seen; seen=keys
 profile absent from roster -> its prior keys are kept in `seen` (:91)
 toggle switched on, or roster first arrives -> those facts prime, not announce
```

### 2.12 `sm-bar-setup-window` -- SetupWindowModel job lifecycle

Sources: `mac/Sources/ShareBar/SetupWindowModel.swift`,
`SetupWindowController.swift`.

```
 idle --setUp() [canSetUp: hostname valid or quickMode]--> isRunning
 isRunning --job.result arrives--> guard self.isRunning (:64-68) -> done/failed, onFinished
 isRunning --cancel()/windowShouldClose--> terminateRunningJob (TERM/KILL group),
              statusLine="Setup cancelled; Set Up again to finish."
 app quit -> SetupWindowController.terminateActiveJob() (:41-43)
 single instance: static `active` (:20); success registers SMAppService.mainApp (:82-90)
```

### 2.13 Value-level state tables (CLI-owned, app renders)

- `LinkState` (`StateWord.swift:19-61`): `live|offline|paused|expired|revoked|shadowed|
  gate_missing`; `nil`/unknown -> `.live` (SB-04: unknown must never hide a link);
  `canCopy` false for expired/revoked; `canDrag` for live/offline/paused; per-state
  `copyWarning` sentences.
- `MemberStatus` (`StateWord.swift:66-95`): 15 cases
  (adding..invalid); unknown -> show the raw word.
- `Health.of` ordered table (`MenuModel.swift`): error -> schema>1 -> notSetUp ->
  elsewhere -> stopped -> serving -> ok/tunnelDown; `Icon.connected` iff no failure,
  >=1 ok, no attention.
- `ServeSentence` (`Derivation.swift:28-46`): `serve.phase` copy shown only when the
  phase's implied `Health` equals the derived health (SB-02).
- Refusal codes: `bin/handout:49-114` `code_table` (~70 `code|meaning|next` rows);
  consumed via `ErrorLine`/`{"error":{"code":...}}` under `SHARE_ERROR_JSON=1`.

## 3. Findings (ranked)

No P0 found. The concurrency design is deliberate and mostly well-guarded; the real bugs
are edge-window races and stale-state gaps.

### P1

**F1. Quit-time undo commit can silently drop pending removes.**
`PopoverStore.closed(commitSynchronously:)` collects `.run` effects into a detached task
bounded by a 10 s semaphore (`PopoverStore.swift:319-332`). Those argvs go through
`runCLI` = `MutationQueue.run` (wired `StatusItemController.swift:212`), so they chain
behind any in-flight job. If a gated `add --access` is mid-wait (it can block the queue
for minutes, `MenuModel.swift:67-68`), the committed `rm`/`revoke` verbs never run
before the process exits. The undo state is in-memory only: on relaunch the links are
still live, with no record the user asked for removal. Scenario: user removes a link,
quits the app within 6 s while a gated add is running. Fix for Phase 3: persist pending
undos (e.g. append to a journal file) or bypass the queue with a deadline-bounded direct
spawn for the quit path.

**F2. SetupWindowModel: a cancelled/failed job's async result clobbers a rerun.**
`setUp()` captures `job` and, on `await job.result`, guards only `self.isRunning`
(`SetupWindowModel.swift:61-76`). Sequence: `cancel()` -> TERM -> result arrives and its
`DispatchQueue.main.async` block is enqueued; user clicks Set Up again before the block
runs -> `isRunning` is true again -> the OLD job's block passes the guard, sets
`isRunning=false`, `job=nil`, writes the OLD exit status, and calls `onFinished`
(possibly closing the window on a stale success). The new run's own completion then hits
`guard self.isRunning` and returns early: window stuck, `cancel()` can no longer reach
the job (`self.job == nil`). Fix: compare job identity (`self.job === job`) or carry a
run counter instead of the `isRunning` guard.

**F3. Overlapping `performMutation` calls clobber shared `working`/timer state.**
`beginMutating` (`StatusItemController.swift:835-845`) sets `working`, `runningIsAdd`
(:87, 805) and one shared `stopWaitingTimer`; `endMutating` (:848-852) clears all three
unconditionally. Two overlapping mutations (e.g. user triggers `stop` then immediately
`add`); the first finisher's `endMutating` clears the indicator and kills the second's
Stop Waiting timer while it is still queued/running. Effects: no Working header during
the second mutation, and no Stop Waiting escape if it hangs (queue jobs have no timeout
by design, `CLI.swift:252`). Fix: reference-count the mutation depth, or tie
`working`/timer to the specific in-flight mutation (e.g. clear only when the queue is
empty).

**F4. Post-add URL diff can copy the wrong link; 3 s window vs 20 s read.**
`newRowURL` polls `rows(of: profile)` for at most 12 x 250 ms (`PopoverStore.swift:
422-429`) after `onChanged()` fired a `fresh` refresh whose `profiles` call can take up
to the 20 s timeout (`CLI.swift:106`). Two failure shapes: (a) the refresh outlasts the
3 s poll -> `fallbackURL == nil` -> `.copied(url: "")` -> link published but not copied
("Published: name" toast only); (b) a member publishes in the same window on a
multi-member tenant -> `added.first` picks THEIR row -> a foreign URL lands on the
user's pasteboard. Fix: extend the wait to cover the refresh timeout and match by
`name == title` only (drop the `?? added.first` fallback at :426, or require a single
added row).

### P2

**F5. First-launch `.other` failure renders `.ready` with an empty list.**
`AppState.of` returns `ready` when `profiles == nil` and `failure` is any non-nil,
non-cliMissing/oldCLI value (`AppState.swift:18`). A first-ever `profiles` read that
fails transiently (timeout) shows an empty list + stale marker rather than an error or
loading panel; `update` also skips `.profilesChanged` when `profiles == nil`
(`PopoverStore.swift:150-152`), so a stale `.issues` mode survives over the cliMissing
panel too. Fix: return a distinct failure panel for `profiles == nil && failure ==
.other` (e.g. "Can't read tenants. Try again."), and send `profilesChanged` on nil when
the previous value was non-nil.

**F6. `hotkey` during `dropTarget` silently eats the pending drop.**
`.hotkey` collapses any non-firstRun mode to `list` (`PopoverState.swift:239-245`); a
subsequent `.drop`/`.dragLeave` is then a no-op (`drop` requires mode `.dropTarget`,
:258-261). Ctrl-Opt-S mid-drag -> the drop does nothing. Fix: either make `hotkey` a
no-op in `dropTarget` or route the drop through `publishStarted` semantics.

**F7. Second `openMenu` while a menu is open is ignored.**
`openMenu` is gated `if case .list = mode` (`PopoverState.swift:281-282`): a context
invocation on a different row while `.menu` is open does not retarget the menu to the
new row. Fix: in `.menu`, replace `id` in place (`mode = .menu(id: id, prev: prev)`).

**F8. `members.askPending` leak when a roster already exists.**
`dismissSheet` resets `askPending` only when `members.list == nil`
(`SettingsStore.swift:794-795`); cancelling an askKey sheet after a roster was already
loaded leaves `askPending` true forever (`MembersActions.swift:24` sets it before
`collectKeys`; the cancelled `then` never runs). Cosmetic but sticky. Fix: reset
`askPending` unconditionally on askKey dismiss.

**F9. `FlowRunner.onChange` invoked under `NSLock` -- re-entrancy hazard.**
`mutate` calls `onChange(current)` inside `lock` (`FlowRunner.swift:29-34`). If a
subscriber ever calls `stop()`/`mutate` synchronously from inside `onChange` on the same
thread, the non-recursive NSLock deadlocks. Today's subscriber only assigns `flow`
(`SettingsStore.swift:736-749`), so it is latent; pin the contract with a doc note or
dispatch `onChange` outside the lock (order can be preserved with a serial queue).

**F10. `.holdUndo(held:false)` and `.remove` edge semantics.**
Releasing Undo focus restarts EVERY pending undo's window and re-arms footer expiry
(`PopoverState.swift:319-324`) -- intended per the comment, but it lets a user extend
any older undo indefinitely by toggling focus. Also `.remove` clears `undoHeld` only
when `pending.isEmpty` (:313) -- a held focus surviving a remove gets cleared on the
next tick (:330); consistent but worth noting in the spec.

**F11. `ProgressScanner` 4 KB cap drops a split progress line.**
`pending` resets when > 4096 (`PublishFlow.swift:57,77`); a `{"progress"` payload split
across the cap boundary loses that step name (placeholder shows the previous step).
Cosmetic.

**F12. Menu-open refresh dropped while a run is in flight.**
`menuNeedsUpdate` fires a plain `triggerRefresh` (`StatusItemController.swift:1173`)
which `RefreshGate.request` drops during a run (`RefreshGate.swift:12-14`). The
in-flight run usually answers it, but if that run started long ago the menu shows
minutes-old data. Consider `fresh` on menu open, or age-checking the in-flight run.

### P3 (spec notes, not bugs)

- `.drop`/`.publishStarted` for index 0 vs `publishStarted` for the rest: when a drop
  arrives without a preceding `dragEnter` (no `.dropTarget`), path 0's `.drop` no-ops so
  it publishes with no placeholder row (`PopoverStore.swift:370-372`); the add still
  runs.
- `removeBulk` overwrites `footer` unconditionally (`PopoverStore.swift:256-258`),
  clobbering a failure toast.
- `AllLinksStore.pendingToast` reflects the popover's newest footer text, which may be
  an unrelated toast (`AllLinksStore.swift:64`).
- Both windows ticking: popover clock + AllLinks clock can both drive `popover.tick()`
  (`AllLinksWindowController.swift:31-33`, `AllLinksStore.swift:66`); deadline-based,
  harmless.
- `AttentionNotifier.seen` keeps stale fact keys for absent profiles (`AttentionNotify.
  swift:91`); unbounded growth bounded by history, tiny.
- `selectTenant` during an open `.menu` mode leaves the menu anchored to a row id that
  may vanish from the new tenant's list; subsequent actions no-op through `row(id) ==
  nil`.
- `commitBulk` on `.close` order: `.close` commits bulk too, so quit covers the
  AllLinks-closed-without-commit path.
- `hasPrintedLink` treats any `http://` line as success (`PopoverStore.swift:413-415`)
  -- an `http://` hint line in stdout would suppress the fallback diff; low risk.

## 4. Rev D Handoff Notes for Builder 2C

- Spec-sync mechanism: `PopoverState.specTable`/`transitions`
  (`PopoverState.swift:398-443`) is an executable mirror of `### Components & states`;
  if Rev D restates the popover SM, keep the clause strings identical or the
  spec-checking test fails.
- Effects-as-values (`PopoverEffect` :122-129) and argv-shape validation
  (`JournalRun.swift`, `MembersModel.argv` leading-dash guard, `LinkRemoval.allowed`)
  are the security boundary pattern to cite in Rev D.
- `SHARE_ERROR_JSON=1` (`MutationQueue.swift:30`) + `{"error":{"code","message","next"}}`
  is the refusal contract; `code_table` lives at `bin/handout:49-114`.
- `schema > 1` -> `oldCLI` is the forward-compat contract (`Snapshot.swift` fold).
- Distinct lifecycle boundaries to name in Rev D: menu open/close (hits cache),
  popover open/close (monitors + non-bulk undo commit), AllLinks close (bulk commit),
  willTerminate (all commits + setup job kill + 10 s bound).
