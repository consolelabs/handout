# Proof of done: v011-w2-cli-member-edges

Date: 2026-12-07. Branch: `fix/v011-w2-cli-member-edges`. Issue: #105. Audit rows B03 and B05 to B10 of `docs/research/2026-12-07-cli-worker-sm-audit.md`.

| Bug | Before | After |
|---|---|---|
| B03 | A cloud member's plain `add` printed a link that always answered 404 | It publishes to the cloud; `--local` and ports are refused; `state` reads the Worker |
| B05 | Caddy died and `state` still said serving and ready | `state` is not ready, and `serve` ends with a failure so the login service restarts it |
| B06 | `setup --r2` on a tenant with an alias turned members off in `share.json` | `members` and `min_cli` stay |
| B07 | `join` into a named profile failed on the default port, with the code spent | It joins; `member add` now invites on port 8785. The member record has the same keys |
| B08 | The rerun line of a member verb lost `--tenant` | It keeps it |
| B09 | A cloud `add` worked while `setup --r2` was dead at its route step | Refused `op_interrupted` at steps 11 to 13 (DEC-37 and JN-16 amended) |
| B10 | A member verb wrote its intent, then stopped on an older Worker | `rm` and `pause` finish and keep the Worker's code; `resume`, `rotate`, a machine `add` and `sync --rebind` are refused before any record or Cloudflare write |

## Proof

Each command runs from the repo root in a tagless shallow clone (`git clone --depth 1 --no-tags`). They need `caddy`, `jq` and `node`, and no Cloudflare account.

```
Command: bash scripts/check.sh --fast
Exit: 0
Output:
check-no-tenant-leak: PASS (985 files scanned, 0 leaks)
features-sync: PASS (37 rows, 36 shipped)
shard-check: 97 sections, 3 shards, each section in exactly one
check: all clear
Verdict: PASS
```

Trimmed to 4 lines. In a shallow clone `check.sh` skips PR shape with a note, because there is no base ref.

```
Command: SHARE_TEST_PORT_BASE=44700 SHARE_TEST_ONLY='^(members: edges: |serve: )' bash tests/share.sh
Exit: 0
Output:
54 checks, PASS (filtered by SHARE_TEST_ONLY: 7 sections ran, the rest skipped)
Verdict: PASS
```

The same run with `/bin/bash` 3.2 first on `PATH` also passes all 54 checks. `tests/share.sh` loads `tests/members.sh`, which holds the six `members: edges:` sections and does not run alone.

## Red on main first

The tests were committed before the fix. To repeat it with full history: check out commit cf93aca, which holds the tests and the `bin/handout` of 6a4c362 (`origin/main`).

```
Command: SHARE_TEST_PORT_BASE=43100 SHARE_TEST_ONLY='^(members: edges: |serve: )' bash tests/share.sh
Exit: 1
Output:
  FAIL  a cloud member's plain add goes to the bucket, the Worker serves the link, and no server starts here: expected '0 1 200 0', got '1 3 404 0'
  FAIL  Caddy dead under a live tunnel: state is not ready: expected 'false', got 'true'
  FAIL  member verbs still run after it: expected '0 0', got '1 1'
  FAIL  join into a named profile works when the default profile is not set up and the invite names its port: expected '0 active 43476', got '1 invited '
  FAIL  member rm an --tenant, killed: the rerun line and its argv name the tenant: expected 'handout member rm an --tenant mx.example.test|member rm an --tenant mx.example.test', got 'handout member rm an|member rm an'
  FAIL  add --cloud is refused op_interrupted, names the route step and the rerun, and writes nothing: expected '1 op_interrupted 1 handout --profile ten setup mx.example.test --r2 --bucket mx-bucket 0', got '0 none 0  2'
  FAIL  pause on an older Worker takes effect, with no upload of this handout's Worker code: expected '0 paused ["aaaaaaa1"] 5 555555555555 0', got '1 pausing [] 5 555555555555 0'
29/53 FAILED
Verdict: RED, as expected
```

Trimmed to 7 of the 29 failures, one for each bug in the order of the table. Two test changes came later. The B07 check got a shorter test root, because a macOS socket path was too long. One B10 check was added: a verb behind a live lease waits, then tests the Worker again before it writes.

JN-16 held the old B09 rule: it asserted that a cloud `add` works with `setup --r2` dead at step 13. `op_step 13` is written before the route is attached, so that link had no route. JN-16 now expects the refusal at 11, 12 and 13, and the add to work at 14.

## Negative control

Each control breaks one guard in `bin/handout` with `scripts/negctl.sh`, which wants green, red, then green again. All seven ran in the shallow clone and exited 0.

