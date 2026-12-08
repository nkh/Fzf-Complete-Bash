#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

FCS="$ROOT/scripts/fcs"

echo "== fcs presets =="
# shellcheck source=/dev/null
S=0 source "$FCS"
assert_eq "S=0 height" "12" "$FZF_COMPLETE_HEIGHT"
assert_eq "S=0 size" "0" "$FZF_COMPLETE_SHOW_SIZE"

S=1 source "$FCS"
assert_eq "S=1 size" "1" "$FZF_COMPLETE_SHOW_SIZE"
assert_eq "S=1 dirs" "1" "$FZF_COMPLETE_DIRS_FIRST"

S=all source "$FCS"
assert_eq "S=all preview" "1" "$FZF_COMPLETE_PREVIEW"
assert_eq "S=all nav" "1" "$FZF_COMPLETE_NAVIGATION"
assert_eq "S=all descend" "right" "$FZF_COMPLETE_BIND_DESCEND"

S=0 source "$FCS"
assert_eq "reset size" "0" "$FZF_COMPLETE_SHOW_SIZE"

echo "$PASS $FAIL"
