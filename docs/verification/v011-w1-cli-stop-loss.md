# Proof of done: v011-w1-cli-stop-loss

Date: 2026-12-07. Branch: `fix/v011-cli-stop-loss`. Issue: #100. Audit rows B01, B02, B04 and B12 of `docs/research/2026-12-07-cli-worker-sm-audit.md`.

| Bug | Before | After |
|---|---|---|
| B01 | A second `add` of one `--host` name wrote two Caddy blocks for one address, and every link went down | The second `add` is refused and names the link that holds the name |
| B02 | `leave` on the default profile moved every other profile's files to the Trash | `leave` moves only the profile's own files; `profiles/` is never touched |
| B04 | An expired `--host` link stayed public when Cloudflare refused the DNS delete | `prune` unpublishes first; the name waits in `host-pending` for a token |
| B12 | `leave` never finished with no `trash` command | It finishes; the files are in `~/share/trash` |

## Proof

Each command runs from the repo root in a tagless shallow clone (`git clone --depth 1 --no-tags`). They need `caddy`, `jq` and `node`, and no Cloudflare account.

```
Command: bash scripts/check.sh --fast
Exit: 0
Output:
check-no-tenant-leak: PASS (972 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 90 sections, 3 shards, each section in exactly one
check: all clear
Verdict: PASS
```

Trimmed to 4 lines. In a shallow clone `check.sh` skips PR shape with a note, because there is no base ref.

```
Command: SHARE_TEST_PORT_BASE=42700 SHARE_TEST_ONLY='^(host links: |members: leave beside)' bash tests/share.sh
Exit: 0
Output:
42 checks, PASS (filtered by SHARE_TEST_ONLY: 3 sections ran, the rest skipped)
Verdict: PASS
```

About 30 seconds. The same run with `/bin/bash` 3.2 first on `PATH` also passes all 42 checks.

## Red on main first

The tests were written and run before the fix, on `bin/handout` from 66097a8 (`origin/main`). To repeat it with full history: check out commit dbebdfa, which holds the tests and no fix.

```
Command: SHARE_TEST_PORT_BASE=41100 SHARE_TEST_ONLY='^(host links: |members: leave beside)' bash tests/share.sh
Exit: 1
Output:
  FAIL  a second add of the same --host is refused and names the link that holds it: expected '1|1', got '0|0'
  FAIL  the Caddyfile is still one Caddy accepts: expected '0', got '1'
  FAIL  a later plain add serves: expected '200', got '404'
  FAIL  after stop and start both links serve: expected '200|200', got '000|000'
  FAIL  a login cert, no API token, the DNS delete refused: the expired link is down all the same: expected '404|0|0', got '200|1|1'
  FAIL  the second profile still lists its link: expected '1', got '0'
  FAIL  with no trash command leave finishes: config and keys gone, record left, no journal: expected '0|0|0|left|', got '1|1|0|left|'
24/43 FAILED
Verdict: RED, as expected
```

Trimmed to 7 of the 24 failures, at least one for each bug.

## Negative control

Each control breaks one guard in `bin/handout` with `scripts/negctl.sh`, which wants green, red, then green again. All four ran in the shallow clone and exited 0.

```
Command: bash scripts/negctl.sh "SHARE_TEST_PORT_BASE=42700 SHARE_TEST_ONLY='^host links: expiry' bash tests/share.sh" "perl -pi -e 's/ == prune \]\] .. host_rm/ == never ]] || host_rm/' bin/handout"
Exit: 0
Output:
  FAIL  a login cert, no API token, the DNS delete refused: the expired link is down all the same: expected '404|0|0', got '200|1|1'
5/22 FAILED
Verdict: RED, as expected
```

The break puts the Cloudflare call back in front of the unpublish, and the expired link answers 200 again. The Output lines are from the red run, trimmed to the first of 5 failures.

| Bug | Section | Break | Red run |
|---|---|---|---|
| B01 | `^host links: one` | `perl -ni -e 'print unless /-z .holder \]\] /' bin/handout` (the refusal) | 5/25 FAILED |
| B02 | `^members: leave beside` | `perl -pi -e 's/.profiles.ops\) continue/\|ops) continue/' bin/handout` (the skip of `profiles/`; type a plain pipe for `\|`) | 5/21 FAILED |
| B04 | `^host links: expiry` | the block above | 5/22 FAILED |
| B12 | `^members: leave beside` | `perl -pi -e 's/^  leave_root$/  to_trash "\$root"/' bin/handout` (the whole root again) | 6/21 FAILED |

## External / full-history benchmark

The full shards need git tags, so a tagless clone cannot run them.

```
Command: CHECK_PR_BODY='Closes #100' bash scripts/check.sh --fast --shards
Exit: 1
Output:
  ok    shard chain (port base 46100, 1113s)
  ok    shard members-a (port base 46200, 642s)
  ok    shard members-b (port base 46300, 291s)
shards: 1113s wall clock, 3 shards, 0 failed
check: 1 failed
Verdict: PASS for the shards
```

The run was on 909a6e0. The one failure was PR shape, because this proof file was not committed yet. One small cleanup of `leave_root` came after it; both `members: leave` sections ran again on the final code and passed.

## Not proven

- No live Cloudflare leg ran. The DNS refusal comes from a `curl` stand-in that answers as the API does for a login cert.
- `add` still exits 0 when the config is valid and the reload itself fails (Caddy gone, or its socket dead). An existing check asserts that, so the audit's third B01 idea is left for the wave on honest results.
- `rm` of a `--host` link still stops, with an error and the link up, when Cloudflare refuses the DNS delete. Only expiry changed.
- A live or `--host` link is still served between its expiry and the next prune, up to an hour (B17).

## Rollback

Revert the commit. An older `handout` ignores `host-pending`; delete the CNAMEs it lists in the Cloudflare dashboard.
