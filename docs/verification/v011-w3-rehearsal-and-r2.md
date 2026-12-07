# Proof of done: v011-w3-rehearsal-and-r2

Date: 2026-12-07. Branch: `fix/v011-w3-rehearsal-and-r2`. Issues: #106, #93, #94, #95, #96. Audit rows B13 to B16 of `docs/research/2026-12-07-cli-worker-sm-audit.md`.

| Item | Before | After |
|---|---|---|
| B13 | `migrate`'s already-copied check matched the row's name as a regex, so a name with regex bytes was never "already on B" and got copied twice | An exact three-field awk compare treats the name as a string |
| B14 | `setup`'s step-3 ingress PUT wrote a fixed two-rule list, dropping every `--host` rule on a rerun; those links answered 404 | The `--host` rules are rebuilt from the index, between the site rule and the `http_status:404` catch-all |
| B15 | A conditional PUT whose first try committed but answered 429/5xx was retried into a 412 and read as "id taken" | A 412 after more than one try GETs the key; our own md5 under it settles the write as 200 |
| B16 | `migrate` swept expired rows only after the copy, so a row that expired during the move was still copied and verified | A quiet prune runs before the row split; the copy and verify loops skip a row that expires during the move |
| #93 | `add` printed no expiry; a user ran `ls` to learn it | `add` prints `handout: expires <date>` (or `expires never`) on stderr; the bare link stays the first stdout line |
| #94 | The `nothing answers on 127.0.0.1:<port> yet` warning had only the positive test | The suite now also checks no warning prints when a listener answers on the port |
| #95 | `join` ended on the internal member id | It ends with `next: handout add <file\|dir> shares it on <host> as <name>` |
| #96 | `hits` counted the owner's own requests with no way out | `hits --others <id>` drops loopback requests carrying no `Cf-Connecting-Ip`; tunnel profiles only |
| #106 | The row 6 watcher raced: `stage_publish` logs PUBLISH before the `mv`, so a pub/ change between the loop-top grep and the inner check read as a violation | The exit marker is re-checked after the observation inside the loop body; rows 7 and 11 got the same fix |

## Proof

Each command runs from the repo root in a tagless shallow clone (`git clone --depth 1 --no-tags`). They need `caddy`, `jq` and `pandoc`, and no Cloudflare account.

```
Command: /bin/bash -n bin/handout && shellcheck bin/handout
Exit: 0
Output:
(no output)
Verdict: PASS
```

```
Command: bash scripts/check.sh --fast
Exit: 0
Output:
check-no-tenant-leak: PASS (987 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 97 sections, 3 shards, each section in exactly one
check: all clear
Verdict: PASS
```

Trimmed to 4 lines. In a shallow clone `check.sh` skips PR shape with a note, because there is no base ref.

```
Command: SHARE_TEST_PORT_BASE=44300 SHARE_TEST_ONLY='add \+ auto-start|live shares|hits, ttl, rm|source removed|host links: expiry|dry seam and r2_call|access: a login gate|gated add, rm, prune|migrate: moving|byte identity' bash tests/share.sh
Exit: 0
Output:
1334 checks, PASS (filtered by SHARE_TEST_ONLY: 53 sections ran, the rest skipped)
Verdict: PASS
```

The filter names the touched sections; the group mechanism pulls the fixture sections they read. `tests/share.sh` loads `tests/members.sh`, which does not run alone.

```
Command: SHARE_TEST_PORT_BASE=44400 SHARE_TEST_ONLY='member machine' bash tests/share.sh
Exit: 0
Output:
62 checks, PASS (filtered by SHARE_TEST_ONLY: 8 sections ran, the rest skipped)
Verdict: PASS
```

The join next-step check (`mm MB-06: join's last line names the member, the tenant host and the next command`) is in this section.

The same two runs under `/bin/bash` (macOS system bash 3.2) pass: 1383 checks for the combined filter, including the member-machine sections.

## Negative control

Each control breaks one guard in `bin/handout` with `scripts/negctl.sh`, which wants green, red, then green again. All seven exited 0; the Output lines below are each red run's failing checks.

