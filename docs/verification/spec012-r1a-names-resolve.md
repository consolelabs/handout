# Proof of done: SPEC-012 Wave R1a, name resolution and fallback

Date: 2026-12-07
Branch: feat/spec012-r1a-names-resolve
Spec: docs/specs/SPEC-012-handout-state-rename.md, Wave R1a (Section 5)
Issue: consolelabs/handout#72 (Refs, stays open until the live cutover)
Notes: docs/implementation-notes/spec012-r1a-names-resolve.md

Every check below ran on this machine in the branch worktree, every `HOME` a throwaway `mktemp -d` dir: nothing touched a real `~/share`, `~/.config/share`, LaunchAgent, or Keychain item. The new suite sections are `=== names: SPEC-012 R1a ... ===` in `tests/share.sh` (93 checks across TS, EN, FR, LG, MX, KC, HR-02).

## Recorded run

```
Command: /bin/bash -n bin/handout && shellcheck bin/handout tests/share.sh
Exit:    0
Verdict: PASS (bash 3.2 parse, no shellcheck finding on either file)
```

```
Command: SHARE_TEST_ONLY='names:' bash tests/share.sh
Exit:    0
Excerpt: 93 checks, PASS (filtered by SHARE_TEST_ONLY: 4 sections ran, the rest skipped)
Verdict: PASS (all SPEC-012 R1a checks under brew bash)
```

```
Command: SHARE_TEST_ONLY='names:' /bin/bash tests/share.sh
Exit:    0
Excerpt: 93 checks, PASS (filtered by SHARE_TEST_ONLY: 4 sections ran, the rest skipped)
Verdict: PASS (all SPEC-012 R1a checks under macOS bash 3.2)
```

```
Command: bash tests/share.sh
Exit:    0
Excerpt: 2144 checks, PASS
Verdict: PASS (the whole suite at the final commit; SHARE_* callers keep working untouched, EN-02)
```

```
Command: bash tests/ci/shard-check.sh
Exit:    0
Excerpt: shard-check: 100 sections, 3 shards, each section in exactly one
Verdict: PASS (the three new `names:` sections joined the chain shard)
```

```
Command: bash mac/compat-check.sh v0.10.0
Exit:    0
Excerpt: decode 10 fixtures with the v0.10.0 decoder, 10 ok (profiles.json, profiles-tenant.json, state.json, state-full.json, the four scenario profiles.json, live profiles.json, live state.json)
Verdict: PASS (the last release's app decoder reads this CLI's profiles --json and state, .paths included)
```

```
Command: env -u XDG_CONFIG_HOME -u SHARE_CONFIG_DIR -u HANDOUT_CONFIG_DIR -u SHARE_ROOT -u HANDOUT_ROOT HOME="$(mktemp -d)" bash bin/handout state | jq -c .paths
Exit:    0
Output:  {"names":"handout","root":"~/handout","config_dir":"~/.config/handout"}
Verdict: PASS (a fresh install resolves the handout era, FR-01)
```

```
Command: diff -q <(sed -n "/<<'SHARE_WORKER_JS'/,/^SHARE_WORKER_JS/p" bin/handout) <(git show origin/main:bin/handout | sed -n "/<<'SHARE_WORKER_JS'/,/^SHARE_WORKER_JS/p")
Exit:    0
Output:  (no output; the heredoc blocks are byte-identical)
Verdict: PASS (HR-02: the embedded Worker source is unchanged; the SHARE_WORKER_JS tag is internal plumbing and stays)
```

```
Command: bash scripts/check.sh
Exit:    0
Excerpt: owners, secret-scan, pr-shape, check-no-tenant-leak, features-sync, bash -n, shellcheck, shard-check, swift test: all clear
Verdict: PASS
```

## Negative controls

Each ran through `bash scripts/negctl.sh "<test>" "<break>"`: green, break one thing, red, restore, green again.