```
Command: bash scripts/negctl.sh "SHARE_TEST_PORT_BASE=44700 SHARE_TEST_ONLY='^serve: a dead Caddy' bash tests/share.sh" "perl -pi -e 's/^serve_up\(\) .*/serve_up() { serve_child_alive \"\\\$tunnel_pid\"; }/' bin/handout"
Exit: 0
Output:
  FAIL  serve ends with a failure, records caddy_failed and takes cloudflared with it: expected '1 caddy_failed 0', got 'running  1'
  FAIL  a Caddy that exits 0 by itself is a failure too: the login service restarts only a failed serve: expected '1', got 'running'
2/18 FAILED
Verdict: RED, as expected
```

B05: the break makes `serve` watch cloudflared only, as before, and it keeps running with Caddy dead.

```
Command: bash scripts/negctl.sh "SHARE_TEST_PORT_BASE=44700 SHARE_TEST_ONLY='^members: edges: a cloud add' bash tests/share.sh" "perl -pi -e 's/op_r_step -le 13/op_r_step -le 12/' bin/handout"
Exit: 0
Output:
  FAIL  add --cloud is refused op_interrupted, names the route step and the rerun, and writes nothing: expected '1 op_interrupted 1 handout --profile ten setup mx.example.test --r2 --bucket mx-bucket 0', got '0 none 0  2'
1/16 FAILED
Verdict: RED, as expected
```

B09: the break puts the old limit back, and the add prints a link with no route.

```
Command: bash scripts/negctl.sh "SHARE_TEST_PORT_BASE=44700 SHARE_TEST_ONLY='^members: edges: member verbs' bash tests/share.sh" "perl -pi -e 's/^mb_pair_guard\(\) \{/mb_pair_guard() { [[ \\\$1 == deploy ]] || return 0;/' bin/handout"
Exit: 0
Output:
  FAIL  member resume an on an older Worker is refused worker_mismatch before any write: expected '1 worker_mismatch 0 [] paused', got '1 worker_mismatch 6 [member-resume.4260.json] resuming'
5/22 FAILED
Verdict: RED, as expected
```

B10: the break leaves only the late test inside the deploy, and `resume` makes 6 writes and strands the record in `resuming`. The Output lines of each block are from its red run; this one is trimmed to one of 5 failures.

| Bug | Section | Break | Red run |
|---|---|---|---|
| B03 | `^members: edges: a cloud member` | `perl -pi -e 's/^      storage=cloud$/      :/' bin/handout` (the cloud default) | 1/21 FAILED |
| B06 | `^members: edges: the marker` | `perl -pi -e 's/\. \+ \{v: 1, host/{v: 1, host/' bin/handout` (the merge) | 3/17 FAILED |
| B07 | `^members: edges: join` | `perl -pi -e 's/port_claimed "\$jport" set/port_claimed "\$jport"/' bin/handout` (the join rule) | 1/18 FAILED |
| B08 | `^members: edges: the rerun` | `perl -pi -e 's/ \$\{member_tenant:\+--tenant "\$member_tenant"\}//' bin/handout` (the flag) | 6/20 FAILED |

The table shows each break as you type it at a prompt.

## External / full-history benchmark

The full shards need git tags, so a tagless clone cannot run them.

```
Command: CHECK_PR_BODY='Closes #105' bash scripts/check.sh --fast --shards
Exit: 1
Output:
  ok    shard chain (port base 46100, 945s)
  ok    shard members-a (port base 46200, 520s)
  ok    shard members-b (port base 46300, 289s)
shards: 945s wall clock, 3 shards, 0 failed
check: 1 failed
Verdict: PASS for the shards
```

The run was on a7aa9e9, the final code. The one failure was PR shape, because this proof file was not committed yet. `swift test` (447 tests) and `mac/compat-check.sh v0.10.0` also passed, on 635ae88.

## Not proven

- No live Cloudflare leg ran. On a Worker of another version, `rm`, `pause`, `invite` and `sync` send a settings `PATCH` this repo has not used before. Its shape (multipart `settings`, `inherit` bindings) follows Cloudflare's published API schema, and the replaced binding list follows how Wrangler 3 used the same call. A local server received the real request as expected. If Cloudflare refuses it, the verb stops at the deploy step, as it did before this change.
- A `serve` started before the upgrade still does not notice a dead Caddy. `state` does, and `handout stop`, then `handout start`, fixes it.
- `state` tests Caddy with a connect to its port, so a Caddy that hangs with its port open still reads as up.
- Two tenants that both invite one Mac on the default port still clash. The admin passes `--port`.

## Rollback

Revert the commit. No stored format changed: an invite made on port 8785 works with an older `handout`.
