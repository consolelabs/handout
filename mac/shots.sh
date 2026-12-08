#!/bin/bash
# shots.sh: reach a Share Bar state through real clicks and key presses, then capture it.
#
# Usage: mac/shots.sh <scenario> <step file|name>     e.g. mac/shots.sh calm open-popover
#        mac/shots.sh all                             every step file, each with its own scenario
#        mac/shots.sh targets                         the seven Handout Bar capture targets below
#
# Capture targets (`targets` runs them all, light then dark; the file is <task>-<target>-<light|dark>.png,
# task `handout-bar` unless SHOTS_TASK says otherwise, folder docs/verification/share-bar/handout-bar):
#   popover-calm, popover-row-menu       real clicks, popover/steps/calm-popover.steps and row-menu-own.steps
#   all-links-cards, all-links-table     in-app hooks, settings/steps/all-links-cards.shot and all-links-table.shot
#   settings-general, settings-members,  in-app hooks, settings/steps/settings-general.shot, settings-members.shot
#   settings-diagnostics                 and settings-diagnostics.shot (the Tenant Status modal)
# One target: mac/Tests/fixtures/popover/run-shots.sh <step name>, or settings/run-shots.sh <step name>.
#
# It builds the app, starts it against the fake CLI (mac/Tests/fixtures/bin/share) with one
# scenario (mac/Tests/fixtures/scenarios/<scenario>), and replays the step file through the
# Accessibility API (mac/Tests/fixtures/ax/axdrive.swift): a real mouse click at the centre
# of a control found in the app's own tree, a real key press. Nothing sets state inside the
# app (SPEC-009 DEC-56). Each step file runs twice, light then dark; the dark run starts the
# debug app with `-HandoutBarShotsAppearance dark`, so the machine's appearance never changes.
#
# Step file (mac/Tests/fixtures/steps/<name>.steps), one step per line, `#` starts a comment:
#   scenario <name>            default scenario for `shots.sh all`
#   click <control>            real click; <control> is `status-item` or a title/description
#   find <control>             fail unless the control exists
#   click-once <control>       a click with no follow-up AXPress, for a toggling button
#   type <text>                real key presses for the text (letters, digits, space)
#   key <name> [cmd|opt|ctrl|shift]...
#   wait <seconds>
#   shot <label>               capture the frontmost Share Bar window
#   expect-argv <args>         fail unless argv.log holds a whole call equal to <args>
#                              (the leading `--profile <name>` is ignored)
#   negative                   the file is a negative control: `shots.sh all` runs it and
#                              requires it to fail and to write no image
#
# Images go to docs/verification/share-bar/<task>-<label>-<light|dark>.png (SHOTS_TASK,
# default 4b4; SHOTS_OUT overrides the directory). They are written to a temp directory
# and moved only after every step of both runs passed: a failing step leaves no image.
# A missing control fails the run with its name.
#
# Needs: Accessibility granted to the parent terminal, a logged-in unlocked desktop, jq.
set -euo pipefail

MAC_DIR="$(cd "$(dirname "$0")" && pwd)"
FIXTURES="$MAC_DIR/Tests/fixtures"
OUT_DIR="${SHOTS_OUT:-$MAC_DIR/../docs/verification/share-bar}"
TASK="${SHOTS_TASK:-4b4}"
WORK_ROOT="$MAC_DIR/build/shots"

die() { echo "shots.sh: $*" >&2; exit 1; }

