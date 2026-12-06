#!/usr/bin/env bash
# check-no-tenant-leak.sh: fail closed if private tenant data, personal paths,
# host IPs, personal emails or Apple Team IDs appear in tracked files.
# A 1Password reference (op://<vault>/<item>/<field>) is allowed: it names
# where a secret lives, never the secret, and the docs and the live legs use
# them. Raw credentials are scripts/secret-scan.sh's job (BLD-06).
#
# This public script contains ONLY generic structural rules (zero plain-text
# private orgs, hostnames, usernames, domains, or Apple Team IDs).
#
# Optional operator hooks for private denylists (never committed to this repo):
#   HANDOUT_LEAK_DENYLIST_FILE=/path/to/patterns.txt
#     Newline-separated extended regex patterns (blank lines and # comments ignored).
#   HANDOUT_LEAK_HASH_FILE=/path/to/sha256-tokens.txt
#   HANDOUT_LEAK_HASH_SALT=<salt>
#     Matches lowercase word tokens whose sha256("<salt>:<token>") appears in HASH_FILE.
#
# Usage:
#   ./scripts/check-no-tenant-leak.sh [repo-root]
#
# Exit 0 when clean; exit 1 with offending file:line matches on any leak.
set -euo pipefail

ROOT="${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
cd "${ROOT}"

FILES=()
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  while IFS= read -r f; do
    [ -n "${f}" ] || continue
    [ -f "${f}" ] || continue
    FILES+=("${f}")
  done < <(git ls-files)
else
  while IFS= read -r f; do
    f="${f#./}"
    [ -n "${f}" ] || continue
    FILES+=("${f}")
  done < <(find . -path './.git' -prune -o -type f -print)
fi

if [ "${#FILES[@]}" -eq 0 ]; then
  echo "check-no-tenant-leak: no files to scan under ${ROOT}" >&2
  exit 1
fi

FOUND=0

# scan_regex <label> <line-pattern> [token-extract-pattern] [exact-allow-pattern]
# When exact-allow-pattern is set, every token matched by token-extract-pattern
# on a matching line is tested against ^(exact-allow-pattern)$, preventing
# prefix-match bypasses and mixed valid+leaked tokens on the same line.
scan_regex() {
  local label="$1" pattern="$2" token_re="${3:-}" allow_exact="${4:-}"
  local f matches line lineno body bad_toks
  for f in "${FILES[@]}"; do
    [ "${f}" = "scripts/check-no-tenant-leak.sh" ] && continue
    matches=$(grep -InE "${pattern}" "${f}" 2>/dev/null || true)
    [ -n "${matches}" ] || continue
    if [ -z "${allow_exact}" ]; then
      printf '%s\n' "${matches}" | sed "s|^|LEAK[${label}] ${f}:|" >&2
      FOUND=1
      continue
    fi
    while IFS= read -r line; do
      [ -n "${line}" ] || continue
      lineno="${line%%:*}"
      body="${line#*:}"
      bad_toks=$(printf '%s\n' "${body}" | grep -oE "${token_re}" | grep -Ev "^(${allow_exact})$" || true)
      if [ -n "${bad_toks}" ]; then
        printf 'LEAK[%s] %s:%s:%s\n' "${label}" "${f}" "${lineno}" "${body}" >&2
        FOUND=1
      fi
    done <<< "${matches}"
  done
}

# 1. Tailscale CGNAT IPs across all of 100.64.0.0/10 (64-127).
# Only RFC 6598 CIDR 100.64.0.0/10 and 100.64.0.x example/test placeholders are allowed.
scan_regex "tailnet-ip" \
  '\b100\.(6[4-9]|[7-9][0-9]|1[0-1][0-9]|12[0-7])\.[0-9]{1,3}\.[0-9]{1,3}\b' \
  '100\.(6[4-9]|[7-9][0-9]|1[0-1][0-9]|12[0-7])\.[0-9]{1,3}\.[0-9]{1,3}' \
  '100\.64\.0\.[0-9]{1,3}'

# 2. Personal / non-noreply email addresses (allow GitHub noreply, RFC 2606
# example domains, the .test TLD, the x.io and y.io fixtures the suite and the
# specs use, and retina asset filenames like icon@2x.png, whose "domain" is a
# scale factor, never a host)
scan_regex "email" \
  '\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b' \
  '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' \
  '[A-Za-z0-9._%+-]+@(users\.noreply\.github\.com|([A-Za-z0-9-]+\.)*example\.(com|org|net|invalid|test)|[A-Za-z0-9.-]+\.test|[xXyY]\.(io|IO)|localhost\.localdomain|[0-9]+x\.(png|jpg|jpeg|webp|icns))'

