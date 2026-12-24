#!/usr/bin/env bash
# View state helper, reload list, navigation transform.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p sub
touch file.txt sub/nested.txt .hidden
SUBDIR=$(cd sub && pwd -P)
DEF="$ROOT/plugins/fs"
export FCB_BIN="$ROOT/scripts"
export FCB_SOURCE="$DEF/fcb-source-fs" FCB_FILTER="$DEF/fcb-filter-fs"

# initialise state through fcb-list
tmp=$(mktemp -d)
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_MODE=widget FCB_BIN="$ROOT/scripts" bash "$DEF/fcb-list")
assert_contains "list prints records" $'\t' "$out"
assert_contains "list includes file" "file.txt" "$out"
[[ -f $tmp/fs/state ]] && { echo "  PASS  state file created"; PASS=$((PASS+1)); } || { echo "  FAIL  state missing"; FAIL=$((FAIL+1)); }
assert_contains "title written" "$WORKDIR" "$(cat "$tmp/fs/title")"
export FCB_SESSION_DIR=$tmp FCB_CWD=$WORKDIR FCB_WORD='' FCB_MODE=widget FCB_BIN="$ROOT/scripts"

echo "== fs-state toggles =="
bash "$DEF/fcb-fs-state" toggle hidden
assert_contains "hidden off" "hidden=0" "$(grep '^hidden=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" toggle subdirs
assert_contains "subdirs on" "subdirs=1" "$(grep '^subdirs=' "$tmp/fs/state")"
assert_contains "subdirs depth" "depth=5" "$(grep '^depth=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" toggle subdirs
assert_contains "subdirs off" "subdirs=0" "$(grep '^subdirs=' "$tmp/fs/state")"
assert_contains "max depth" "depth=1" "$(grep '^depth=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" toggle size
assert_contains "size on" "size=1" "$(grep '^size=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" toggle nav
assert_contains "nav off" "nav=0" "$(grep '^nav=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" kind-cycle
assert_contains "kind dirs" "kind=dirs" "$(grep '^kind=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" kind-cycle
assert_contains "kind files" "kind=files" "$(grep '^kind=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" kind-cycle
assert_contains "kind all" "kind=all" "$(grep '^kind=' "$tmp/fs/state")"
FCB_FILTER_SET_web='node_modules' FCB_FILTER_SET_py='*.pyc' bash "$DEF/fcb-fs-state" toggle sets
assert_contains "first set active" "sets=py" "$(grep '^sets=' "$tmp/fs/state")"
FCB_FILTER_SET_web='node_modules' FCB_FILTER_SET_py='*.pyc' bash "$DEF/fcb-fs-state" toggle sets
sets_line=$(grep '^sets=' "$tmp/fs/state")
assert_contains "second set py active" "py" "$sets_line"
assert_contains "second set web active" "web" "$sets_line"
FCB_FILTER_SET_web='node_modules' FCB_FILTER_SET_py='*.pyc' bash "$DEF/fcb-fs-state" toggle sets
assert_contains "sets cleared" "sets=''" "$(grep '^sets=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" set-root "$SUBDIR"
assert_contains "set-root resolves" "root=$SUBDIR" "$(grep '^root=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" set-prefix 'ne'
assert_contains "set-prefix" "prefix=ne" "$(grep '^prefix=' "$tmp/fs/state")"
bash "$DEF/fcb-fs-state" set-kind files
assert_contains "set-kind" "kind=files" "$(grep '^kind=' "$tmp/fs/state")"
out=$(bash "$DEF/fcb-fs-state" bogus); rc=$?
assert_eq "unknown action exit 0" "0" "$rc"
assert_eq "unknown action silent" "" "$out"
rc=0; bash "$DEF/fcb-fs-state" >/dev/null 2>&1 || rc=$?
assert_eq "missing action exit 2" "2" "$rc"

echo "== reload list reflects state =="
bash "$DEF/fcb-fs-state" set-root "$WORKDIR" >/dev/null
bash "$DEF/fcb-fs-state" set-prefix '' >/dev/null
out=$(bash "$DEF/fcb-list")
assert_contains "reload lists root" "file.txt" "$out"
assert_not_contains "hidden pruned in reload" ".hidden" "$out"

echo "== navigation transform =="
# nav is off from the toggle above
out=$(bash "$DEF/fcb-reload" descend "$SUBDIR")
assert_eq "nav off descend is ignore" "ignore" "$out"
out=$(bash "$DEF/fcb-reload" ascend)
assert_eq "nav off ascend is ignore" "ignore" "$out"
bash "$DEF/fcb-fs-state" toggle nav
out=$(bash "$DEF/fcb-reload" descend "$WORKDIR/file.txt")
assert_eq "descend non-dir is ignore" "ignore" "$out"
out=$(bash "$DEF/fcb-reload" descend "$SUBDIR")
assert_contains "descend reloads list" "reload(" "$out"
assert_contains "descend helper path" "fs/fcb-list" "$out"
assert_contains "descend clears query" "clear-query+first" "$out"
assert_contains "descend sets root" "root=$SUBDIR" "$(grep '^root=' "$tmp/fs/state")"
assert_contains "descend clears prefix" "prefix=''" "$(grep '^prefix=' "$tmp/fs/state")"
out=$(bash "$DEF/fcb-list")
assert_contains "after descend nested file listed" "nested.txt" "$out"
out=$(bash "$DEF/fcb-reload" ascend)
assert_contains "ascend reloads" "reload(" "$out"
assert_contains "ascend sets parent" "root=$WORKDIR" "$(grep '^root=' "$tmp/fs/state")"
out=$(bash "$DEF/fcb-reload" bogus)
assert_eq "unknown action is ignore" "ignore" "$out"

unset FCB_SESSION_DIR FCB_CWD FCB_WORD FCB_MODE FCB_BIN FCB_SOURCE FCB_FILTER
rm -rf "$tmp"
echo "$PASS $FAIL"
