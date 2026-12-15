# Proof of done: serve-nonzero-on-tunnel-drop

Date: 2026-12-15
Branch: fix/serve-nonzero-on-tunnel-drop

`cmd_serve` traps `SIGINT` and `SIGTERM` into `exit 0` so foreground Ctrl-C and service-less `handout stop` exit cleanly. Because `svc_install` wrote `KeepAlive.SuccessfulExit=false` on macOS (`Restart=on-failure` on Linux), an external `SIGTERM` to `handout serve` caused `launchd` to treat `exit 0` as an intentional clean stop and never restart the daemon. This PR changes `svc_install` to `KeepAlive=true` (`Restart=always` on Linux), because deliberate stops already run `launchctl bootout` or `systemctl --user stop`, and tightens `cmd_serve` (`*Z*` zombie matching, `serve_child_alive` on Caddy startup, interruptible `nap_pid` during `.serve-exit` polling, and `[[ -n $tunnel_pid ]]` guard while keeping the non-zero exit guard when `cloudflared` or Caddy exits on its own).

## Green runs

```
Command: /bin/bash -n bin/handout && /bin/bash -n install.sh && /bin/bash -n tests/handout.sh && echo "bash32 parse: ok"
Exit: 0
Output:
bash32 parse: ok
Verdict: PASS
```

```
Command: shellcheck bin/handout install.sh tests/handout.sh tests/members.sh tests/e2e.sh tests/ci/*.sh demo/render.sh mac/*.sh && bash tests/ci/shard-check.sh && bash tests/ci/shard-check-test.sh
Exit: 0
Output:
shard-check: 103 sections, 3 shards, each section in exactly one
  ok    the committed shards cover every section once (exit 0)
        shard-check: 103 sections, 3 shards, each section in exactly one
  ok    a new section in no shard turns it red (exit 1)
        shard-check: no shard runs section: members: a section no shard names
  ok    a section in two shards turns it red (exit 1)
        shard-check: 2 shards run section: members: member rm and member purge (TASK-2d) (members-a members-b)
  ok    a shard that names no section turns it red (exit 1)
        shard-check: shard extra names no section
Verdict: PASS
```

```
Command: HANDOUT_TEST_PORT_BASE=46500 HANDOUT_TEST_ONLY='^serve: ' bash tests/handout.sh
Exit: 0
Output:
=== serve: a dead Caddy ===
  ok    serve runs with Caddy and the tunnel up: serving and ready
  ok    Caddy dead under a live tunnel: state is not ready
  ok    serve ends with a failure, records caddy_failed and takes cloudflared with it
  ok    a Caddy that exits 0 by itself is a failure too: the login service restarts only a failed serve
  ok    stop still ends serve at once, with exit 0 and no Caddy left
=== serve: tunnel drop and service KeepAlive ===
  ok    tunnel drop (exit 0): serve starts ready with cloudflared child
  ok    tunnel drop (exit 0): serve exits non-zero, records cloudflared_died, stops Caddy and pidfile
  ok    negative control: mutation drops the exit-0 guard
  ok    negative control: without the guard, cloudflared exit 0 returns 0 from serve
  ok    tunnel drop (exit 1): serve exits non-zero, records cloudflared_died, stops Caddy
  ok    tunnel drop (SIGKILL): serve exits non-zero, records cloudflared_died, stops Caddy
  ok    deliberate SIGINT: serve exits 0 quickly and reaps Caddy, metrics, pidfile
  ok    deliberate SIGTERM: serve exits 0 quickly and reaps Caddy, metrics, pidfile
  ok    SIGTERM during stale .serve-exit poll: exits 0 promptly and reaps Caddy
  ok    LaunchAgent plist sets KeepAlive=true, drops SuccessfulExit/Crashed, keeps ThrottleInterval=30
  ok    LaunchAgent plist passes plutil -lint
  ok    stop with installed plist calls launchctl bootout, exits 0, records stopped, stops Caddy
  ok    systemd unit sets Restart=always, drops Restart=on-failure, keeps RestartSec=30
  ok    stop with installed unit calls systemctl stop, exits 0, records stopped, stops Caddy
(trimmed section skips and leak checks; 0 leaks)
32 checks, PASS (filtered by HANDOUT_TEST_ONLY: 2 sections ran, the rest skipped)
Verdict: PASS
```

```
Command: HANDOUT_TEST_PORT_BASE=46600 HANDOUT_TEST_ONLY='^r2 backend: byte identity' bash tests/handout.sh
Exit: 0
Output:
=== r2 backend: byte identity of existing installs (compat) ===
  ok    row 1: ls tags each link (machine or live), its type, and by=
  ok    row 1: state rows gain storage, type, by; the top gains r2: false
  ok    row 1: the Caddyfile changes only by listed rows, the 404 catch-all and X-Share-Served
  ok    row 1: KeepAlive is unconditionally true in the new plist
  ok    row 1: every artifact byte-identical but the listing additions
(trimmed core and r2 sections; 52 sections ran)
1325 checks, PASS (filtered by HANDOUT_TEST_ONLY: 52 sections ran, the rest skipped)
Verdict: PASS
```