B15: the break removes the `r2_put_confirm` call from the dry retry loop, the same state the live path had before the fix.

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='dry seam and r2_call' bash tests/share.sh 2>&1 | grep -E 'FAIL|ABORTED|checks, '\"" "sed -i '' '5022d' bin/handout"
Exit: 0
Output:
  FAIL  B15: a committed PUT whose answer was lost settles 200 through the retry's 412: expected 'code=200', got 'code=412'
  FAIL  B15: two PUTs then the confirming GET: expected '2 1', got '2 0'
  FAIL  B15: the foreign body was fetched once for the compare: expected '1', got '0'
3/1322 FAILED
Verdict: RED, as expected
```

#93: the break deletes the two stderr expiry lines (`add` and `add --cloud`).

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='add \\+ auto-start' bash tests/share.sh 2>&1 | tail -30\"" "sed -i '' '991d;4494d' bin/handout"
Exit: 0
Output:
  FAIL  add prints the expiry date on stderr, after the bare link on stdout: expected '0|1', got '0|0'
  FAIL  add --ttl never says expires never: expected '1', got '0'
2/605 FAILED
Verdict: RED, as expected
```

B14: the break empties the rows feed of the step-3 ingress build, the old fixed two-rule shape.

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='host links: expiry' bash tests/share.sh 2>&1 | grep -E 'FAIL|ABORTED|checks, '\"" "sed -i '' 's#done < <(rows | awk#done < <(printf \"\" | awk#' bin/handout"
Exit: 0
Output:
  FAIL  B14: the rerun's ingress keeps the --host rule of the row still in the index: expected '1', got '0'
1/25 FAILED
Verdict: RED, as expected
```

#95: the break deletes the `next:` line of `cmd_join`.

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='member machine' bash tests/share.sh 2>&1 | grep -E 'FAIL|ABORTED|checks, '\"" "sed -i '' '/next:       \\\$me add/d' bin/handout"
Exit: 0
Output:
  FAIL  mm MB-06: join's last line names the member, the tenant host and the next command: expected '1', got '0'
1/62 FAILED
Verdict: RED, as expected
```

#96: the break renames the `--others` case arm, so the flag is read as the id.

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='live shares' bash tests/share.sh 2>&1 | grep -E 'FAIL|ABORTED|checks, '\"" "sed -i '' 's/--others) others=1/-xothers) others=1/' bin/handout"
Exit: 0
Output:
  FAIL  hits --others drops the owner's own loopback requests: expected '1', got '0'
  FAIL  hits --others still counts a real visitor: expected '1', got '0'
2/605 FAILED
Verdict: RED, as expected
```

B13: the break puts back the regex match (`~` for `==`), the defect the audit row describes.

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='migrate: moving' bash tests/share.sh 2>&1 | grep -E 'FAIL|ABORTED|checks, '\"" "sed -i '' 's/\\\$2 == name/\\\$2 ~ name/' bin/handout"
Exit: 0
Output:
  FAIL  B13: migrate exits 0 with a regex-named row already on B: expected '0', got '1'
  FAIL  B13: the row is skipped, not re-imported: expected '1', got '0'
2/1322 FAILED
Verdict: RED, as expected
```

B16: the break removes the quiet prune before the row split, so an expired row is copied as before.

```
Command: bash scripts/negctl.sh "bash -o pipefail -c \"SHARE_TEST_ONLY='migrate: moving' bash tests/share.sh 2>&1 | grep -E 'FAIL|ABORTED|checks, '\"" "sed -i '' '1482d' bin/handout"
Exit: 0
Output:
  FAIL  B16: the expired row is unpublished on A, never copied nor verified: expected '1 0', got '0 2'
  FAIL  B16: B holds no row or tree of it, A's index.migrated neither: expected '0 0 0', got '0 0 1'
2/1322 FAILED
Verdict: RED, as expected
```

## Not proven

- The live legs (`tests/e2e.sh`, `e2e-r2.sh`, `e2e-tenant.sh`, `e2e-migrate.sh`) need a Cloudflare zone and token; the B14 and B15 Cloudflare calls are proven through the curl stand-in and the dry seam.
- The full unsharded suite (`bash tests/share.sh` with no filter) is what the three CI shards run; the runs above cover every touched section under both bash and `/bin/bash` 3.2.
