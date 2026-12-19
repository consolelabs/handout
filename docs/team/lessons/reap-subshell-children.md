---
name: reap-subshell-children
description: kill on a subshell orphans its foreground child; pkill -P the subshell first, and run a deeper ( ) as a job reaped under a TERM trap.
---

`kill` on a subshell pid ends the subshell but leaves the command it was running in the foreground alive, now orphaned.

Why: a stop path killed the subshell and the child it was waiting on kept running. One level further down, a `( )` started inside that child was out of reach of `pkill -P <subshell>` too.

How to apply: `pkill -P <subshell pid>` before you kill the subshell. For a `( )` one level further down, start it as a job (`( ... ) & pid=$!`), then `wait "$pid"` under a TERM trap that kills and reaps that job. Run `set +u` before the trap reads `$!`: bash 3.2 errors on an unset `$!` under `set -u`.
