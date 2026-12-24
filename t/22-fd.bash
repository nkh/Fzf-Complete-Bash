#!/usr/bin/env bash
# fd plugin: entry config, alphabetical sorting, dirs first, listing and limits.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

command -v fd >/dev/null 2>&1 || command -v fdfind >/dev/null 2>&1 ||
    { echo "  SKIP  fd not installed"; echo "0 0"; exit 0; }

mkdir -p "$WORKDIR/adir" "$WORKDIR/zdir" "$WORKDIR/sub"
printf 'a\n' > "$WORKDIR/b.txt"
printf 'a\n' > "$WORKDIR/A.txt"
printf 'a\n' > "$WORKDIR/sub/nested.txt"

echo "== entry config =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=fd \
      bash -c 'source "$1"; printf "%s|%s|%s|%s" "$FCB_SOURCE" "$FCB_FILTER" "$FCB_FD_DIR" "$FCB_SORT_MODE"' _ "$SCRIPT")
assert_contains "fd entry sets source" "plugins/fd/fcb-fd-source" "$out"
assert_contains "fd entry sets filter" "plugins/fd/fcb-fd-filter" "$out"
assert_contains "fd entry sets dir" "plugins/fd" "$out"
assert_contains "fd sort mode is alpha" "alpha" "$out"

run_fd() {
    local tmp; tmp=$(mktemp -d)
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        FCB_COLOR=0 FCB_MODE=widget "$@" bash -c '
        bash "$FCB_BIN/../plugins/fd/fcb-fd-source" | bash "$FCB_BIN/../plugins/fd/fcb-fd-filter"'
    rm -rf "$tmp"
}

echo "== alphabetical listing, dirs first =="
out=$(run_fd)
assert_contains "fd lists file" "A.txt" "$out"
assert_eq "dirs first" "d" "$(printf '%s\n' "$out" | head -1 | cut -f3 | awk '{print $3}')"
assert_eq "alphabetical files" "$(printf 'A.txt\nb.txt')" "$(printf '%s\n' "$out" | cut -f2 | xargs -n1 basename | grep -vE '^(adir|zdir|sub)$')"
first_file=$(printf '%s\n' "$out" | cut -f1 | grep -v '/$' | head -1)
assert_contains "first file is A.txt" "A.txt" "$first_file"

echo "== typed directory word =="
out=$(run_fd FCB_WORD='sub')
assert_contains "directory word searches in it" "sub/nested.txt" "$out"
assert_not_contains "directory word hides top level" "A.txt" "$out"
out=$(run_fd FCB_WORD="$WORKDIR/sub")
assert_contains "absolute directory word searches in it" "sub/nested.txt" "$out"
assert_not_contains "absolute directory word hides top level" "A.txt" "$out"

echo "== dirs first off =="
out=$(run_fd FCB_DIRS_FIRST=0)
first=$(printf '%s\n' "$out" | head -1 | cut -f2 | xargs -n1 basename)
assert_eq "first entry is A.txt when dirs first is off" "A.txt" "$first"

echo "== depth and hidden =="
out=$(run_fd FCB_SCAN_SUBDIRS=1)
assert_contains "deep scan finds nested file" "nested.txt" "$out"
printf 'x\n' > "$WORKDIR/.secret"
out=$(run_fd FCB_SHOW_HIDDEN=0)
assert_not_contains "hidden file skipped" ".secret" "$out"
out=$(run_fd FCB_SHOW_HIDDEN=1)
assert_contains "hidden file listed when on" ".secret" "$out"

echo "== prefix and types =="
out=$(run_fd FCB_WORD='' 2>/dev/null)
tmp=$(mktemp -d)
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='A' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 FCB_MODE=widget bash -c 'bash "$FCB_BIN/../plugins/fd/fcb-fd-source" | bash "$FCB_BIN/../plugins/fd/fcb-fd-filter"')
assert_contains "prefix lists A.txt" "A.txt" "$out"
assert_not_contains "prefix skips b.txt" "b.txt" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 FCB_MODE=widget FCB_FIND_TYPE=d bash -c 'bash "$FCB_BIN/../plugins/fd/fcb-fd-source" | bash "$FCB_BIN/../plugins/fd/fcb-fd-filter"')
assert_contains "type d lists directory" "adir/" "$out"
assert_not_contains "type d hides file" "A.txt" "$out"
rm -rf "$tmp"

echo "$PASS $FAIL"
