#!/usr/bin/env bash
# Sort: mtime newest first; dirs-first uses the kind column directly.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p adir zdir
touch -d '2020-01-01' old.txt
touch -d '2030-01-01' new.txt
touch -d '2024-01-01' adir zdir

echo "== mtime newest first =="
t=$(scan FZF_COMPLETE_DIRS_FIRST=0 -- ''); out=$(cut -f4 "$t/entries" | sed "s|^$WORKDIR/||")
assert_eq "first newest" "new.txt" "$(printf '%s\n' "$out" | head -1)"
assert_eq "last oldest" "old.txt" "$(printf '%s\n' "$out" | tail -1)"
rm -rf "$t"

echo "== dirs first, then mtime =="
t=$(scan FZF_COMPLETE_DIRS_FIRST=1 -- '')
out=$(cut -f4 "$t/entries" | sed "s|^$WORKDIR/||")
assert_eq "first is a directory" "d" "$(head -1 "$t/entries" | cut -f3)"
assert_contains "dirs precede files" "zdir" "$(printf '%s\n' "$out" | head -2)"
assert_eq "files after dirs, newest first" "new.txt" "$(printf '%s\n' "$out" | sed -n 3p)"
rm -rf "$t"

echo "$PASS $FAIL"
