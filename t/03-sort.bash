#!/usr/bin/env bash
# Filter: sorting, kind filter, malformed lines, field 2 and 3 kept unchanged.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p adir zdir
touch -d '2020-01-01' old.txt
touch -d '2030-01-01' new.txt
touch -d '2024-01-01' adir zdir

echo "== mtime newest first =="
t=$(scan FCB_DIRS_FIRST=0 -- ''); out=$(cut -f2 "$t/out" | sed "s|^$WORKDIR/||")
assert_eq "first newest" "new.txt" "$(printf '%s\n' "$out" | head -1)"
assert_eq "last oldest" "old.txt" "$(printf '%s\n' "$out" | tail -1)"
rm -rf "$t"

echo "== dirs first, then mtime =="
t=$(scan FCB_DIRS_FIRST=1 -- ''); out=$(cut -f2 "$t/out" | sed "s|^$WORKDIR/||")
assert_eq "first is a directory" "d" "$(cut -f3 "$t/out" | head -1 | awk '{print $3}')"
assert_contains "dirs precede files" "zdir" "$(printf '%s\n' "$out" | head -2)"
assert_eq "files after dirs, newest first" "new.txt" "$(printf '%s\n' "$out" | sed -n 3p)"
rm -rf "$t"

echo "== kind lens =="
t=$(scan FCB_KIND_FILTER=dirs -- ''); out=$(paths "$t")
assert_contains "dirs lens shows dir" "adir" "$out"
assert_not_contains "dirs lens hides file" "old.txt" "$out"
rm -rf "$t"
t=$(scan FCB_KIND_FILTER=files -- ''); out=$(paths "$t")
assert_contains "files lens shows file" "old.txt" "$out"
assert_not_contains "files lens hides dir" "adir" "$out"
rm -rf "$t"

echo "== field 2 and 3 unchanged, tabs in field 3 kept =="
tmp=$(mktemp -d)
printf '\t%s\t100 2 f\twith\ttabs\n' "$WORKDIR/old.txt" |
  env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_MODE=widget FCB_BIN="$ROOT/scripts" FCB_COLOR=0 \
  bash "$ROOT/plugins/fs/fcb-filter-fs" > "$tmp/out"
line=$(cat "$tmp/out")
assert_contains "path preserved" "$WORKDIR/old.txt" "$(printf '%s' "$line" | cut -f2)"
assert_eq "data with tabs preserved" $'100 2 f\twith\ttabs' "$(printf '%s' "$line" | cut -f3-)"
assert_contains "display has name" "old.txt" "$(printf '%s' "$line" | cut -f1)"
rm -rf "$tmp"

echo "== malformed line dropped with one warning =="
tmp=$(mktemp -d)
printf 'onefield\n\t%s\t100 2 f\n' "$WORKDIR/old.txt" |
  env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_MODE=widget FCB_BIN="$ROOT/scripts" FCB_COLOR=0 \
  bash "$ROOT/plugins/fs/fcb-filter-fs" > "$tmp/out" 2> "$tmp/err"
assert_eq "valid line kept" "1" "$(wc -l < "$tmp/out" | tr -d ' ')"
assert_eq "one warning" "1" "$(grep -c malformed "$tmp/err")"
rm -rf "$tmp"

echo "== empty input succeeds =="
rc=0
tmp=$(mktemp -d)
: | env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
  bash "$ROOT/plugins/fs/fcb-filter-fs" > "$tmp/out" || rc=$?
assert_eq "empty filter exit 0" "0" "$rc"
assert_eq "empty filter output" "" "$(cat "$tmp/out")"
rm -rf "$tmp"

echo "$PASS $FAIL"
