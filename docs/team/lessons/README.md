# Lessons

What past work in this repo already paid for, one line each. Read the note before you do the work it covers.

Add a lesson when your PR paid for one: a file `docs/team/lessons/<slug>.md` with `name` and `description` in the frontmatter, then the fact, the why and how to apply it, under 1,200 characters, with no personal names and no dates. Then add one line below, in the form `- [Title](slug.md): one sentence`.

Keep this index under 10,000 characters: Claude Code shows only a 2,000 character preview of longer hook output.

- [bash 3.2 floor](bash-32-floor.md): bin/handout runs under macOS /bin/bash 3.2; no empty arrays under set -u, no heredoc inside $( ).
- [EXIT trap reads globals](exit-trap-reads-globals.md): pids an EXIT trap reaps must be globals, since locals are gone after the function returns.
- [Redirect background loops](redirect-background-loops.md): a background loop with no redirect lets an orphaned grandchild pin a caller's $( ) pipe; send it to a log.
- [Reap subshell children](reap-subshell-children.md): pkill -P a subshell before kill; run a deeper ( ) as a job and reap it under a TERM trap, set +u first.
