---
name: redirect-background-loops
description: A background daemon loop with no redirect inherits serve's stdout, and an orphaned grandchild then pins a caller's $( ) pipe open.
---

A loop started in the background with `&` inherits the stdout of the process that started it. If that stdout is the pipe of a caller's command substitution `$( )`, the caller waits until every holder of the pipe closes it.

Why: `serve` started a daemon loop with no redirect. An orphaned grandchild of that loop kept the pipe open, so a caller's `$(handout ...)` hung long after the command it ran had finished.

How to apply: redirect every background loop away from the caller's stdout and stderr, to a log file (`loop >>"$log" 2>&1 &`). A test that captures a command with `$( )` and hangs points here first.
