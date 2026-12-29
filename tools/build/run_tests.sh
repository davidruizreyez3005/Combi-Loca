#!/usr/bin/env bash
# Import the project, then run the headless test groups at the same time.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

[ -x "$GODOT_BIN" ] || die "run tools/build/setup_toolchain.sh first"
run_godot --import
logs="$(mktemp -d)"
trap 'rm -rf "${logs:?}"' EXIT
groups=(basics menu models driving city whole fares barrio story missions crew yard stage baile room rain vecinos)
# One group for each processor. With more, the streets load too late for the test drivers.
most="$(nproc)"
# The long ones first.
for group in baile stage room yard crew missions fares rain vecinos story barrio whole city driving models menu basics; do
	while [ "$(jobs -rp | wc -l)" -ge "$most" ]; do
		wait -n || true
	done
	# A fixed frame time makes the driving tests repeatable and faster than real time.
	# Each group has its own folder for saved games, so they do not disturb each other.
	mkdir -p "$logs/home_$group"
	XDG_DATA_HOME="$logs/home_$group" run_godot --fixed-fps 60 --script res://tests/run_tests.gd -- "$group" > "$logs/$group" 2>&1 &
done
wait || true
failed=0
for group in "${groups[@]}"; do
	echo "== $group"
	cat "$logs/$group"
	if ! grep -q '^ALL TESTS PASSED' "$logs/$group" || grep -q 'SCRIPT ERROR' "$logs/$group"; then
		echo "Group $group failed" >&2
		failed=1
	fi
done
[ "$failed" = 0 ] || die "the tests did not pass"