```
Command: W=$(mktemp -d) && env -u XDG_CONFIG_HOME HOME="$W" SHARE_CONFIG_DIR="$W/legacy" bash bin/handout state | jq -re ".paths.config_dir == \"~/legacy\""
Exit: 1
Output:
false
Verdict: RED, as expected

Broke: sed -i "" "/^for v in \${!SHARE_@}; do$/,/^unset n v$/d" bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

```
Command: W=$(mktemp -d) && env -u XDG_CONFIG_HOME -u SHARE_CONFIG_DIR -u HANDOUT_CONFIG_DIR -u SHARE_ROOT -u HANDOUT_ROOT HOME="$W" bash bin/handout state | jq -re ".paths.names == \"handout\" and .paths.root == \"~/handout\""
Exit: 1
Output:
false
Verdict: RED, as expected

Broke: sed -i "" "s/^  names=handout   # the folder table/  names=share   # the folder table/" bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

```
Command: W=$(mktemp -d) && mkdir -p "$W/.config/share" "$W/.config/handout" && echo x >"$W/.config/share/config" && echo y >"$W/.config/handout/config" && { env -u XDG_CONFIG_HOME HOME="$W" HANDOUT_ERROR_JSON=1 bash bin/handout ls 2>&1 || :; } | tail -1 | jq -re ".error.code == \"names_mixed\""
Exit: 4
Output:
Verdict: RED, as expected

Broke: sed -i "" "s/\*) die_code names_mixed \"\$names_mixed_msg\" \"\$names_mixed_next\" ;;/*) exit 0 ;;/" bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

```
Command: W=$(mktemp -d) && mkdir -p "$W/bin" && printf "#!/bin/bash\nif [ \"\$5\" = \"share-tunnel:h.test\" ]; then echo oldtok; exit 0; fi; exit 44\n" >"$W/bin/security" && chmod +x "$W/bin/security" && sed -n "/^kc_get() {/,/^}/p" bin/handout >"$W/kc.sh" && PATH="$W/bin:$PATH" bash -c ". \$1; profile= host_name=h.test kc_get tunnel" _ "$W/kc.sh" | grep -qx oldtok
Exit: 1
Output:
Verdict: RED, as expected

Broke: sed -i "" "s/-s \"share-/-s \"sharex-/g" bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

```
Command: diff -q <(sed -n "/<<.SHARE_WORKER_JS./,/^SHARE_WORKER_JS/p" bin/handout) <(git show origin/main:bin/handout | sed -n "/<<.SHARE_WORKER_JS./,/^SHARE_WORKER_JS/p") >/dev/null
Exit: 1
Output:
Verdict: RED, as expected

Broke: sed -i "" "s/SHARE_PATH_UNKNOWN/SHARE_PATH_UNKN0WN/" bin/handout (changed: bin/handout). Restored with git checkout; the tree is clean and the test is green again (exit 0).
```

The five controls cover the five invariants the wave lives on: the SHARE_ to HANDOUT_ env mapping, the fresh-install era default, the names_mixed refusal, the share-era Keychain fallback read, and the byte-identical embedded Worker. A sixth red/green pair is inside the suite itself: MX-12's "the hourly prune still ran under names_mixed and removed the expired link" went RED against the pre-fix binary (the expired row and its pub dir survived, `1 1`) and GREEN once cmd_serve exported the resolved config_dir/root to its children. A seventh is the CI process-leaks run itself: LG-02's `setup --quick --no-service` auto-starts a serve for the team profile that nothing stopped, which leaked serve, its prune loop and its Caddy into `=== process leaks ===` on the Linux shard (RED: `no suite serve still running` got 2, `no stray suite processes` got 1); the section now runs `stop` on the team profile and each names: serve check asserts the pidfile is gone (GREEN locally and in CI).

## Not attempted

- `migrate --names` (Wave R1b), the `tests/share.sh` rename (R1c), the `mac/Sources/ShareBar*` rename (R2): all out of scope here and untested here.
- Live Cloudflare legs (`tests/e2e*.sh`): the wave changes no wire name; their path assertions were updated for the era flip but they run by hand before a release.

## Rollback

All changes are in `bin/handout`, `bin/release`, `install.sh`, `mac/Sources/ShareBarCore/CLI.swift`, the suite, and docs. Nothing writes to a share-era or handout-era install that an older CLI does not already read: fresh installs land on new paths, existing installs keep their old ones, and `names_mixed` refuses rather than moves. To revert, revert the PR.
