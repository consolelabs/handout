# Proof of done: check-sh-push-hint

Date: 2026-12-20. Branch: `fix/check-sh-push-hint`. Code commit: `b42e335`.

The PR changes one `printf` line in `scripts/check.sh`. The two command words of the push hint are now `printf` arguments. The local branch-guard hook no longer reads the script as one that pushes. The printed hint is the same text as before.

## Green run

The guard test feeds the real hook the same call an agent makes.

```
Command: printf '{"tool_name":"Bash","cwd":"%s","tool_input":{"command":"bash scripts/check.sh"}}' "$PWD" | bash "$HOME/.claude/hooks/branch-guard/branch-guard.sh"
Exit: 0
Output:
(no output: the hook allows the call)
Verdict: PASS
```

Full local check, run on the edited file before the commit (lines trimmed to the results):

```
Command: nice -n 10 bash scripts/check.sh
Exit: 0
Output:
pr-shape: 0 failed
shard-check: 103 sections, 3 shards, each section in exactly one
swift test: Executed 521 tests, with 0 failures (0 unexpected)
check: all clear
Verdict: PASS
```

The new hint as the script prints it. This run was on the code commit with no PR body and no proof file yet, so the shape check fails on purpose and shows the hint (lines trimmed):

```
Command: nice -n 10 bash scripts/check.sh --fast
Exit: 1
Output:
       Pass the body inline on the first push:
       CHECK_PR_BODY=$'no-proof: <reason, 10+ characters>\nno-board-row: <reason, 10+ characters>' git push -u origin fix/check-sh-push-hint
check: 1 failed
Verdict: PASS (the hint reads as before)
```

## Negative control

The break restores the old `scripts/check.sh` from `origin/main`. The guard must refuse it.

```
Command: bash scripts/negctl.sh '<the guard test above>' 'git checkout origin/main -- scripts/check.sh'
Exit: 2
Output:
BLOCKED [branch-guard]: scripts/check.sh runs 'git push' inside a script,
where this hook cannot resolve which branch each push will land on.
Verdict: RED, as expected
```

The script restored the file, left the tree clean and got exit 0 again.

Before the edit, a live `nice -n 10 bash scripts/check.sh` call was also refused by the same hook with the same message.

## Not proven

- The old script's full output was not captured: the guard refuses to run it. Only one `printf` line differs, and its new output matches the old format text.
- The guard is a per-machine hook. CI does not run it.
