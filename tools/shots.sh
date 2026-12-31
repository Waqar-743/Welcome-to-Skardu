#!/bin/bash
# tools/shots.sh name "flags" ... : renders dev screenshots into build/shots
cd "$(dirname "$0")/.."; mkdir -p build/shots; W=$PWD/build/shots
if command -v cygpath >/dev/null; then W=$(cygpath -m "$W"); fi
while [ $# -gt 0 ]; do echo -n "$1: "; bash tools/godot.sh 120 --path game -- $2 "--out=$W/$1.png" 2>&1 | grep -E "SHOT|BENCH|ERROR|error|at:" | head -8; shift 2; done