[[ $# -ge 1 ]] || die "usage: mac/shots.sh <scenario> <step file|name> | all | targets"

# Globals, so the EXIT trap can read them after any function returns.
APP_PID=""
RUN_DIR=""
IMG_DIR=""
cleanup() {
  if [[ -n $APP_PID ]]; then
    pkill -P "$APP_PID" 2>/dev/null || true
    kill "$APP_PID" 2>/dev/null || true
    wait "$APP_PID" 2>/dev/null || true
  fi
  if [[ -n $RUN_DIR && -d $RUN_DIR ]]; then mv "$RUN_DIR" "$RUN_DIR.gone.$$" 2>/dev/null || true; fi
  if [[ -n $IMG_DIR && -d $IMG_DIR ]]; then mv "$IMG_DIR" "$IMG_DIR.gone.$$" 2>/dev/null || true; fi
}
trap cleanup EXIT

build_app() {
  echo "== build (debug)"
  swift build --package-path "$MAC_DIR" >/dev/null
  local bin
  bin="$(swift build --package-path "$MAC_DIR" --show-bin-path)"
  [[ -x $bin/HandoutBar ]] || die "build did not produce $bin/HandoutBar"
  APP="$WORK_ROOT/Share Bar.app"
  mkdir -p "$APP/Contents/MacOS"
  cp "$bin/HandoutBar" "$APP/Contents/MacOS/HandoutBar"
  cp "$MAC_DIR/Info.plist" "$APP/Contents/Info.plist"
  # Its own bundle id: the app under test never shares defaults with an installed Share Bar.
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier so.console.handout-bar.shots" "$APP/Contents/Info.plist"
  codesign --force --sign - "$APP" >/dev/null 2>&1
}

run_inprocess_popover() { # run_inprocess_popover <scenario> <script> <label>
  local scenario="$1" script="$2" label="$3" appearance image waited
  local scenario_dir="$FIXTURES/scenarios/$scenario"
  [[ -d $scenario_dir ]] || die "no scenario: $scenario"
  mkdir -p "$WORK_ROOT" "$OUT_DIR"
  echo "== $scenario / $label (in-process)"
  for appearance in light dark; do
    RUN_DIR="$(mktemp -d "$WORK_ROOT/run.XXXXXX")"
    mkdir -p "$RUN_DIR/scenario"
    cp "$scenario_dir"/* "$RUN_DIR/scenario/"
    : > "$RUN_DIR/argv.log"
    image="$OUT_DIR/$TASK-$label-$appearance.png"
    local style_args=()
    [[ $appearance == dark ]] && style_args=(-HandoutBarShotsAppearance dark)
    SHARE_BIN="$FIXTURES/bin/share" SHARE_FAKE_DIR="$RUN_DIR" SHARE_FAKE_DELAY=0.4 \
      "$APP/Contents/MacOS/HandoutBar" ${style_args[@]+"${style_args[@]}"} \
      -HandoutBarShotsScreen "$script" -HandoutBarShotsOutput "$image" >"$RUN_DIR/app.log" 2>&1 &
    APP_PID=$!
    waited=0
    while [[ ! -s $RUN_DIR/shots-ready ]]; do
      sleep 0.3
      waited=$((waited + 1))
      kill -0 "$APP_PID" 2>/dev/null || die "$label ($appearance): the app exited (see $RUN_DIR/app.log)"
      [[ $waited -lt 200 ]] || die "$label ($appearance): the script never finished (see $RUN_DIR/app.log)"
    done
    [[ -s $image ]] || die "$label ($appearance): in-process capture wrote nothing"
    pkill -P "$APP_PID" 2>/dev/null || true
    kill "$APP_PID" 2>/dev/null || true
    wait "$APP_PID" 2>/dev/null || true
    APP_PID=""
    mv "$RUN_DIR" "$RUN_DIR.done" 2>/dev/null || true
    RUN_DIR=""
    echo "wrote ${OUT_DIR#"$MAC_DIR/../"}/$(basename "$image")"
  done
}

if [[ $1 == targets ]]; then
  export SHOTS_OUT="${SHOTS_OUT:-$MAC_DIR/../docs/verification/share-bar/handout-bar}"
  export SHOTS_TASK="${SHOTS_TASK:-handout-bar}"
  OUT_DIR="$SHOTS_OUT"
  TASK="$SHOTS_TASK"
  if [[ ${SHOTS_INPROCESS:-0} == 1 ]]; then
    mkdir -p "$WORK_ROOT" "$OUT_DIR"
    build_app
    run_inprocess_popover calm "popover" popover-calm
    run_inprocess_popover admin "popover-menu:c4c2a0" popover-row-menu
  else
    bash "$FIXTURES/popover/run-shots.sh" calm-popover row-menu-own
  fi
  bash "$FIXTURES/settings/run-shots.sh" all-links-cards all-links-table settings-general settings-members settings-diagnostics
  exit 0
fi

build_driver() {
  AX="$WORK_ROOT/axdrive"
  local src="$FIXTURES/ax/axdrive.swift"
  if [[ ! -x $AX || $src -nt $AX ]]; then
    echo "== build axdrive"
    swiftc -O "$src" -o "$AX"
  fi
  "$AX" trusted >/dev/null 2>&1 || die "Accessibility is not granted to this terminal (System Settings > Privacy & Security > Accessibility)"
}

# A menu bar manager (Hidden Bar) pushes third-party status items out of the bar while it is
# collapsed, and AppKit then reports no item at all. When the app's item is missing and
# Hidden Bar runs, click Hidden Bar's own item once to expand it and look again.
status_item_ready() { # status_item_ready <app pid>
  "$AX" find "$1" status-item 3 >/dev/null 2>&1 && return 0
  local hb
  hb="$(pgrep -x "Hidden Bar" | head -1 || true)"
  [[ -n $hb ]] || return 1
  "$AX" click "$hb" status-item 2 >/dev/null 2>&1 || return 1
  sleep 1
  "$AX" find "$1" status-item 6 >/dev/null 2>&1
}

# step_error <n> <line> <message>
step_error() { echo "shots.sh: step $1 ($2): $3" >&2; exit 1; }

run_steps() { # run_steps <scenario> <steps file> <light|dark>
  local scenario="$1" steps="$2" appearance="$3" n=0 line cmd rest out
  local scenario_dir="$FIXTURES/scenarios/$scenario"
  [[ -d $scenario_dir ]] || die "no scenario: $scenario (look in mac/Tests/fixtures/scenarios)"

  RUN_DIR="$(mktemp -d "$WORK_ROOT/run.XXXXXX")"
  mkdir -p "$RUN_DIR/scenario"
  cp "$scenario_dir"/* "$RUN_DIR/scenario/"
  : > "$RUN_DIR/argv.log"

  local style_args=()
  [[ $appearance == dark ]] && style_args=(-HandoutBarShotsAppearance dark)
  SHARE_BIN="$FIXTURES/bin/share" SHARE_FAKE_DIR="$RUN_DIR" SHARE_FAKE_DELAY=0.4 \
    "$APP/Contents/MacOS/HandoutBar" ${style_args[@]+"${style_args[@]}"} >"$RUN_DIR/app.log" 2>&1 &
  APP_PID=$!

  # The app is up once its status item is in the Accessibility tree.
  status_item_ready "$APP_PID" || step_error 0 "launch" "the app's status item never appeared; if a menu bar manager is collapsed, expand it (see $RUN_DIR/app.log)"
  sleep 1.5   # first profiles read

  while IFS= read -r line || [[ -n $line ]]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    [[ -n $line ]] || continue
    n=$((n + 1))
    cmd="${line%% *}"
    rest=""
    [[ $line == *" "* ]] && rest="${line#* }"
    case $cmd in
      scenario|negative) ;;
      click)
        [[ -n $rest ]] || step_error "$n" "$line" "click needs a control"
        [[ $rest != status-item ]] || status_item_ready "$APP_PID" || step_error "$n" "$line" "missing control: status-item (hidden by the menu bar?)"
        out="$("$AX" click "$APP_PID" "$rest" 4 2>&1)" || step_error "$n" "$line" "$out"
        sleep 0.6 ;;
      click-once)
        # a toggling button: the click only, no follow-up AXPress (which would fire it twice)
        [[ -n $rest ]] || step_error "$n" "$line" "click-once needs a control"
        out="$(AXDRIVE_NO_PRESS=1 "$AX" click "$APP_PID" "$rest" 4 2>&1)" || step_error "$n" "$line" "$out"
        sleep 0.6 ;;
      type)
        [[ -n $rest ]] || step_error "$n" "$line" "type needs text"
        out="$("$AX" type "$rest" 2>&1)" || step_error "$n" "$line" "$out"
        sleep 0.4 ;;
      find)
        out="$("$AX" find "$APP_PID" "$rest" 4 2>&1)" || step_error "$n" "$line" "$out" ;;
      key)
        # shellcheck disable=SC2086
        out="$("$AX" key $rest 2>&1)" || step_error "$n" "$line" "$out"
        sleep 0.4 ;;
      wait)
        sleep "$rest" ;;
      shot)
        [[ -n $rest ]] || step_error "$n" "$line" "shot needs a label"
        sleep 0.5
        local win
        win="$("$AX" window "$APP_PID" 2>&1)" || step_error "$n" "$line" "$win"
        mkdir -p "$IMG_DIR"
        screencapture -x -o -l "$win" "$IMG_DIR/$TASK-$rest-$appearance.png" || step_error "$n" "$line" "screencapture failed"
        [[ -s $IMG_DIR/$TASK-$rest-$appearance.png ]] || step_error "$n" "$line" "screencapture wrote nothing" ;;
      expect-argv)
        [[ -n $rest ]] || step_error "$n" "$line" "expect-argv needs the arguments to look for"
        sleep 0.8
        # A whole logged call, with or without its leading `--profile <name>`.
        sed 's/^--profile [^ ]* //' "$RUN_DIR/argv.log" | grep -qxF -- "$rest" \
          || step_error "$n" "$line" "no CLI call logged \"$rest\" (argv.log: $(tr '\n' ';' < "$RUN_DIR/argv.log"))" ;;
      *) step_error "$n" "$line" "unknown step" ;;
    esac
  done < "$steps"

  cp "$RUN_DIR/argv.log" "$IMG_DIR/argv-$appearance.log"
  pkill -P "$APP_PID" 2>/dev/null || true
  kill "$APP_PID" 2>/dev/null || true
  wait "$APP_PID" 2>/dev/null || true
  APP_PID=""
  mv "$RUN_DIR" "$RUN_DIR.done" 2>/dev/null || true
  RUN_DIR=""
}

resolve_steps() { # resolve_steps <name|path>
  if [[ -f $1 ]]; then echo "$1"; elif [[ -f $FIXTURES/steps/$1.steps ]]; then echo "$FIXTURES/steps/$1.steps"; else die "no step file: $1"; fi
}

run_one() { # run_one <scenario> <step name|path>
  local steps
  steps="$(resolve_steps "$2")"
  echo "== $1 / $(basename "$steps" .steps)"
  IMG_DIR="$(mktemp -d "$WORK_ROOT/img.XXXXXX")"
  run_steps "$1" "$steps" light
  run_steps "$1" "$steps" dark
  mkdir -p "$OUT_DIR"
  local f
  for f in "$IMG_DIR"/*.png; do
    [[ -e $f ]] || continue
    mv -f "$f" "$OUT_DIR/"
    echo "wrote ${OUT_DIR#"$MAC_DIR/../"}/$(basename "$f")"
  done
  echo "argv.log (light): $(tr '\n' ';' < "$IMG_DIR/argv-light.log")"
  mv "$IMG_DIR" "$IMG_DIR.done"
  IMG_DIR=""
}

mkdir -p "$WORK_ROOT" "$OUT_DIR"
build_app
build_driver

if [[ $1 == all ]]; then
  for steps in "$FIXTURES"/steps/*.steps; do
    scenario="$(sed -n 's/^scenario[[:space:]]*//p' "$steps" | head -1)"
    [[ -n $scenario ]] || die "$(basename "$steps") has no scenario line"
    if grep -q '^negative[[:space:]]*$' "$steps"; then
      # A negative control must fail by itself and leave no image behind.
      before="$(find "$OUT_DIR" -name '*.png' 2>/dev/null | wc -l | tr -d ' ')"
      if bash "$0" "$scenario" "$steps" >/dev/null 2>&1; then die "negative control $(basename "$steps") passed; it must fail"; fi
      after="$(find "$OUT_DIR" -name '*.png' 2>/dev/null | wc -l | tr -d ' ')"
      [[ $before == "$after" ]] || die "negative control $(basename "$steps") wrote an image"
      echo "== $scenario / $(basename "$steps" .steps): failed as required, no image"
      continue
    fi
    run_one "$scenario" "$steps"
  done
else
  [[ $# -ge 2 ]] || die "usage: mac/shots.sh <scenario> <step file|name>"
  run_one "$1" "$2"
fi
