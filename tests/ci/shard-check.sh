#!/usr/bin/env bash
# Every section of the suite runs in exactly one CI shard. Exit 0 when true, 1 with the offenders listed, 2 on a bad shard file.
# SHARD_CHECK_ROOT overrides the repo root (the negative-control test points it at a copy).
set -u
root="${SHARD_CHECK_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
shards="$root/tests/ci/shards.txt"
files=("$root/tests/handout.sh" "$root/tests/members.sh")

# Section names that need a shard: every `section "<name>"`; `section_always` runs in every shard.
names=()
while IFS= read -r n; do names+=("$n"); done < <(grep -hE '^(if )?section "' "${files[@]}" | sed -E 's/^(if )?section "(.*)"(; then)?$/\2/')
[[ ${#names[@]} -gt 0 ]] || { echo "shard-check: no sections found in $root/tests" >&2; exit 2; }

gname=(); gre=(); gpull=()
while IFS= read -r line; do
  n="${line#\# group }"; n="${n%% = *}"
  gname+=("$n"); gre+=("${line#* = }"); gpull+=("")
done < <(grep -E '^# group [a-z0-9-]+ = ' "$root/tests/handout.sh")
while IFS= read -r line; do
  n="${line#\# pull }"; n="${n%% -> *}"
  for i in "${!gname[@]}"; do [[ ${gname[i]} == "$n" ]] && gpull[i]="${line#* -> }"; done
done < <(grep -E '^# pull [a-z0-9-]+ -> ' "$root/tests/handout.sh")

bad=0; sname=(); sre=()
while IFS=$'\t' read -r n re; do
  [[ -z $n || $n == \#* ]] && continue
  [[ -n $re ]] || { echo "shard-check: shard $n has no regex" >&2; exit 2; }
  [[ x =~ $re ]]; [[ $? == 2 ]] && { echo "shard-check: shard $n has an invalid regex: $re" >&2; exit 2; }
  sname+=("$n"); sre+=("$re")
done <"$shards"
[[ ${#sname[@]} -gt 0 ]] || { echo "shard-check: no shards in $shards" >&2; exit 2; }

# effective[k] = newline-joined regexes that shard k runs: its own plus every group it names or is pulled into
declare -a eff
for k in "${!sname[@]}"; do
  on=(); for i in "${!gname[@]}"; do on[i]=0; done
  for i in "${!gname[@]}"; do
    for n in "${names[@]}"; do
      [[ $n =~ ${gre[i]} && $n =~ ${sre[k]} ]] && { on[i]=1; break; }
    done
  done
  changed=1
  while [[ $changed == 1 ]]; do
    changed=0
    for i in "${!gname[@]}"; do
      [[ ${on[i]} == 1 && -n ${gpull[i]} ]] || continue
      for t in ${gpull[i]}; do
        for j in "${!gname[@]}"; do [[ ${gname[j]} == "$t" && ${on[j]} == 0 ]] && { on[j]=1; changed=1; }; done
      done
    done
  done
  e="${sre[k]}"; for i in "${!gname[@]}"; do [[ ${on[i]} == 1 ]] && e="$e"$'\n'"${gre[i]}"; done
  eff[k]="$e"
done

for n in "${names[@]}"; do
  hit=()
  for k in "${!sname[@]}"; do
    while IFS= read -r re; do
      [[ -n $re && $n =~ $re ]] && { hit+=("${sname[k]}"); break; }
    done <<<"${eff[k]}"
  done
  if [[ ${#hit[@]} == 0 ]]; then echo "shard-check: no shard runs section: $n"; bad=1
  elif [[ ${#hit[@]} -gt 1 ]]; then echo "shard-check: ${#hit[@]} shards run section: $n (${hit[*]})"; bad=1; fi
done
for k in "${!sname[@]}"; do
  any=0; for n in "${names[@]}"; do [[ $n =~ ${sre[k]} ]] && { any=1; break; }; done
  [[ $any == 1 ]] || { echo "shard-check: shard ${sname[k]} names no section"; bad=1; }
done

# The CI matrix must run every shard of the file: a shard that no job names would leave its sections out without a word.
want="${sname[*]}"; jobs=0
while IFS= read -r line; do
  jobs=$((jobs + 1)); got="${line#*[}"; got="${got%%]*}"; got="${got//,/}"
  [[ $got == "$want" ]] || { echo "shard-check: ci.yml runs the shards: $got; shards.txt has: $want"; bad=1; }
done < <(grep -E '^ +shard: \[' "$root/.github/workflows/ci.yml")
[[ $jobs == 2 ]] || { echo "shard-check: $jobs shard lists in ci.yml, want 2 (test and test-full)"; bad=1; }

# macOS on main runs the shards in pairs: each shard in one pair. The pair that may be left out is the one test-macos runs.
yml="$root/.github/workflows/ci.yml"
pairs="$(sed -nE 's/^ +pair: \[(.*)\]$/\1/p' "$yml")"
for n in "${sname[@]}"; do
  c="$(tr -d , <<<"$pairs" | tr ' ' '\n' | grep -cxF -- "$n")"
  [[ $c == 1 ]] || { echo "shard-check: the macOS pairs run shard $n $c times, want 1"; bad=1; }
done
for n in $(tr ',' ' ' <<<"$pairs"); do
  [[ " ${sname[*]} " == *" $n "* ]] || { echo "shard-check: a macOS pair names no shard: $n"; bad=1; }
done
left="$(sed -nE 's/^ +exclude: .*"pair":"([^"]*)".*/\1/p' "$yml")"
ran="$(sed -nE 's/^ +run: bash tests\/ci\/run-shards.sh ([a-z][a-z -]*)$/\1/p' "$yml")"
[[ -n $left && $left == "$ran" && ", $pairs," == *", $left,"* ]] ||
  { echo "shard-check: main may leave out the pair '$left', but test-macos runs '$ran'"; bad=1; }

# Setup may repeat in more than one shard, a check may not: shared-setup.sh holds no check and no section, and each need_* function
# has a line "# shared setup <name>: ..." that says what it builds and which section owns it.
setup="$root/tests/ci/shared-setup.sh"; repeat=()
while IFS= read -r line; do echo "shard-check: shared-setup.sh holds a check or a section, line $line"; bad=1; done \
  < <(grep -nE '^[^#]*(^|[;&|{(]|[[:space:]])(check|section|section_always) ' "$setup")
while IFS= read -r n; do
  repeat+=("$n")
  grep -qE "^# shared setup $n: " "$setup" || { echo "shard-check: shared setup without a name line: $n"; bad=1; }
done < <(sed -nE 's/^(need_[a-z_]+)\(\).*/\1/p' "$setup")
[[ $bad == 0 ]] && echo "shard-check: setup that repeats on purpose: ${repeat[*]}"
[[ $bad == 0 ]] && echo "shard-check: ${#names[@]} sections, ${#sname[@]} shards, each section in exactly one"
exit "$bad"
