#!/usr/bin/env bash
# Word expansion and split algorithm in the shared library.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT
source "$ROOT/scripts/lib/fcb-common.bash"
source "$ROOT/plugins/fs/fcb-fs-defaults.bash"
source "$ROOT/plugins/fs/fcb-fs-common.bash"

echo "== expand word =="
assert_eq "tilde" "$HOME/docs" "$(fcb_expand_word '~/docs')"
export NDO="$WORKDIR/sub"
mkdir -p "$WORKDIR/sub"
assert_eq "var" "$WORKDIR/sub/*.md" "$(fcb_expand_word '$NDO/*.md')"
assert_eq "reject cmdsubst" '$(whoami)/x' "$(fcb_expand_word '$(whoami)/x')"
assert_eq "reject backtick" '`id`/x' "$(fcb_expand_word '`id`/x')"
assert_eq "literal dollar kept" 'a$b/c' "$(fcb_expand_word 'a$b/c')"

echo "== split word =="
mkdir -p "$WORKDIR/sub/deep"
fcb_split_word '' "$WORKDIR"
assert_eq "empty word root is cwd" "$WORKDIR" "$FCB_ROOT"
assert_eq "empty word empty prefix" "" "$FCB_PREFIX"
assert_eq "empty word has no glob" "0" "$FCB_DIR_GLOB"
fcb_split_word 'sub/de' "$WORKDIR"
assert_eq "relative dir root" "$WORKDIR/sub" "$FCB_ROOT"
assert_eq "relative prefix" "de" "$FCB_PREFIX"
fcb_split_word '/tmp/fi' "$WORKDIR"
assert_eq "absolute dir root" "/tmp" "$FCB_ROOT"
assert_eq "absolute prefix" "fi" "$FCB_PREFIX"
fcb_split_word '~/' "$WORKDIR"
assert_eq "tilde slash root is HOME" "$HOME" "$FCB_ROOT"
assert_eq "tilde slash prefix empty" "" "$FCB_PREFIX"
fcb_split_word '~' "$WORKDIR"
assert_eq "tilde alone splits at last slash" "$(dirname "$HOME")" "$FCB_ROOT"
assert_eq "tilde alone prefix is home name" "$(basename "$HOME")" "$FCB_PREFIX"
fcb_split_word "$WORKDIR/su*/de" "$WORKDIR"
assert_eq "glob dir expands" "$WORKDIR/sub" "$FCB_ROOT"
assert_eq "glob dir flag" "1" "$FCB_DIR_GLOB"
assert_eq "glob dir prefix" "de" "$FCB_PREFIX"
fcb_split_word 'nomatch*/x' "$WORKDIR"
assert_eq "glob dir no match has no roots" "0" "${#FCB_ROOTS[@]}"

echo "== short path =="
p=/a/very/long/path/to/a/deep/directory/name
out=$(FCB_PATH_WIDTH=20 fcb_short_path "$p")
assert_eq "title truncation split" "${p:0:4}…${p: -15}" "$out"
assert_eq "title truncated length" "20" "${#out}"
out=$(FCB_PATH_WIDTH=50 fcb_short_path "$p")
assert_eq "short path unchanged" "$p" "$out"
out=$(FZF_COLUMNS=120 FCB_PATH_WIDTH=auto FCB_PATH_MARGIN=0 fcb_short_path "$p")
assert_eq "auto width uses terminal width" "$p" "$out"
out=$(FCB_PATH_WIDTH=20 fcb_short_path "$HOME")
assert_eq "home shown as tilde" "~" "$out"

echo "$PASS $FAIL"
