#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

touch a.txt "file with spaces.txt"

echo "== filter pipeline =="
out=$(_fzf_complete_prefix "$WORKDIR" "" \
  | FZF_COMPLETE_FILTER='grep -v spaces' _fzf_complete_apply_filter \
  | _fzf_complete_sort)
assert_not_contains "filter drops spaces file" "spaces" "$out"
assert_contains "filter keeps a.txt" "a.txt" "$out"

echo "$PASS $FAIL"
