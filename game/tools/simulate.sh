#!/usr/bin/env bash
# Runs races between computer cars and prints how they went. With "career" as the first
# word, simulated players go through the career instead and spend their prizes.
#
#   GODOT=/path/to/godot game/tools/simulate.sh [career] [OPTIONS]
#
# With --help it lists the options. The same options always print the same races.
#
# Exit codes of the races: 0 all cars finished without help, 1 a car did not finish or the
# simulation broke, 2 wrong options or it could not start, 3 all cars finished, but
# some had to be put back on the road. Those of the career: 0 it ran, whatever came of it,
# 1 the simulation broke, 2 wrong options or it could not start.
#
# Must keep working with the bash 3.2 and BSD tools that ship with macOS.
set -uo pipefail

die() {
  echo "simulate.sh: $*" >&2
  exit 2
}

[ -n "${GODOT:-}" ] || die "set GODOT to the Godot 4.8 program, for example
  GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/simulate.sh"
command -v "$GODOT" >/dev/null 2>&1 && [ ! -d "$GODOT" ] ||
  die "GODOT is not a program that can be run: $GODOT"
project="$(cd "$(dirname "$0")/.." && pwd)" || die "cannot find the project folder"

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/bora-simulate.XXXXXX")" ||
  die "cannot create a temporary folder"
trap 'rm -rf "$temp_dir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
log="$temp_dir/log"

script=simulate_races.gd
if [ "${1:-}" = career ]; then
  script=simulate_careers.gd
  shift
fi
# The simulated careers must not replace a career that someone keeps in a folder of theirs.
mkdir "$temp_dir/saves" || die "cannot create a temporary folder"
export BORA_SAVE_DIR="$temp_dir/saves"

# Import first: it registers class names, which the simulation needs.
"$GODOT" --headless --path "$project" --import >"$log" 2>&1 </dev/null || {
  cat "$log" >&2
  die "the project does not import"
}
# --fixed-fps lets the game run as fast as it can, with ticks of the usual length.
"$GODOT" --headless --no-header --path "$project" --fixed-fps 60 \
  -s "res://tools/$script" -- "$@" 2>&1 </dev/null | tee "$log"
status=${PIPESTATUS[0]}

# Godot exits 0 for most script errors.
if grep -q 'ERROR:' "$log"; then
  echo "simulate.sh: errors in the output" >&2
  exit 1
fi
if [ "$status" -ne 2 ] && ! grep -q '^SIMULATION OVER: ' "$log"; then
  echo "simulate.sh: ended before finishing" >&2
  exit 1
fi
exit "$status"
