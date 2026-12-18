#!/usr/bin/env bash
# Reload uses the shared builder: kind lens, navigation guard, state.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p sub
touch file.txt sub/nested.txt .hidden
SUBDIR=$(cd sub && pwd -P)
REL="$ROOT/scripts/fcb-reload"

echo "== kind lens cycles without rescanning =="
t=$(scan -- ''); export FZF_COMPLETE_TMP=$t
cp "$t/entries" "$t/entries.orig"
out=$(bash "$REL" kind)
assert_eq "kind -> dirs" "dirs" "$(grep '^KIND=' "$t/state" | cut -d= -f2)"
assert_eq "entries untouched" "same" "$(cmp -s "$t/entries.orig" "$t/entries" && echo same)"
assert_contains "display shows dir" "sub" "$out"
assert_not_contains "display hides file" "file.txt" "$out"
out=$(bash "$REL" kind)
assert_eq "kind -> files" "files" "$(grep '^KIND=' "$t/state" | cut -d= -f2)"
assert_contains "files lens shows file" "file.txt" "$out"
assert_not_contains "files lens hides dir" "sub/" "$out"
out=$(bash "$REL" kind)
assert_eq "kind -> all" "all" "$(grep '^KIND=' "$t/state" | cut -d= -f2)"
assert_eq "all rows returned" "$(wc -l < "$t/entries")" "$(printf '%s\n' "$out" | wc -l)"

echo "== navigation guard =="
out=$(bash "$REL" descend)
assert_eq "NAV=0 descend is ignore" "ignore" "$out"
out=$(bash "$REL" ascend)
assert_eq "NAV=0 ascend is ignore" "ignore" "$out"
bash "$REL" toggle-nav
assert_eq "toggle-nav -> 1" "1" "$(grep '^NAV=' "$t/state" | cut -d= -f2)"
idx=$(awk -F'\t' -v p="$SUBDIR" '$4 == p { print $5 }' "$t/entries")
printf '%s' "$idx" > "$t/sel"
out=$(bash "$REL" descend)
assert_contains "descend reloads" "reload(" "$out"
assert_contains "descend clears query" "clear-query" "$out"
assert_eq "descend sets ROOT" "ROOT=$(printf '%q' "$SUBDIR")" "$(grep '^ROOT=' "$t/state")"
out=$(bash "$REL" descend | head -1)
out=$(bash "$REL" ascend)
assert_contains "ascend reloads" "reload(" "$out"
assert_eq "ascend sets parent" "ROOT=$(printf '%q' "$WORKDIR")" "$(grep '^ROOT=' "$t/state")"

echo "== toggles persist state =="
bash "$REL" toggle-size inplace > "$t/out"
assert_eq "toggle-size inplace silent" "" "$(cat "$t/out")"
assert_eq "show size flipped" "1" "$(grep '^SHOW_SIZE=' "$t/state" | cut -d= -f2)"
bash "$REL" toggle-subdirs > /dev/null
assert_eq "subdirs on depth" "5" "$(grep '^DEPTH=' "$t/state" | cut -d= -f2)"
bash "$REL" toggle-hidden > /dev/null
assert_eq "hidden off" "0" "$(grep '^HIDDEN=' "$t/state" | cut -d= -f2)"
assert_not_contains "hidden pruned after toggle" ".hidden" "$(cut -f4 "$t/entries")"

echo "== filter set cycle =="
export FZF_COMPLETE_FILTER_SET_web='node_modules, dist'
export FZF_COMPLETE_FILTER_SET_py='*.pyc'
bash "$REL" toggle-sets > /dev/null
assert_contains "first set active" "SETS=py" "$(grep '^SETS=' "$t/state")"
bash "$REL" toggle-sets > /dev/null
assert_contains "second set active" "web" "$(grep '^SETS=' "$t/state")"
bash "$REL" toggle-sets > /dev/null
assert_eq "all sets active -> cleared" "SETS=''" "$(grep '^SETS=' "$t/state")"
unset FZF_COMPLETE_FILTER_SET_web FZF_COMPLETE_FILTER_SET_py

echo "== selection feedback helpers =="
printf '1\t10\tf\t/x/a\n2\t2048\td\t/x/b\n3\t1048576\tf\t/x/c\n' > "$t/entries"
printf 'mytitle' > "$t/prompt"
bash "$ROOT/scripts/fcb-sel-sync" 1 3
out=$(FZF_POS=2 FZF_MATCH_COUNT=3 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=2 bash "$ROOT/scripts/fcb-info")
assert_contains "title shown" "mytitle" "$out"
assert_contains "counts shown" "2/3 (3)" "$out"
assert_contains "selection count" "sel 2" "$out"
assert_contains "selection size" "1.0M" "$out"
out=$(FZF_POS=1 FZF_MATCH_COUNT=3 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=0 bash "$ROOT/scripts/fcb-info")
assert_not_contains "no sel segment when empty" "sel " "$out"
bash "$ROOT/scripts/fcb-sel-sync" '{+4}'
out=$(FZF_POS=1 FZF_MATCH_COUNT=3 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=1 bash "$ROOT/scripts/fcb-info")
assert_contains "oversized select-all -> unknown size" "sel 1 · ?" "$out"

unset FZF_COMPLETE_TMP
echo "$PASS $FAIL"
