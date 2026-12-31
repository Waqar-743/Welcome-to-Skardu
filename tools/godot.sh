#!/bin/bash
# Runs Godot with a machine-wide lock: this laptop can only hold one at a time. Usage: bash tools/godot.sh [seconds] godot-args...
# Prints an error and exits 124 when the time limit is hit. Example: bash tools/godot.sh 120 --headless --path game -s res://tests/test_props.gd
cd "$(dirname "$0")/.."; T=170; [[ $1 =~ ^[0-9]+$ ]] && { T=$1; shift; }; mkdir -p build
exec 9>build/godot.lock; n=0
until mkdir build/godot.busy 2>/dev/null; do
  o=$(cat build/godot.busy/until 2>/dev/null || echo 0); [ "$o" -gt 0 ] && [ "$(date +%s)" -gt "$o" ] && rm -rf build/godot.busy
  sleep 2; n=$((n+2)); [ $n -gt 1500 ] && { echo "lock wait timed out"; exit 125; }
done
echo $(( $(date +%s) + T + 15 )) > build/godot.busy/until; trap 'rm -rf build/godot.busy' EXIT
if [[ -z $GODOT ]]; then
  GODOT=$HOME/tools/godot48/Godot_v4.8-stable_win64_console.exe
  [[ -x $GODOT ]] || GODOT=$(command -v godot || command -v godot4)
fi
[[ -n $GODOT ]] || { echo "Set GODOT to the Godot 4.8 executable." >&2; exit 1; }
timeout -k 5 "$T" "$GODOT" "$@"
