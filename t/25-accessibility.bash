#!/usr/bin/env bash
# NO_COLOR, ASCII mode, high-contrast palette, and colorless previews.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p "$WORKDIR/sub"
printf 'hello\n' > "$WORKDIR/a.txt"
printf 'x\n' > "$WORKDIR/.hidden"

echo "== NO_COLOR filter =="
tmp=$(mktemp -d)
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=1 NO_COLOR=1 FCB_MODE=widget \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
assert_not_contains "NO_COLOR removes ANSI" $'\033[' "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=1 NO_COLOR=1 FCB_FORCE_COLOR=1 FCB_MODE=widget \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
if command -v lscolors >/dev/null 2>&1; then
    assert_contains "force color overrides NO_COLOR" $'\033[' "$out"
else
    echo "  SKIP  lscolors not installed"
fi
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=1 NO_COLOR='' FCB_MODE=widget \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
if command -v lscolors >/dev/null 2>&1; then
    assert_contains "empty NO_COLOR keeps color" $'\033[' "$out"
else
    echo "  SKIP  lscolors not installed"
fi
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=1 NO_COLOR=0 FCB_MODE=widget \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
assert_not_contains "NO_COLOR=0 disables color" $'\033[' "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=1 NO_COLOR=0 FCB_FORCE_COLOR=1 FCB_MODE=widget \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
if command -v lscolors >/dev/null 2>&1; then
    assert_contains "force color overrides NO_COLOR=0" $'\033[' "$out"
else
    echo "  SKIP  lscolors not installed"
fi

echo "== ASCII mode =="
mkdir -p "$tmp/fs"
printf '10\t/x/a\n' > "$tmp/fs/picks"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_ASCII=1 \
    FZF_POS=1 FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=4 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_contains "info uses ASCII separator" " | " "$out"
assert_not_contains "info has no middle dot" "·" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_ASCII=1 FCB_PATH_TILDE=0 \
    bash -c 'source "$FCB_BIN/lib/fcb-common.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-common.bash"; fcb_short_path "/a/very/long/path/name" 10')
assert_eq "ASCII short path width" "10" "${#out}"
assert_contains "ASCII short path uses dots" "..." "$out"

echo "== high contrast palette =="
out=$(env FCB_BIN="$ROOT/scripts" FCB_PALETTE=high-contrast FCB_COLOR=1 FCB_MODE=widget \
    bash -c 'source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash"; printf "%s|%s" "$FCB_PALETTE" "$FCB_STATUS_COLOR_DELETED"')
assert_contains "high contrast palette active" "high-contrast" "$out"
assert_contains "high contrast deleted color set" $'\033[1;91m' "$out"

echo "== colorless previews =="
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" NO_COLOR=1 FCB_PREVIEW_DIR='' \
    FCB_PREVIEW='--preview-window=right:50%:wrap' \
    bash "$ROOT/plugins/fs/fcb-preview" "" "$WORKDIR" "0 1 d")
assert_contains "directory preview uses ls -A -t -1" "a.txt" "$out"
assert_contains "directory preview shows hidden entries" ".hidden" "$out"
assert_not_contains "directory preview has no long listing" "total" "$out"
assert_not_contains "directory preview colorless" $'\033[' "$out"
if command -v tree >/dev/null 2>&1; then
    out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" NO_COLOR=1 \
        FCB_PREVIEW_DIR='tree -L 2 -a -C -- {}' \
        bash "$ROOT/plugins/fs/fcb-preview" "" "$WORKDIR/sub" "0 1 d")
    assert_not_contains "custom tree preview colorless" $'\033[' "$out"
else
    echo "  SKIP  tree not installed"
fi
if command -v bat >/dev/null 2>&1; then
    out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" NO_COLOR=1 \
        bash "$ROOT/plugins/fs/fcb-preview" "" "$WORKDIR/a.txt" "0 5 f")
    assert_contains "text preview shows content" "hello" "$out"
    assert_not_contains "text preview colorless" $'\033[' "$out"
else
    echo "  SKIP  bat not installed"
fi
rm -rf "$tmp"

echo "$PASS $FAIL"
