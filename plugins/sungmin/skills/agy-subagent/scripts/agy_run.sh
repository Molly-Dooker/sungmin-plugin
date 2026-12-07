#!/bin/bash
# Run agy (Antigravity CLI) once, non-interactively, at one permission level.
# usage: agy_run.sh <read|edit|run|full> <workdir> <prompt> [extra agy flags...]
#   read  read and web search only: workdir read-only, no file writes, no shell commands
#   edit  read, web search, edit files in workdir: no shell commands
#   run   edit plus shell commands: writes limited to workdir (and AGY_RW_EXTRA), network and ssh open
#   full  no confinement at all (only when the user asked for it)
# env: AGY_TIMEOUT (default 30m), AGY_RW_EXTRA (colon-separated extra writable dirs for edit/run)
# stdout: agy's json envelope (conversation_id, status, response, denied_actions, ...)
set -euo pipefail
[ $# -ge 3 ] || { sed -n 3,10p "$0" >&2; exit 2; }
level=$1; ws=$(realpath "$2"); prompt=$3; shift 3
agy_cmd=(agy -p "$prompt" --output-format json --print-timeout "${AGY_TIMEOUT:-30m}" "$@")

case $level in
  read) wsbind=--ro-bind; agy_cmd+=(--settings '{"permissions":{"deny":["write_file(*)","command(*)"]}}') ;;
  edit) wsbind=--bind;    agy_cmd+=(--settings '{"permissions":{"deny":["command(*)"]}}') ;;
  run)  wsbind=--bind;    agy_cmd+=(--dangerously-skip-permissions) ;;
  full) cd "$ws"; exec "${agy_cmd[@]}" --dangerously-skip-permissions </dev/null ;;
  *) echo "level must be read, edit, run or full" >&2; exit 2 ;;
esac

# agy's own permission checks do not stop its file tool writing outside the workspace, and in
# print mode it reruns sandbox-blocked commands outside its sandbox, so the OS sandbox is the boundary.
# ~/.gemini stays writable: agy keeps its login and conversations there.
bw=(bwrap --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp
    --bind "$HOME/.gemini" "$HOME/.gemini" "$wsbind" "$ws" "$ws")
if [ "$level" != read ] && [ -n "${AGY_RW_EXTRA:-}" ]; then
  IFS=: read -ra extra <<<"$AGY_RW_EXTRA"
  for d in "${extra[@]}"; do bw+=(--bind "$(realpath "$d")" "$(realpath "$d")"); done
fi
exec "${bw[@]}" --chdir "$ws" --die-with-parent "${agy_cmd[@]}" </dev/null
