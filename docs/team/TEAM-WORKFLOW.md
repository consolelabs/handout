# Team workflow

How Handout, a public repo, takes changes from maintainers, teammates and outside contributors, each with a coding agent, and stays safe. This page gives the reasons. The rules themselves live in [`AGENTS.md`](../../AGENTS.md), one home for agents and people alike. Each rule there cites a Repokit control ID; this page cites the same IDs and never restates a rule.

## Why

- Anyone can open a PR. Most contributors are strangers, so the repo trusts a check and a maintainer's review, not the author.
- Everyone builds with an agent. Work starts at the keyboard, not in a meeting.
- A fork PR is untrusted code. It never runs where a secret or owned hardware can be reached.
- The fix: a machine checks the shape of every change, and a maintainer decides what lands.

## The loop

```
 idea --> comment on an issue --> build with an agent --> PR = the proposal --> maintainer review --> merge
            (a maintainer assigns)    (fork or branch)      (demo + proof)          (approve)          (pr-merge.sh)
                     |                                           |                       |
                     v                                           v                       v
             the issue shows                            pr-shape checks the      only a maintainer
             who builds what                            shape in CI, with no     merges, and a door
                                                        PR code on the runner    needs a second yes
```

## Why each rule exists

| Rule | Why |
|---|---|
| Work queue (PLAN-01, PLAN-04) | A claim in a comment shows who builds what, and a maintainer assigns it. A PR that links its issue keeps the issue list true. |
| Never commit on main (BLD-03) | A commit on main skips review. The hook prints the fix at the moment the agent would break the rule. |
| One home for rules (BLD-01) | Two copies drift. `AGENTS.md` holds the rules; every other page cites an ID. |
| Rule mirror (BLD-02) | This page and `AGENTS.md` drift apart when only one is edited. `pr-shape` fails a PR that changes either one while they cite different rule IDs. |
| Git hooks (BLD-07) | The Claude Code hook sees only Claude Code. A git hook sees every agent and every person. It is opt-in per clone, so `doctor.sh` sets it and reports when it is off. |
| One rule set for every agent (BLD-08) | Cursor does not read `AGENTS.md` the way Claude Code does. The rules are rendered into `.cursor/rules/`, so no agent reads different rules. |
| Lessons at session start (BLD-04) | An agent that starts cold repeats paid-for mistakes. One short index prevents that. |
| Playbooks (BLD-05) | A step list an agent can follow beats a rule it has to interpret. |
| A contributing guide (BLD-09) | A stranger cannot ask the team in the hallway. The guide says how to build, test and get a PR reviewed. |
| A license (REL-05) | Without one the code is all rights reserved, and an outside PR has no terms to land under. |
| Local check (VER-01) | CI should confirm what the author already knows, not discover it. |
| Proof with a negative control (VER-02, VER-03) | A maintainer can re-run the proof. A test that never went red proves nothing. |
| PR template (MRG-01) | Four sections, so a reviewer finds the demo and the proof in the same place every time. |
| Conventional title (MRG-02) | The title becomes the commit subject on main. |
| Merge guard (MRG-03) | A script refuses a draft, a red or pending check and a conflict, whoever runs it. |
| Branch protection (MRG-05) | Only a maintainer merges, and the required checks hold even for a maintainer in a hurry. |
| The harness guards itself (MRG-06) | A PR that edits the guard could edit the guard's own refusal. A change to `scripts/`, `.github/`, `.githooks/`, `.claude/`, `kit.toml` or `repokit.toml` needs a maintainer to read it and name its head sha at merge. |
| PR checks with no PR code (CI-01) | `pull_request_target` takes the workflow and the check scripts from the base branch, so a fork PR cannot change what checks it. |
| No owned runner for a fork PR (CI-09) | A fork PR could run its own code on a self-hosted runner. GitHub-hosted runners are free on a public repo and thrown away after each job. |
| Owners (CI-05) | A script or workflow nobody owns is a script nobody fixes. |
| No secrets (BLD-06) | A leaked key in a public repo is found by scrapers in minutes. A grep scanner needs nothing installed, so every PR runs it. |
| Proof marker and evidence (VER-04, VER-05) | A `no-proof:` line with no real reason is a skipped check in disguise. Evidence on a side branch is lost when the branch is deleted, so it stays in the PR. |
| One-way doors (MRG-04) | A change that is hard to undo needs a second person. The guard reads the door paths from the base branch, so the PR cannot edit its own door. A repo with one maintainer has no second person: that maintainer's own merge is the yes. |
| Tests for every stack (CI-03, CI-10) | A stack with no test job is a stack nobody tests. The bash suite and the Swift package each have a job, and the Swift tests run with no host app. The tests run under `pull_request`, where a fork PR gets no secret. |
| Cancel a superseded run (CI-06) | A run a newer push made pointless only holds a runner. Each workflow cancels the run its next push replaces. |
| Run what the change touches (CI-07) | The full suite takes about half an hour on one machine. A change to `mac/` alone skips it, and a CLI change skips the Swift job, so a PR waits only for what it can break. |
| Changelog and release notes (REL-01, REL-02, REL-04) | Release notes should be a script, not a chore. Here the script is `bin/changelog`: it builds the changelog from the conventional PR titles, so a hand-written line would be wiped, and the tagged-line check stays off. The release channel is written down, so a release does not depend on one person's memory. |
| Daily digest (OPS-01) | A digest read each morning replaces the stand-up, so the team sees state without a meeting. |
| Design (DSN-01, DSN-02) | An agent builds what the files say. The system design and the design guideline are files, so the agent reads them before it builds. |

## One-way doors

Reversible work from a maintainer merges when the checks pass. Work from an outside contributor merges after a maintainer approves it. A change that is hard to undo needs a second person's recorded yes in the PR before it merges. A repo that lists one login in `maintainers` (`kit.toml` `[repo]`, or legacy `repokit.toml`) has a sole maintainer, and that person's own merge is the yes for a door; a harness change still needs the head sha. The door table is in `AGENTS.md`.

## What is special about Handout

- **The bash 3.2 floor.** The CLI is one bash file that runs under the macOS system bash. The suite restricts `PATH` to hit it, and the traps that bit once each are lessons in `.claude/memory/MEMORY.md`, printed at session start (BLD-04).
- **Names kept from the share era.** Live installs call the old names: a Keychain item, a service label, a Worker route. A rename strands them, so each kept name is a one-way door (MRG-04).
- **A deployed Worker reads what the CLI writes.** A wire or on-disk format change must stay readable by the Worker and by an older CLI, so it is a door too.
