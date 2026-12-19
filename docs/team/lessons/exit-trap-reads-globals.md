---
name: exit-trap-reads-globals
description: An EXIT trap cannot read a function's local vars once the function returned, so pids the trap reaps must be globals.
---

An EXIT trap runs when the shell exits, long after the function that set it may have returned. By then that function's `local` variables are gone.

Why: a trap that reaped child pids held in `local` variables found them empty after a normal return, and left the children running.

How to apply: any pid or path an EXIT (or TERM) trap must clean up lives in a global variable, set where the child starts. Keep `local` for values only the function itself reads.