# 3. Apple Team ID shapes (TeamIdentifier, --team-id, DEVELOPMENT_TEAM, signing
# cert CN, and "team `ID`" in prose). A TEAM_ID= default is not matched:
# bin/release and mac/build.sh ship the maintainer's signing default, and
# changing it is a one-way door (AGENTS.md, Secrets and access).
scan_regex "apple-team-id" \
  '(TeamIdentifier[[:space:]]*[:=]|--team-id([[:space:]]+|=)|DEVELOPMENT_TEAM[[:space:]]*[:=]|(Apple Development|Developer ID [A-Za-z]+):[^)]*\(|[Tt]eam `)[[:space:]]*["'\'']?[A-Z0-9]{10}\b'

# 5. Hardcoded macOS external volumes outside anchored generic placeholders
scan_regex "macos-volume" \
  '/Volumes/(My Shared Files|[A-Za-z0-9._-]+)' \
  '/Volumes/(My Shared Files|[A-Za-z0-9._-]+)' \
  '/Volumes/(fast-nvme|ci-data|My Shared Files)'

# 6. Hardcoded /Users/<name> home paths outside anchored generic placeholder users
# (demo, tester, an, h and x are the fixture users of the suite and Handout Bar)
scan_regex "user-home" \
  '/Users/[A-Za-z0-9._-]+' \
  '/Users/[A-Za-z0-9._-]+' \
  '/Users/(example|example-user|ciuser|runner|lume|alice|bob|demo|tester|an|h|x)'

# 7. Private Tailscale MagicDNS hostnames
scan_regex "ts-net" '\.ts\.net\b'

# 8. Optional untracked local denylist regex file (supplied by operator or CI secret)
if [ -n "${HANDOUT_LEAK_DENYLIST_FILE:-}" ] && [ -r "${HANDOUT_LEAK_DENYLIST_FILE}" ]; then
  EXTRA_PATTERNS=()
  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(printf '%s' "${line}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    [ -n "${line}" ] && EXTRA_PATTERNS+=("${line}")
  done < "${HANDOUT_LEAK_DENYLIST_FILE}"
  if [ "${#EXTRA_PATTERNS[@]}" -gt 0 ]; then
    EXTRA_COMBINED=$(IFS='|'; printf '%s' "${EXTRA_PATTERNS[*]}")
    scan_regex "denylist" "${EXTRA_COMBINED}"
  fi
fi

# 9. Optional salted SHA-256 token matcher (zero plain-text words in git)
if [ -n "${HANDOUT_LEAK_HASH_FILE:-}" ] && [ -r "${HANDOUT_LEAK_HASH_FILE}" ] && [ -n "${HANDOUT_LEAK_HASH_SALT:-}" ]; then
  if command -v python3 >/dev/null 2>&1; then
    if ! python3 - "${HANDOUT_LEAK_HASH_FILE}" "${HANDOUT_LEAK_HASH_SALT}" "${FILES[@]}" <<'PY'
import hashlib, re, sys
hash_file, salt, files = sys.argv[1], sys.argv[2], sys.argv[3:]
hashes = set()
with open(hash_file, "r", encoding="utf-8") as fh:
    for ln in fh:
        h = ln.split("#", 1)[0].strip().lower()
        if len(h) == 64:
            hashes.add(h)
if not hashes:
    sys.exit(0)
tok_re = re.compile(r"[A-Za-z0-9_.-]{3,}")
found = 0
for f in files:
    try:
        text = open(f, "r", encoding="utf-8", errors="ignore").read()
    except OSError:
        continue
    for lineno, line in enumerate(text.splitlines(), 1):
        for tok in tok_re.findall(line):
            digest = hashlib.sha256(f"{salt}:{tok.lower()}".encode("utf-8")).hexdigest()
            if digest in hashes:
                sys.stderr.write(f"LEAK[sha256] {f}:{lineno}: matched hashed token\n")
                found = 1
sys.exit(found)
PY
    then
      FOUND=1
    fi
  fi
fi

if [ "${FOUND}" -ne 0 ]; then
  echo "check-no-tenant-leak: FAILED (private tenant references detected)" >&2
  exit 1
fi

echo "check-no-tenant-leak: PASS (${#FILES[@]} files scanned, 0 leaks)"
