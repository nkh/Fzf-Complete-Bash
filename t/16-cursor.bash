#!/usr/bin/env bash
# Cursor memory for navigation and the load event binding.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

DEF="$ROOT/plugins/fs"
export FCB_BIN="$ROOT/scripts"
export FCB_SOURCE="$DEF/fcb-source-fs" FCB_FILTER="$DEF/fcb-filter-fs"

mkdir -p child/deep
touch alpha.txt child/nested.txt child/deep/leaf.txt
CHILD=$(cd child && pwd -P)
DEEP="$CHILD/nested.txt"

tmp=$(mktemp -d)
export FCB_SESSION_DIR=$tmp FCB_CWD=$WORKDIR FCB_WORD='' FCB_MODE=widget

# Start with the parent directory state and list.
bash "$DEF/fcb-list" >/dev/null
assert_contains "state starts at workdir" "root=$WORKDIR" "$(cat "$tmp/fs/state")"

echo "== cursor save and update =="
bash "$DEF/fcb-cursor" save "$WORKDIR" "$WORKDIR/alpha.txt"
assert_contains "cursor saved" "$WORKDIR	$WORKDIR/alpha.txt" "$(cat "$tmp/fs/cursor")"
bash "$DEF/fcb-cursor" save "$WORKDIR" "$CHILD"
assert_eq "cursor replaces old entry" "1" "$(wc -l < "$tmp/fs/cursor" | tr -d ' ')"
assert_contains "cursor updated" "$WORKDIR	$CHILD" "$(cat "$tmp/fs/cursor")"

echo "== descend remembers parent entry and loads child =="
out=$(bash "$DEF/fcb-reload" descend "$CHILD")
assert_contains "descend reload action" "reload(" "$out"
assert_contains "descend clears query" "clear-query+first" "$out"
assert_contains "descend root changed" "root=$CHILD" "$(cat "$tmp/fs/state")"
assert_contains "cursor remembers child in parent" "$WORKDIR	$CHILD" "$(cat "$tmp/fs/cursor")"
[[ -f $tmp/fs/cursor-target ]] && { echo "  PASS  descend writes target"; PASS=$((PASS+1)); } || { echo "  FAIL  no target after descend"; FAIL=$((FAIL+1)); }

# First visit: no remembered entry yet, so target is empty and load picks first.
out=$(bash "$DEF/fcb-cursor" load)
assert_eq "first visit falls back to first" "first" "$out"
out=$(bash "$DEF/fcb-cursor" load)
assert_eq "load consumes target once" "ignore" "$out"

bash "$DEF/fcb-list" >/dev/null

echo "== ascend remembers focused entry =="
out=$(bash "$DEF/fcb-reload" ascend "$DEEP")
assert_contains "ascend root parent" "root=$WORKDIR" "$(cat "$tmp/fs/state")"
assert_contains "ascend remembers focused file" "$CHILD	$DEEP" "$(cat "$tmp/fs/cursor")"
assert_eq "ascend target is child dir" "$CHILD" "$(cat "$tmp/fs/cursor-target")"

bash "$DEF/fcb-list" >/dev/null
out=$(bash "$DEF/fcb-cursor" load)
assert_contains "ascend moves cursor to child" "pos(" "$out"
index=${out#pos(}; index=${index%)}
line=$(sed -n "${index}p" "$tmp/list" | cut -f2)
assert_eq "ascend cursor target matches child dir" "$CHILD" "$line"

echo "== ascend at repository root =="
mkdir -p "$WORKDIR/.git"
out=$(bash "$DEF/fcb-reload" ascend "$CHILD/nested.txt")
assert_contains "fs ascend works at repo root" "reload(" "$out"
parent=$(cd "$WORKDIR/.." && pwd -P)
assert_contains "fs ascend moves above repo root" "root=$parent" "$(cat "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" set-root "$WORKDIR" >/dev/null
out=$(env FCB_PLUGIN=git bash "$DEF/fcb-reload" ascend "$CHILD/nested.txt")
assert_eq "git ascend blocked at repo root" "ignore" "$out"
assert_contains "git root stays at repo root" "root=$WORKDIR" "$(cat "$tmp/fs/state")"
rmdir "$WORKDIR/.git"

echo "== descend restores last focused entry =="
bash "$DEF/fcb-reload" descend "$CHILD" >/dev/null
assert_eq "descend target is remembered file" "$DEEP" "$(cat "$tmp/fs/cursor-target")"
bash "$DEF/fcb-list" >/dev/null
out=$(bash "$DEF/fcb-cursor" load)
assert_contains "descend moves cursor to remembered file" "pos(" "$out"
index=${out#pos(}; index=${index%)}
line=$(sed -n "${index}p" "$tmp/list" | cut -f2)
assert_eq "descend cursor target matches file" "$DEEP" "$line"

echo "== missing target falls back to first =="
printf '%s' "$CHILD/nope.txt" > "$tmp/fs/cursor-target"
out=$(bash "$DEF/fcb-cursor" load)
assert_eq "missing path fallback" "first" "$out"
printf '%s' "" > "$tmp/fs/cursor-target"
out=$(bash "$DEF/fcb-cursor" load)
assert_eq "empty target fallback" "first" "$out"
[[ ! -e $tmp/fs/cursor-target ]] && { echo "  PASS  target consumed"; PASS=$((PASS+1)); } || { echo "  FAIL  target left behind"; FAIL=$((FAIL+1)); }

echo "== tab in entry is rejected =="
before=$(cat "$tmp/fs/cursor")
bash "$DEF/fcb-cursor" save "$WORKDIR" "$WORKDIR/bad"$'\t'"name"
assert_eq "tab entry ignored" "$before" "$(cat "$tmp/fs/cursor")"

echo "== bindings emit load event and ascend passes focus =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$DEF/fcb-bindings-fs")
assert_contains "load event binding emitted" $'load\ttransform(' "$out"
assert_contains "load event uses cursor helper" "fcb-cursor' load" "$out"
assert_contains "ascend passes focused path" "fcb-reload' ascend {2}" "$out"

unset FCB_SESSION_DIR FCB_CWD FCB_WORD FCB_MODE FCB_BIN FCB_SOURCE FCB_FILTER
rm -rf "$tmp"
echo "$PASS $FAIL"