```
Command: bash scripts/check-owners.sh && bash scripts/secret-scan.sh && bash scripts/check-no-tenant-leak.sh && bash scripts/check-features-sync.sh && BASE_SHA="$(git merge-base origin/HEAD HEAD)" HEAD_SHA="$(git rev-parse HEAD)" PR_TITLE='fix(serve): keep login service alive on exit and test tunnel drop' PR_BODY='no-board-row: Watchkeeper Alert 3705 / item 854 production incident fix' bash scripts/pr-shape.sh && shellcheck --severity=warning scripts/*.sh .githooks/pre-commit .githooks/pre-push
Exit: 0
Output:
owners: 18 paths, all have a row
secret-scan: 1086 tracked files, no secret found
check-no-tenant-leak: PASS (1076 tracked files, 0 leaks)
features-sync: PASS (37 rows, 36 shipped, 0 package reminder(s))
pr-shape: 0 failed
Verdict: PASS
```

```
Command: swift test --package-path mac
Exit: 0
Output:
Executed 521 tests, with 0 failures (0 unexpected) in 10.422 (10.452) seconds
Verdict: PASS
```

```
Command: HANDOUT_TEST_PORT_BASE=46100 bash tests/ci/run-shard.sh chain
Exit: 0
Output:
1950 checks, PASS (filtered by HANDOUT_TEST_ONLY: 79 sections ran, the rest skipped)
Verdict: PASS
```

```
Command: HANDOUT_TEST_PORT_BASE=46200 bash tests/ci/run-shard.sh members-a </dev/null
Exit: 0
Output:
193 checks, PASS (filtered by HANDOUT_TEST_ONLY: 7 sections ran, the rest skipped)
Verdict: PASS
```

```
Command: HANDOUT_TEST_PORT_BASE=46300 bash tests/ci/run-shard.sh members-b
Exit: 0
Output:
215 checks, PASS (filtered by HANDOUT_TEST_ONLY: 17 sections ran, the rest skipped)
Verdict: PASS
```

## Negative control

1. Revert `bin/handout` to `origin/main` (restoring `KeepAlive.SuccessfulExit=false` and `Restart=on-failure`):

```
Command: HANDOUT_TEST_PORT_BASE=46500 HANDOUT_TEST_ONLY='^serve: tunnel drop' bash tests/handout.sh
Exit: 1
Output:
      0s  names: SPEC-012 R1a shared resolution probe
      0s  names: SPEC-012 R1b migrate fixtures
      0s  NEGATIVE CONTROL: a host outside hosts must not serve
      0s  process leaks
      0s  self-test: an aborted run reports ABORTED, never a clean summary
      0s  state groundwork: shared fixtures
      0s  stop
  total 46s
=== waits: 5 s or more of work before a check (the check that ended the stretch) ===
     11s  LaunchAgent plist sets KeepAlive=true, drops SuccessfulExit/Crashed, keeps ThrottleInterval=30
     11s  systemd unit sets Restart=always, drops Restart=on-failure, keeps RestartSec=30

2/27 FAILED
--- serve.log
--- caddy.log
Verdict: RED, as expected

Broke: git checkout origin/main -- bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

2. Disable the child exit-0 to non-zero guard (`[[ $wrc != 0 ]] || wrc=1`) in `bin/handout`:

```
Command: HANDOUT_TEST_PORT_BASE=46500 HANDOUT_TEST_ONLY='^serve: tunnel drop' bash tests/handout.sh
Exit: 1
Output:
      0s  names: SPEC-012 R1a shared resolution probe
      0s  names: SPEC-012 R1b migrate fixtures
      0s  NEGATIVE CONTROL: a host outside hosts must not serve
      0s  process leaks
      0s  self-test: an aborted run reports ABORTED, never a clean summary
      0s  state groundwork: shared fixtures
      0s  stop
  total 46s
=== waits: 5 s or more of work before a check (the check that ended the stretch) ===
     10s  LaunchAgent plist sets KeepAlive=true, drops SuccessfulExit/Crashed, keeps ThrottleInterval=30
     10s  systemd unit sets Restart=always, drops Restart=on-failure, keeps RestartSec=30

2/27 FAILED
--- serve.log
--- caddy.log
Verdict: RED, as expected

Broke: perl -i -pe 's/\[\[ \$wrc != 0 \]\] \|\| wrc=1/:/' bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

In addition, `serve: tunnel drop and service KeepAlive` runs an inline negative control that mutates `[[ $wrc != 0 ]] || wrc=1` on a scratch copy of `bin/handout` and verifies `serve` exits `0` when `cloudflared` exits `0` without that guard.

## Not proven

- Live Cloudflare tunnel e2e legs (`tests/e2e*.sh`) were not run; `serve` tests use a stub `cloudflared` and real `caddy` on loopback ports.
- Real `launchd` and `systemd` sessions on the host were not touched; `service install` and `stop` were verified via `plutil -lint` and logged `launchctl`/`systemctl` stubs, plus real signal handling against `bin/handout serve`.
- Existing hosts retain their previously generated `LaunchAgents` plist (`KeepAlive.SuccessfulExit=false`) until `handout service install` is re-run per installed profile after upgrading.

## Rollback

Revert this PR commit and re-run `handout service install` per profile if rolling back on-disk LaunchAgent or systemd service files. No data, config, or bucket formats changed.
