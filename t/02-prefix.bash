#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p sub/.hidden_dir emptydir
touch a.txt b.txt .hidden sub/c.txt "file with spaces.txt"
ln -s a.txt link_a

echo "== prefix discovery =="
out=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
assert_contains "finds a.txt" "a.txt" "$out"
assert_contains "finds spaces" "file with spaces.txt" "$out"
assert_contains "finds symlink" "link_a" "$out"
assert_contains "finds dir" "sub" "$out"
assert_contains "finds hidden by default" ".hidden" "$out"

echo "== hidden policy =="
out=$(FZF_COMPLETE_SHOW_HIDDEN=0 _fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
assert_not_contains "hides .hidden" ".hidden" "$out"
out=$(FZF_COMPLETE_SHOW_HIDDEN=0 _fzf_complete_prefix "$WORKDIR" "." | _fzf_complete_sort)
assert_contains "prefix . shows hidden" ".hidden" "$out"

echo "$PASS $FAIL"
