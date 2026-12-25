#!/usr/bin/env bash
# Checks the whole project and exits non-zero if anything is broken.
#
#   GODOT=/path/to/godot game/tools/check.sh
#
# Exit codes: 0 everything passed, 1 a step failed, 2 the check could not start.
# Optional: CHECK_TIMEOUT=seconds per step (default 180)
#           CHECK_LOG_DIR=folder to keep the full logs in
#
# Godot 4.8 exits 0 for most script errors, so each step also has to print no
# error and, except for import, a line proving that it reached the end.
# Must keep working with the bash 3.2 and BSD tools that ship with macOS.
set -uo pipefail

GODOT_VERSION=4.8
CHECK_TIMEOUT="${CHECK_TIMEOUT:-180}"
# Two files with one UID are only a warning, until somebody saves one in the editor.
# Godot gives it when it imports them for the first time. load_all.gd always looks.
ERROR_PATTERN='ERROR:|UID duplicate detected'

step_pid=""
temp_dir=""
failed=0

die() {
  echo "check.sh: $*" >&2
  exit 2
}

stop_step() {
  [ -n "$step_pid" ] || return 0
  kill -TERM -- "-$step_pid" 2>/dev/null
  local tries=0
  while kill -0 -- "-$step_pid" 2>/dev/null && [ "$tries" -lt 20 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  kill -KILL -- "-$step_pid" 2>/dev/null
  step_pid=""
}

clean_up() {
  stop_step
  if [ -n "$temp_dir" ]; then rm -rf "$temp_dir"; fi
}
trap clean_up EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

# run_with_timeout LOG COMMAND...: returns the exit code of the command, or 124
# after CHECK_TIMEOUT seconds. macOS has no `timeout` command.
run_with_timeout() {
  local log=$1 pid status deadline
  shift
  # Job control gives the step its own process group, so stop_step also stops
  # child processes, for example when GODOT is a wrapper script. It is on only
  # here because it would keep Ctrl-C from reaching this script.
  set -m
  "$@" >"$log" 2>&1 </dev/null &
  pid=$!
  set +m
  step_pid=$pid
  deadline=$((SECONDS + CHECK_TIMEOUT))
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      stop_step
      wait "$pid" 2>/dev/null
      return 124
    fi
    sleep 0.1
  done
  wait "$pid" 2>/dev/null
  status=$?
  step_pid=""
  return "$status"
}

# report NAME STATUS LOG PROOF: decides whether a step passed. PROOF is the
# start of a line the step must print, or empty if it has none.
report() {
  local name=$1 status=$2 log=$3 proof=$4 reason="" summary=""
  if [ -n "$proof" ]; then summary="$(grep "^$proof" "$log" | tail -n 1)"; fi

  if [ "$status" -eq 124 ]; then
    reason="stopped after $CHECK_TIMEOUT seconds"
  elif [ "$status" -ne 0 ]; then
    reason="exit code $status"
  elif [ "$name" != tests ] && grep -Eq "$ERROR_PATTERN" "$log"; then
    # Tests may raise errors on purpose. There, GUT and gut_post_run.gd decide.
    reason="errors in the output"
  elif [ -n "$proof" ] && [ -z "$summary" ]; then
    reason="ended before finishing"
  fi

  if [ -z "$reason" ]; then
    echo "ok    $name${summary:+ (${summary#"$proof"})}"
    return
  fi
  failed=1
  echo "FAIL  $name: $reason"
  if grep -Eq "$ERROR_PATTERN" "$log"; then
    echo "----- errors"
    grep -E -A 3 "$ERROR_PATTERN" "$log" | head -n 60
  fi
  echo "----- last lines"
  tail -n 40 "$log"
  echo "-----"
}

# step NAME PROOF GODOT_ARGUMENTS...
step() {
  local name=$1 proof=$2 status
  shift 2
  run_with_timeout "$log_dir/$name.log" "$GODOT" --headless --path "$project" "$@"
  status=$?
  report "$name" "$status" "$log_dir/$name.log" "$proof"
}

case "$CHECK_TIMEOUT" in
  '' | *[!0-9]* | 0*) die "CHECK_TIMEOUT must be a positive whole number of seconds" ;;
esac
[ -n "${GODOT:-}" ] || die "set GODOT to the Godot $GODOT_VERSION program, for example
  GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh"
command -v "$GODOT" >/dev/null 2>&1 && [ ! -d "$GODOT" ] ||
  die "GODOT is not a program that can be run: $GODOT"

project="$(cd "$(dirname "$0")/.." && pwd)" || die "cannot find the project folder"
[ -f "$project/project.godot" ] || die "no project.godot in $project"

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/bora-check.XXXXXX")" || die "cannot create a temporary folder"
log_dir="$temp_dir"
if [ -n "${CHECK_LOG_DIR:-}" ]; then
  mkdir -p "$CHECK_LOG_DIR" && log_dir="$(cd "$CHECK_LOG_DIR" && pwd)" ||
    die "cannot create CHECK_LOG_DIR: $CHECK_LOG_DIR"
fi

run_with_timeout "$log_dir/version.log" "$GODOT" --version
version="$(tail -n 1 "$log_dir/version.log")"
case "$version" in
  "$GODOT_VERSION".*) echo "Godot $version" ;;
  *) die "Godot $GODOT_VERSION is required, but $GODOT reports: ${version:-nothing}" ;;
esac

# Tools and tests never get the player's save folder, see save/save_location.gd.
# This one replaces any that is set outside, and clean_up deletes it.
export BORA_SAVE_DIR="$temp_dir/saves"

# Import first: it registers class names, which the other steps need.
step import "" --import
step load "CHECK OK: " -s res://tools/load_all.gd
step smoke "CHECK OK: " --fixed-fps 60 -s res://tools/smoke.gd
# Both scripts preload project_files.gd, and without load_all.gd nothing has tried to
# compile the other one. Any other broken script fails the load step.
broken_tool='GDScript::reload \(res://tools/(gut_post_run|load_all)\.gd'
if grep -Eq "$broken_tool" "$log_dir/load.log"; then
  # GUT would hang until the timeout if gut_post_run.gd did not compile.
  failed=1
  echo "FAIL  tests: not run, because gut_post_run.gd, load_all.gd or project_files.gd does not compile"
else
  # "-gconfig=" ignores personal GUT settings, which could turn off error tracking.
  step tests "CHECK OK: " --fixed-fps 60 -s res://addons/gut/gut_cmdln.gd \
    -gconfig= -gdir=res://tests -ginclude_subdirs -gexit -gdisable_colors \
    -gpost_run_script=res://tools/gut_post_run.gd
fi

if [ "$failed" -ne 0 ]; then
  echo "Check failed"
  exit 1
fi
echo "Check passed"
