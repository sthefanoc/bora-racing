#!/usr/bin/env bash
# Checks the whole project and exits non-zero if anything is broken.
#
#   GODOT=/path/to/godot game/tools/check.sh
#
# Exit codes: 0 everything passed, 1 a step failed, 2 the check could not start.
# Optional: CHECK_TIMEOUT=seconds per step (default 600)
#           CHECK_LOG_DIR=folder to keep the full logs in
#
# Godot 4.8 exits 0 for most script errors, so each step also has to print no
# error and, except for import, a line proving that it reached the end.
# Must keep working with the bash 3.2 and BSD tools that ship with macOS.
set -uo pipefail

GODOT_VERSION=4.8
CHECK_TIMEOUT="${CHECK_TIMEOUT:-600}"
# The test files are shared by this many Godot processes, which run at the same time.
# At most 9, because the logs are found by one digit.
TEST_PARTS=4
# Two files with one UID are only a warning, until somebody saves one in the editor.
# Godot gives it when it imports them for the first time. load_all.gd always looks.
ERROR_PATTERN='ERROR:|UID duplicate detected'

step_pids=""
temp_dir=""
failed=0

die() {
  echo "check.sh: $*" >&2
  exit 2
}

# Stops everything that start_command started.
stop_step() {
  local pid tries=0
  for pid in $step_pids; do kill -TERM -- "-$pid" 2>/dev/null; done
  for pid in $step_pids; do
    while kill -0 -- "-$pid" 2>/dev/null && [ "$tries" -lt 20 ]; do
      sleep 0.1
      tries=$((tries + 1))
    done
    kill -KILL -- "-$pid" 2>/dev/null
  done
  step_pids=""
}

clean_up() {
  stop_step
  if [ -n "$temp_dir" ]; then rm -rf "$temp_dir"; fi
}
trap clean_up EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

# start_command LOG COMMAND...: runs it in the background and adds it to step_pids.
start_command() {
  local log=$1
  shift
  # Job control gives the command its own process group, so stop_step also stops
  # child processes, for example when GODOT is a wrapper script. It is on only
  # here because it would keep Ctrl-C from reaching this script.
  set -m
  "$@" >"$log" 2>&1 </dev/null &
  step_pids="$step_pids $!"
  set +m
}

# finish_step: waits for all that was started and sets step_statuses to their exit
# codes, in the same order. 124 is one that was stopped after CHECK_TIMEOUT seconds.
# macOS has no `timeout` command, and bash 3.2 cannot wait for a limited time.
finish_step() {
  local pid status pids=$step_pids running=1 late="" deadline=$((SECONDS + CHECK_TIMEOUT))
  while [ -n "$running" ]; do
    running=""
    for pid in $pids; do
      if kill -0 "$pid" 2>/dev/null; then running="$running $pid "; fi
    done
    if [ -n "$running" ] && [ "$SECONDS" -ge "$deadline" ]; then
      late=$running
      break
    fi
    [ -z "$running" ] || sleep 0.1
  done
  # Also stops what a finished command left behind.
  stop_step
  step_statuses=""
  for pid in $pids; do
    wait "$pid" 2>/dev/null
    status=$?
    case "$late" in *" $pid "*) status=124 ;; esac
    step_statuses="$step_statuses $status"
  done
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
  elif [ "${name#tests}" = "$name" ] && grep -Eq "$ERROR_PATTERN" "$log"; then
    # Tests may raise errors on purpose. There, GUT and gut_post_run.gd decide.
    reason="errors in the output"
  elif [ -n "$proof" ] && [ -z "$summary" ]; then
    reason="ended before finishing"
  fi

  if [ -z "$reason" ]; then
    # run_tests prints one line for all parts.
    [ "${name#tests}" = "$name" ] || return
    echo "ok    $name${summary:+ (${summary#"$proof"})}"
    return
  fi
  failed=$((failed + 1))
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
  local name=$1 proof=$2
  shift 2
  start_command "$log_dir/$name.log" "$GODOT" --headless --path "$project" "$@"
  finish_step
  report "$name" "${step_statuses# }" "$log_dir/$name.log" "$proof"
}

