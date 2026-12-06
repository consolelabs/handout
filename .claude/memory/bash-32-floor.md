---
name: bash-32-floor
description: bin/handout runs under the macOS system bash 3.2; empty arrays under set -u and a heredoc inside $( ) both broke it once.
---

`bin/handout` must parse and run under macOS `/bin/bash` (3.2) as well as brew bash. The suite restricts `PATH` so it hits the system bash, and CI parses it with `/bin/bash -n` on macOS.

Why: two constructs that work in bash 4 and 5 broke the CLI under 3.2. Expanding an empty array under `set -u` errors as an unbound variable. A heredoc inside a command substitution `$( )` fails to parse.

How to apply: guard an array that can be empty before you expand it (`${arr[@]+"${arr[@]}"}` or a length check), or avoid the array. Never put a heredoc inside `$( )`: write the heredoc to stdout from a function, or to a file, and read that back. After each edit run `/bin/bash -n bin/handout && /bin/bash -n install.sh`.
