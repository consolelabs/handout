#!/usr/bin/env bash
# Shared setup of the bash suite, sourced by tests/handout.sh. A need_* function builds state that sections of more than one
# CI shard read. The section that owns the state calls it and checks the result; a section of another group calls it too, so its
# shard builds only that state and not the whole group. The second call in one run does nothing.
# Setup may run in many shards, a check may not: this file holds no `check` and no `section` (tests/ci/shard-check.sh).
# shellcheck disable=SC2034,SC2154 # the variables come from tests/handout.sh and go back to it

FIX_PORT=$((base + 204))
# shared setup need_backend: the web server that live shares proxy to (owner: "live shares")
need_backend() {
  [[ -z ${fix_pid:-} ]] || return 0
  mkdir -p "$WORK/backend" && echo "hello fixture" >"$WORK/backend/hello.txt"
  cat >"$WORK/BackendCaddyfile" <<EOF
{
	admin off
	auto_https off
}
http://127.0.0.1:$FIX_PORT {
	bind 127.0.0.1
	root * "$WORK/backend"
	file_server
}
EOF
  caddy run --config "$WORK/BackendCaddyfile" --adapter caddyfile >"$WORK/backend.log" 2>&1 &
  fix_pid=$!
  wait_for_port "$FIX_PORT"
}

# shared setup need_server: the suite's own server on $HANDOUT_PORT (owner: "add + auto-start")
need_server() {
  curl -s -o /dev/null "http://127.0.0.1:$HANDOUT_PORT/" || bash "$SH" start >/dev/null 2>&1
}

# shared setup need_gt_snap: the tenant ten.example.test with R2 on, saved in $GT.on (owner: "state groundwork: G2b")
need_gt_snap() {
  [[ ! -d $GT.on ]] || return 0
  gt_fresh; gwt setup ten.example.test --r2 --bucket ok-bucket >/dev/null 2>&1
  mkdir -p "$GT.on"; cp -R "$GT_HOME" "$GT_DRY" "$GT.on/"
}
gt_restore_on() { rm -rf "$GT_HOME" "$GT_DRY"; cp -R "$GT.on/home" "$GT_HOME"; cp -R "$GT.on/bucket" "$GT_DRY"; }

# shared setup need_gu_snap: the tunnel origin gu.example.test, set up and saved in $GU.snap (owner: "state groundwork: G2c")
need_gu_snap() {
  GU_TOK=cftoken
  [[ ! -d $GU.snap ]] || return 0
  gu_fresh; gwu setup gu.example.test --no-service >/dev/null 2>&1; gu_save
}
