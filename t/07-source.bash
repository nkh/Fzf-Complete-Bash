#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo "== custom source =="
export FZF_COMPLETE_SOURCE="printf '1000\t10\tf\tcustom_only_file\n'"
out=$(eval "$FZF_COMPLETE_SOURCE")
assert_contains "custom source" "custom_only_file" "$out"
unset FZF_COMPLETE_SOURCE

echo "== agefmt =="
age=$(printf '%s\n' "$(date +%s)" | _fzf_complete_agefmt | tr -d ' ')
assert_eq "age ~0s" "0s" "$age"

echo "$PASS $FAIL"
