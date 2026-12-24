#!/usr/bin/env bash
# Display field, colour, preview and info helpers.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo hello > a.txt
mkdir -p sub
echo world > sub/b.txt

echo "== display field =="
t=$(scan FCB_COLOR=0 -- ''); out=$(cat "$t/out")
assert_contains "age shown" "s" "$(printf '%s\n' "$out" | head -1 | cut -f1)"
assert_contains "name shown" "a.txt" "$out"
assert_contains "dir has trailing slash" "sub/" "$out"
assert_not_contains "path not in display" "$WORKDIR" "$(cut -f1 "$t/out")"
assert_eq "3 fields" "3" "$(head -1 "$t/out" | awk -F'\t' '{print NF}')"
rm -rf "$t"

t=$(scan FCB_COLOR=0 FCB_SHOW_SIZE=1 -- ''); out=$(cat "$t/out")
assert_contains "size shown when on" "B " "$out"
rm -rf "$t"

t=$(scan FCB_COLOR=0 FCB_SHOW_FULL_PATH=1 -- ''); out=$(cat "$t/out")
assert_contains "full path shown" "$WORKDIR/a.txt" "$(cut -f1 "$t/out")"
rm -rf "$t"

echo "== colour off filter streams without temp files =="
tmp=$(mktemp -d); mkdir -p "$tmp/fs"
if (( EUID != 0 )); then
    chmod 500 "$tmp/fs"
    rc=0; out=$(printf '\t%s\t1 6 f\n' "$WORKDIR/a.txt" | \
        env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_MODE=widget \
        FCB_BIN="$ROOT/scripts" FCB_COLOR=0 FCB_SHOW_TITLE=0 \
        bash "$ROOT/plugins/fs/fcb-filter-fs" 2>/dev/null) || rc=$?
    assert_eq "colour off filter succeeds with read-only fs dir" "0" "$rc"
    assert_contains "colour off filter still prints name" "a.txt" "$out"
    chmod 700 "$tmp/fs"
else
    echo "  SKIP  running as root"
fi
rm -rf "$tmp"

echo "== colour goes to display field only =="
if command -v lscolors >/dev/null 2>&1; then
t=$(scan FCB_COLOR=1 LS_COLORS='di=01;34:*.txt=01;32' -- '')
assert_contains "display has ANSI" $'\033' "$(cat "$t/out")"
assert_not_contains "field 2 plain" $'\033' "$(cut -f2 "$t/out")"
assert_not_contains "field 3 plain" $'\033' "$(cut -f3 "$t/out")"
dir_line=$(awk -F'\t' -v p="$WORKDIR/sub" '$2 == p { print $1 }' "$t/out")
assert_contains "directory gets colour" $'\033[1;34m' "$dir_line"
assert_contains "directory keeps trailing slash after colour" "sub/" "$(printf '%s' "$dir_line" | sed $'s/\033\\[[0-9;]*m//g')"
rm -rf "$t"

echo "== colour after navigation =="
mkdir -p sub/child
t=$(mktemp -d)
env FCB_SESSION_DIR="$t" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=1 LS_COLORS='di=01;34:*.txt=01;32' \
    bash -c '"$FCB_BIN/../plugins/fs/fcb-list" >/dev/null; "$FCB_BIN/../plugins/fs/fcb-fs-state" set-root "$FCB_CWD/sub"; "$FCB_BIN/../plugins/fs/fcb-list"' > "$t/out"
dir_line=$(awk -F'\t' -v p="$WORKDIR/sub/child" '$2 == p { print $1 }' "$t/out")
assert_contains "dir colour after navigation" $'\033[1;34m' "$dir_line"
assert_contains "dir keeps trailing slash after navigation" "child/" "$(printf '%s' "$dir_line" | sed $'s/\033\\[[0-9;]*m//g')"
rm -rf "$t"
else
    echo "  SKIP  lscolors not installed"
fi

echo "== preview helper =="
out=$(env FCB_SESSION_DIR="$(mktemp -d)" FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-preview" "" "$WORKDIR/a.txt" "0 6 f")
assert_contains "preview shows file text" "hello" "$out"
printf '\211PNG\r\n\032\n' > image.png
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-preview" "" "$WORKDIR/image.png" "0 8 f" 2>&1)
assert_contains "binary preview shows file name" "image.png" "$out"
assert_not_contains "binary preview has no brace error" "cannot open" "$out"
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-preview" "" "/no/such/file" "" 2>&1); rc=$?
assert_eq "missing path exit 0" "0" "$rc"
assert_eq "missing path prints nothing" "" "$out"
rc=0
env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-preview" "" >/dev/null 2>&1 || rc=$?
assert_eq "preview too few args exit 2" "2" "$rc"

echo "== info helper =="
tmp=$(mktemp -d); mkdir -p "$tmp/fs" "$tmp/bm"
printf 'work  ' > "$tmp/fs/title"
printf '10\t/x/a\n2048\t/x/b\n' > "$tmp/fs/picks"
printf 'removed: /x/a' > "$tmp/bm/status"
out=$(env FCB_SESSION_DIR="$tmp" FCB_SHOW_TITLE=1 FZF_POS=2 FZF_MATCH_COUNT=5 FZF_TOTAL_COUNT=9 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_contains "title shown" "work" "$out"
assert_contains "fs label shown before path" "fs: work" "$out"
assert_contains "counts shown" "2/5 (9)" "$out"
assert_contains "picked count" "picked 2" "$out"
assert_contains "picked size" "2.0K" "$out"
assert_contains "bookmark status" "removed: /x/a" "$out"
printf '%s' '/a/very/long/current/directory/path/that/needs/shortening' > "$tmp/fs/title"
out=$(env FCB_SESSION_DIR="$tmp" FCB_SHOW_TITLE=1 FZF_COLUMNS=80 \
    FCB_PREVIEW='--preview-window=right:50%:wrap' \
    FZF_POS=2 FZF_MATCH_COUNT=5 FZF_TOTAL_COUNT=9 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_contains "long title keeps picked size visible" "picked 2 · 2.0K" "$out"
assert_not_contains "bookmark status cleared after first info" "removed:" "$out"
(( ${#out} <= 40 )) && { echo "  PASS  info line fits left pane"; PASS=$((PASS+1)); } ||
    { echo "  FAIL  info line is ${#out} columns"; FAIL=$((FAIL+1)); }
out=$(env FCB_SESSION_DIR="$(mktemp -d)" FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 bash "$ROOT/plugins/fs/fcb-info")
assert_not_contains "no picked when empty" "picked" "$out"
assert_contains "missing files tolerated counts" "1/1 (1)" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_SHOW_TITLE=1 FCB_PLUGIN=git FZF_POS=2 FZF_MATCH_COUNT=5 FZF_TOTAL_COUNT=9 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_contains "git info has git label" "git: " "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_SHOW_TITLE=1 FCB_PLUGIN=fd FZF_POS=2 FZF_MATCH_COUNT=5 FZF_TOTAL_COUNT=9 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_contains "fd info has fd label" "fd: " "$out"
rm -rf "$tmp"

echo "$PASS $FAIL"
