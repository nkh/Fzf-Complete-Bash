#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

touch a.txt b.txt "file with spaces.txt" sub.txt
mkdir -p sub
touch sub/c.txt

echo "== glob =="
out=$(_fzf_complete_glob "$WORKDIR/*.txt" | _fzf_complete_sort)
assert_contains "glob txt" "a.txt" "$out"
assert_contains "glob spaces" "file with spaces.txt" "$out"
assert_not_contains "glob no nested" "c.txt" "$out"

echo "$PASS $FAIL"