# Makes sure that the parts together ran every test file once. A mistake in how the files
# are shared would otherwise go unnoticed, because each part only knows its own files.
check_test_files() {
  local expected="$temp_dir/expected" ran="$temp_dir/ran" missing twice
  (cd "$project" && find tests -name 'test_*.gd') | LC_ALL=C sort >"$expected"
  cat "$log_dir"/tests-[0-9].log | sed -n 's|^RAN: res://||p' | LC_ALL=C sort >"$ran"
  missing="$(LC_ALL=C comm -23 "$expected" "$ran")"
  twice="$(uniq -d "$ran")"
  [ -n "$missing$twice" ] || return 0
  failed=$((failed + 1))
  echo "FAIL  tests: the $TEST_PARTS parts did not run every test file once. See run_tests in"
  echo "      check.sh and gut_pre_run.gd, which share the files"
  if [ -n "$missing" ]; then echo "----- not run"; echo "$missing"; fi
  if [ -n "$twice" ]; then echo "----- run more than once"; echo "$twice"; fi
  echo "-----"
  return 1
}

# Runs all tests, shared by TEST_PARTS processes. gut_pre_run.gd deals out the files.
run_tests() {
  local part=1 status failed_before=$failed saves=$BORA_SAVE_DIR
  # A log that an earlier check left in CHECK_LOG_DIR must not count for this one.
  rm -f "$log_dir"/tests-[0-9].log
  while [ "$part" -le "$TEST_PARTS" ]; do
    # Each has its own saves, so that they cannot disturb each other.
    export BORA_TEST_PART="$part/$TEST_PARTS" BORA_SAVE_DIR="$saves-$part"
    # "-gconfig=" ignores personal GUT settings, which could turn off error tracking.
    start_command "$log_dir/tests-$part.log" "$GODOT" --headless --path "$project" \
      --fixed-fps 60 -s res://addons/gut/gut_cmdln.gd \
      -gconfig= -gdir=res://tests -ginclude_subdirs -gexit -gdisable_colors \
      -gpre_run_script=res://tools/gut_pre_run.gd \
      -gpost_run_script=res://tools/gut_post_run.gd
    part=$((part + 1))
  done
  unset BORA_TEST_PART
  export BORA_SAVE_DIR="$saves"
  finish_step
  part=1
  for status in $step_statuses; do
    report "tests, part $part of $TEST_PARTS" "$status" "$log_dir/tests-$part.log" "CHECK OK: "
    part=$((part + 1))
  done
  [ "$failed" -eq "$failed_before" ] || return
  check_test_files || return
  # Each log has a line "CHECK OK: 150 tests passed, 2 pending or without asserts".
  cat "$log_dir"/tests-[0-9].log | awk '/^CHECK OK: / { passed += $3; pending += $6 }
    END { printf "ok    tests (%d tests passed, %d pending or without asserts)\n", passed, pending }'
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

start_command "$log_dir/version.log" "$GODOT" --version
finish_step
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
# These scripts preload project_files.gd, and without load_all.gd nothing has tried to
# compile the others. Any other broken script fails the load step.
broken_tool='GDScript::reload \(res://tools/(gut_pre_run|gut_post_run|load_all)\.gd'
if grep -Eq "$broken_tool" "$log_dir/load.log"; then
  # GUT would hang until the timeout if gut_post_run.gd did not compile.
  failed=$((failed + 1))
  echo "FAIL  tests: not run, because gut_pre_run.gd, gut_post_run.gd, load_all.gd or project_files.gd does not compile"
else
  run_tests
fi

if [ "$failed" -ne 0 ]; then
  echo "Check failed"
  exit 1
fi
echo "Check passed"
