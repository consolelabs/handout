#!/usr/bin/env bash
# check-features-sync.sh: keep docs/FEATURES.md true to the code.
#
#   bash scripts/check-features-sync.sh [repo-root]
#
# Fails (exit 1) when:
#   - the registry table header is missing or a row has the wrong cell count;
#   - a row has an empty Feature or an unknown Status;
#   - a Shipped row cites no code path, or cites a backticked path in
#     "Code entrypoints" or "Tests / Verification proof" that does not exist.
# A token that is not a repo path is skipped: a home path such as ~/share, an
# absolute path, a URL, or a token with a space or a placeholder in it.
# bash 3.2 safe: no mapfile, no associative arrays.
set -euo pipefail

ROOT="${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
cd "${ROOT}"

FILE=docs/FEATURES.md
HEADER='| Feature | Status | Owner | Code entrypoints | Tests / Verification proof | User doc |'

if [ ! -f "${FILE}" ]; then
  echo "features-sync: ${FILE} is missing" >&2
  exit 1
fi

errors=0
err() {
  echo "features-sync: $*" >&2
  errors=$((errors + 1))
}

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "${s}"
}

# path_exists <token>: a file, a directory, or a glob that matches something.
path_exists() {
  local p="${1%/}"
  case "${p}" in
    *'*'* | *'?'*)
      compgen -G "${p}" >/dev/null 2>&1
      ;;
    *)
      [ -e "${p}" ]
      ;;
  esac
}

# check_paths <line> <feature> <column label> <cell> [require-one]
check_paths() {
  local lineno="$1" feature="$2" label="$3" cell="$4" require="${5:-}"
  local rest tok found=0
  rest="${cell}"
  while :; do
    case "${rest}" in
      *'`'*'`'*) ;;
      *) break ;;
    esac
    rest="${rest#*\`}"
    tok="${rest%%\`*}"
    rest="${rest#*\`}"
    case "${tok}" in
      '~'* | /* | *://* | *' '* | *'<'* | *'$'*) continue ;;
    esac
    case "${tok}" in
      */* | *.md | *.sh | *.swift | *.mjs) ;;
      *) continue ;;
    esac
    found=$((found + 1))
    if ! path_exists "${tok}"; then
      err "line ${lineno}: Shipped row '${feature}' cites missing ${label} path: ${tok}"
    fi
  done
  if [ -n "${require}" ] && [ "${found}" -eq 0 ]; then
    err "line ${lineno}: Shipped row '${feature}' cites no backticked ${label} path"
  fi
}

header_line=$(grep -nF -- "${HEADER}" "${FILE}" | head -n 1 | cut -d: -f1 || true)
if [ -z "${header_line}" ]; then
  err "table header not found; expected: ${HEADER}"
  exit 1
fi

sep_line=$((header_line + 1))
sep=$(sed -n "${sep_line}p" "${FILE}")
case "${sep}" in
  '|---|---|---|---|---|---|' | '| --- | --- | --- | --- | --- | --- |') ;;
  *) err "line ${sep_line}: expected the table separator row after the header" ;;
esac

rows=0
shipped=0
lineno=${sep_line}
while IFS= read -r line; do
  lineno=$((lineno + 1))
  case "${line}" in
    '|'*) ;;
    *) break ;;
  esac
  rows=$((rows + 1))
  body="${line#|}"
  body="${body%|}"
  pipes="${body//[^|]/}"
  if [ "${#pipes}" -ne 5 ]; then
    err "line ${lineno}: expected 6 cells, found $((${#pipes} + 1))"
    continue
  fi
  IFS='|' read -r c_feature c_status c_owner c_code c_tests c_doc <<EOF
${body}
EOF
  feature=$(trim "${c_feature}")
  status=$(trim "${c_status}")
  owner=$(trim "${c_owner}")
  [ -n "${feature}" ] || err "line ${lineno}: empty Feature cell"
  [ -n "${owner}" ] || err "line ${lineno}: '${feature}' has an empty Owner cell"
  [ -n "$(trim "${c_doc}")" ] || err "line ${lineno}: '${feature}' has an empty User doc cell"
  case "${status}" in
    Planned | 'In Progress' | Deprecated) ;;
    Shipped)
      shipped=$((shipped + 1))
      check_paths "${lineno}" "${feature}" "Code entrypoints" "${c_code}" require
      check_paths "${lineno}" "${feature}" "Tests / Verification proof" "${c_tests}"
      ;;
    *) err "line ${lineno}: '${feature}' has unknown Status '${status}' (want Planned, In Progress, Shipped or Deprecated)" ;;
  esac
done < <(tail -n +$((sep_line + 1)) "${FILE}")

if [ "${rows}" -eq 0 ]; then
  err "the registry table has no rows"
fi

if [ "${errors}" -ne 0 ]; then
  echo "features-sync: FAILED (${errors} problem(s) in ${FILE})" >&2
  exit 1
fi

echo "features-sync: PASS (${rows} rows, ${shipped} shipped)"
