---
name: ui-change
description: Change what a screen or page shows. Use when a task touches UI code, layout, copy on a screen, or a visual asset. Covers the design source, a local run, before and after screens, and the proof.
---

# Change the UI

Run every command from the repo root. This file holds the steps only; `AGENTS.md` holds the rules. The UI here is Handout Bar (`mac/`) and the landing page (`site/index.html`).

## 1. Find the design source

Read the design guideline and the canvas link in `docs/product/design/` before you change a screen, when the repo has them. A change that breaks a design rule updates the guideline in the same PR.

## 2. Run it locally

Start the app the way a user sees it. Handout Bar: `bash mac/build.sh 0.0.0` builds an unsigned app, and `bash mac/shots.sh <scenario> <step file>` drives it against the fake CLI under `mac/Tests/fixtures/bin/` and saves light and dark screenshots (it needs Accessibility for your terminal). The landing page: open `site/index.html` in a browser, then run `bash site/check.sh`.

## 3. Capture before

Take a screenshot of each screen you will change, before you touch the code.

## 4. Change it

Make the change. One screen state per commit when you can.

## 5. Capture after

Take the same screenshots again, one pair per changed screen. Say which screens you checked and which you did not.

## 6. Keep evidence in the PR

When the repo keeps golden images (screenshot tests), a changed golden is the evidence: Files changed shows before and after, so copy it nowhere else. For a screen no golden covers, commit the screens under `docs/verification/<slug>/` in the same PR and link them in the PR body by the head commit sha (never by a branch name):

```
https://github.com/<owner>/<repo>/blob/<sha>/docs/verification/<slug>/<file>.png?raw=true
```

Never push evidence to a side branch.

## 7. Write the proof

A UI change is a behavior change: add `docs/verification/<slug>.md` with a green run and a negative control (VER-02, VER-03). Then follow `ship-pr`, steps 5 to 7.
