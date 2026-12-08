# Proof of done: cf02-macos-ci

Date: 2026-12-08
Branch: `fix/cf02-macos-ci`

Fixes the macOS CI failure in `test-full (macos-latest, chain)` on three `CF-02` assertions under `state groundwork: G4` (`tests/handout.sh:5674`). In macOS system `/bin/bash` 3.2, `${3/.config\/handout/.config\/share}` inside double quotes keeps the backslash in the replacement literal, producing `.config\/share` so `cat "$oc"` read nothing (`$a` empty) for handout-era fixtures (`GU_CONF`, `GP_CONF`) while passing on bash 5 (Ubuntu) and on share-era `GT_CONF`. Dropping the unnecessary backslash in the replacement (`${3/.config\/handout/.config/share}`) works identically on both bash 3.2 and bash 5.

## Green runs

### 1. CF-02 assertions in `state groundwork: G4` under `/bin/bash` 3.2

```
Command: PATH="/bin:/usr/bin:$PATH" HANDOUT_TEST_PORT_BASE=45300 bash tests/ci/run-shard.sh chain
Exit: 0 (on state groundwork: G4; trimmed to G4 section)
Output:
=== state groundwork: G4 ===
  ok    CF-01 setup <host> rerun keeps ttl=, r2_token_cmd=, r2_key_id=, x_future= byte for byte, in place
  ok    negative control NC-G4: a writer that drops unowned keys loses x_future=1
  ok    CF-02 write_config (setup <host> rerun): the config is byte-identical to HEAD's writer
  ok    CF-02 write_config_quick (setup --quick): the config is byte-identical to HEAD's writer
  ok    CF-02 tenant_config (setup --r2): the config is byte-identical to HEAD's writer
  ok    CF-02 tenant_config (--no-r2): the config is byte-identical to HEAD's writer
  ok    CF-02 api-token --cmd: the config is byte-identical to HEAD's writer
  ok    CF-02 write_config_r2 (setup --backend r2): the config is byte-identical to HEAD's writer
  ok    CF-03 a duplicate port=: the first rewritten in place, the second dropped
  ok    CF-04 api-token --cmd keeps members=on
  ok    CF-05 a quick profile turned named drops mode= (any order)
  ok    CF-06 a value holding = and spaces is written verbatim
  ok    CF-07 an unwritable config dir: dies, the config untouched, no tmp left
  ok    CF-08 admin-token --cmd with a newline dies config_value_bad, the config untouched
  ok    CF-08 a value ending in a carriage return dies config_value_bad, the config untouched
Verdict: PASS
```

### 2. Lint, shard checks, secret scan, tenant leak, feature sync, and bash 3.2 parse

```
Command: shellcheck -S warning bin/handout install.sh tests/handout.sh tests/members.sh tests/e2e.sh tests/ci/*.sh demo/render.sh mac/*.sh && bash tests/ci/shard-check.sh && bash tests/ci/shard-check-test.sh && bash scripts/check-no-tenant-leak.sh && bash scripts/check-features-sync.sh && bash scripts/secret-scan.sh && /bin/bash -n bin/handout && /bin/bash -n install.sh && /bin/bash -n tests/handout.sh
Exit: 0
Output:
shard-check: 102 sections, 3 shards, each section in exactly one
  ok    the committed shards cover every section once (exit 0)
  ok    a new section in no shard turns it red (exit 1)
  ok    a section in two shards turns it red (exit 1)
  ok    a shard that names no section turns it red (exit 1)
check-no-tenant-leak: PASS (1074 tracked files, 0 leaks)
features-sync: PASS (37 rows, 36 shipped, 0 package reminder(s))
secret-scan: 1084 tracked files, no secret found
Verdict: PASS
```

### 3. Bash 3.2 and bash 5 parity check on the fixed replacement

```
Command: /bin/bash -c 'x="/a/.config/handout/config"; echo "bash3.2: ${x/.config\/handout/.config/share}"' && /opt/homebrew/bin/bash -c 'x="/a/.config/handout/config"; echo "bash5: ${x/.config\/handout/.config/share}"'
Exit: 0
Output:
bash3.2: /a/.config/share/config
bash5: /a/.config/share/config
Verdict: PASS
```

### 4. PR shape and owners checks

```
Command: bash scripts/pr-shape.sh && bash scripts/check-owners.sh
Exit: 0
Output:
pr-shape: 0 failed
owners: 18 paths, all have a row
Verdict: PASS
```

## Negative control

### 1. Automated negative control via `scripts/negctl.sh`

Reverting `tests/handout.sh` to `origin/main` restores the escaped slash in the replacement and immediately fails under macOS `/bin/bash` 3.2:

```
Command: line=$(grep -F "oc=\"\${3/" tests/handout.sh); /bin/bash -c "f() { $line; echo \"\$oc\"; }; out=\$(f \"\" \"\" \"/tmp/h/.config/handout/config\"); [[ \$out == \"/tmp/h/.config/share/config\" ]] || { echo \"FAIL: bash \$BASH_VERSION expanded oc to \$out\"; exit 1; }; echo \"PASS: bash \$BASH_VERSION expanded oc to \$out\""
Exit: 1
Output:
FAIL: bash 3.2.57(1)-release expanded oc to /tmp/h/.config\/share/config
Verdict: RED, as expected

Broke: git checkout origin/main -- tests/handout.sh (changed: tests/handout.sh). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

### 2. Pre-fix reproduction of `state groundwork: G4` under `/bin/bash` 3.2

Before the fix, running `state groundwork: G4` under `/bin/bash` 3.2 reproduced the exact three CI failures:

```
Command: HANDOUT_TEST_PORT_BASE=45200 HANDOUT_TEST_ONLY='^state groundwork: (G1|G2|G3|G4)$' /bin/bash tests/handout.sh
Exit: 1
Output:
=== state groundwork: G4 ===
  ok    CF-01 setup <host> rerun keeps ttl=, r2_token_cmd=, r2_key_id=, x_future= byte for byte, in place
  ok    negative control NC-G4: a writer that drops unowned keys loses x_future=1
  FAIL  CF-02 write_config (setup <host> rerun): the config is byte-identical to HEAD's writer: expected '1|', got '0|hostname=gu.example.test
  FAIL  CF-02 write_config_quick (setup --quick): the config is byte-identical to HEAD's writer: expected '1|', got '0|mode=quick
  ok    CF-02 tenant_config (setup --r2): the config is byte-identical to HEAD's writer
  ok    CF-02 tenant_config (--no-r2): the config is byte-identical to HEAD's writer
  ok    CF-02 api-token --cmd: the config is byte-identical to HEAD's writer
  FAIL  CF-02 write_config_r2 (setup --backend r2): the config is byte-identical to HEAD's writer: expected '1|', got '0|backend=r2
Verdict: RED, as expected
```

## Not proven

- GitHub Actions `test-full (macos-latest, chain)` only runs on `push` to `main`; PR CI runs `test-macos` (`members-b` shard) and Ubuntu shards.
- Live Cloudflare legs (`tests/e2e*.sh`) were not run; this change only edits the test helper in `tests/handout.sh`.
- Local `chain` run with `PATH="/bin:/usr/bin:$PATH"` had 2 unrelated failures caused by placing `/usr/bin` ahead of Homebrew `jq` (exposing `/usr/bin/security` inside `nosec_path` at `tests/handout.sh:2827`); all 1933 other checks including all 6 `CF-02` checks passed.
