# Verification: how to write a proof

A proof is a file that shows a change works. Anyone can read it, run its commands and get the same result. This page has everything you need to write one. The rules it serves are in `AGENTS.md`, section Proof (VER-02 to VER-05).

This file is also the marker that opts the repo into the proof gates: Repokit's `pr-shape` check and the dwarves-kit proof-of-done ship-gate. It is never a proof, and editing it does not count as one.

## One file per PR

- Write `docs/verification/<slug>.md`. The slug is the branch name without the type, for example `add-missing-path`.
- One file per PR, so two PRs never conflict on a proof. Do not edit another PR's file: proofs are dated evidence.
- A change to any file that is not documentation needs one (VER-02). The `pr-shape` job fails the PR without it.
- A change with no behavior effect (a comment, a rename, docs) puts one line in the PR body instead: `no-proof: <reason, 10+ characters>` (VER-05).

## The block shape

Every claim is one block. Run the command yourself and paste what it printed. This one is from `add-missing-path.md`:

```
Command: SHARE_TEST_PORT_BASE=43100 SHARE_TEST_ONLY='^add: a missing path' bash tests/share.sh
Exit: 0
Output:
18 checks, PASS (filtered by SHARE_TEST_ONLY: 1 sections ran, the rest skipped)
Verdict: PASS
```

- Command: the exact command, from the repo root.
- Exit: the real exit code.
- Output: real output. Trim to the lines that matter and say how many you cut. Never write "should work" or invent a line.
- Verdict: PASS, or `RED, as expected` for a negative control.

CI reads the file, not only its name. At least one proof file in the PR must hold:

1. an `Exit:` line;
2. an `Output:` line with a non-empty line right after it;
3. a line that starts `Verdict: RED`;
4. the words "negative control" (any case).

A missing part fails `pr-shape`, and the message names it.

## What goes in the file

1. A title, `# Proof of done: <slug>`, the date and the branch, and one paragraph on what the PR does.
2. A green run: one block for each test, build or check that covers the change. Include `bash scripts/check.sh` run on the branch, and the suite section (`SHARE_TEST_ONLY`) or the `swift test` run the change owes.
3. A `## Negative control` section (next section).
4. "Not proven": what you did not run or could not run, for example a live leg that needs a Cloudflare zone.
5. "Rollback", only for a stateful change.

## The negative control

A green run alone proves little: a test that cannot fail proves nothing. Show that the test goes red when the change is broken (VER-03).

1. Commit the work first. The restore step below only brings back committed text.
2. Break one thing the change adds: remove a check, flip a condition, drop a line.
3. Run the test that should catch it. Paste the block with the failure lines and `Verdict: RED, as expected`, plus one line on why that proves the check.
4. Restore the file: `git checkout -- <file>`.
5. Run the test again. Paste the green block.

Name the one thing you broke. If the test stays green, the test is too weak: fix the test, then repeat.

`scripts/negctl.sh` runs these steps for you and prints the block. Give it the test command and a command that breaks one thing:

```sh
bash scripts/negctl.sh "SHARE_TEST_ONLY='^add: a missing path' bash tests/share.sh" "git checkout origin/main -- bin/handout"
```

It refuses a tree with uncommitted changes to tracked files, wants green before and red under the break, restores the files the break changed, and wants green again. It exits 0 only for green, red, green. Paste the block it prints.

## UI proof

Screens of Handout Bar or the landing page go under `docs/verification/<slug>/` and are linked from the PR by the head commit sha. Never push to a branch made to hold evidence: a link into an evidence branch fails the PR (VER-04). The `ui-change` skill has the steps.

## Not proven

List what the proof does not show, in plain words: a live leg you did not run, a macOS version you did not have, a job on the CI runner that you only ran locally. A short honest list is better than a long claim.

## Rollback

For a stateful change (a deploy, a Worker version, bucket data, a migration, a secret), add a "Rollback" section: the command that undoes it, what it leaves behind, and whether you ran it. An irreversible change is a one-way door and needs a second person's yes in the PR.
