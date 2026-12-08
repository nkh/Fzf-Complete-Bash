#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p sub emptydir
touch a.txt z.txt

echo "== dirs first =="
export FZF_COMPLETE_DIRS_FIRST=1
out=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
unset FZF_COMPLETE_DIRS_FIRST
first_kind=$(printf '%s\n' "$out" | head -1 | cut -f3)
assert_eq "first is directory" "d" "$first_kind"

echo "$PASS $FAIL"
