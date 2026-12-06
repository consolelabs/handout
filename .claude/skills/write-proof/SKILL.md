---
name: write-proof
description: Write the proof file a behavior change owes. Use when a PR changes a file that is not documentation, when pr-shape fails with a proof or negative control message, or when asked to prove, verify or show that a change works. Covers the Command, Exit, Output, Verdict blocks and the negative control.
---

# Write a proof

Rules VER-02 and VER-03. The full guide is `docs/verification/README.md`; this file is the step list. Run every command from the repo root.

## 1. Decide whether you owe one

A change to any file that is not documentation (not `.md`, `.txt`, and not an image or CSV under `docs/`) owes a proof. A change with no behavior effect (a comment, a rename, formatting) puts one line in the PR body instead: `no-proof: <reason, 10+ characters>`. Stop here if that is your case.

## 2. Commit the work first

The negative control restores files with git, so uncommitted edits would be lost.

```sh
git add <paths>
git commit -m "<type>(<scope>): <subject>"
```

## 3. Create the file

`docs/verification/<slug>.md`, where the slug is the branch name without the type. One file per PR. Start with `# Verification: <what changed>` and one paragraph on what the PR does.

## 4. Add a green run

Run each test, build or check that covers the change, including `bash scripts/check.sh`. Paste what it printed, in this shape:

```
Command: <the exact command, from the repo root>
Exit: <the real exit code>
Output:
<the real output, trimmed to the lines that matter; say how many lines you cut>
Verdict: PASS
```

Never write "should work" and never invent an output line.

## 5. Add the negative control

A test that cannot fail proves nothing. Let the script do it:

```sh
bash scripts/negctl.sh "<test command>" "<command that breaks one thing the change adds>"
```

It checks the test is green, applies the break, checks the test goes red, restores the files with git, and checks the test is green again. It prints a block that ends `Verdict: RED, as expected`. Paste that block under a heading that says "negative control". If it reports that the test stayed green, the test is too weak: fix the test, then run it again.

By hand, without the script: break one thing, run the test, paste the red output, restore with `git checkout -- <file>`, run the test again and paste the green output.

## 6. Finish the file

- "Not proven": a short list of what you did not run or could not run.
- "Rollback": only for a stateful change (a deploy, data, a migration, a secret).

## 7. Check it

```sh
bash scripts/check.sh
```

The proof check needs, in one proof file: an `Exit:` line, an `Output:` line with a non-empty line right after it, a line that starts `Verdict: RED`, and the words "negative control". A missing part is named in the failure message.
