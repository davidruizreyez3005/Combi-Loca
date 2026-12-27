#!/usr/bin/env bash
# Import the project, then run the headless tests.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

[ -x "$GODOT_BIN" ] || die "run tools/build/setup_toolchain.sh first"
run_godot --import
log="$(mktemp)"
trap 'rm -f "${log:?}"' EXIT
# A fixed frame time makes the driving tests repeatable and faster than real time.
run_godot --fixed-fps 60 --script res://tests/run_tests.gd | tee "$log"
grep -q '^ALL TESTS PASSED' "$log" || die "the tests did not finish"
