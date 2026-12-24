#!/usr/bin/env bash
# Preview zoom key helper, state, bindings, and info marker.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

tmp=$(mktemp -d)
run_zoom() {
    env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" \
        FCB_PREVIEW='--preview-window=right:50%:wrap' \
        FCB_PREVIEW_COMMAND='--preview true' "$@" \
        bash "$ROOT/plugins/fs/fcb-preview-zoom" toggle
}

echo "== toggle zoom =="
out=$(run_zoom)
assert_eq "zoom action" "change-preview-window(right:85%:wrap)" "$out"
assert_eq "state is zoom" "zoom" "$(cat "$tmp/fs/preview-zoom")"
out=$(run_zoom)
assert_eq "normal action" "change-preview-window(right:50%:wrap)" "$out"
assert_eq "state is normal" "normal" "$(cat "$tmp/fs/preview-zoom")"
out=$(run_zoom FCB_PREVIEW_ZOOM_WINDOW='bottom:80%:wrap')
assert_eq "custom zoom window" "change-preview-window(bottom:80%:wrap)" "$out"
out=$(run_zoom)
assert_eq "back to normal spec" "change-preview-window(right:50%:wrap)" "$out"

echo "== preview disabled =="
rm -f "$tmp/fs/preview-zoom"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PREVIEW='' FCB_PREVIEW_COMMAND='' \
    bash "$ROOT/plugins/fs/fcb-preview-zoom" toggle)
assert_eq "disabled prints ignore" "ignore" "$out"
[[ ! -e $tmp/fs/preview-zoom ]] && { echo "  PASS  disabled does not write state"; PASS=$((PASS+1)); } ||
    { echo "  FAIL  disabled wrote state"; FAIL=$((FAIL+1)); }

echo "== bindings =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_contains "zoom binding present" "alt-Z" "$out"
assert_contains "zoom binding helper" "fcb-preview-zoom" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TOGGLE_PREVIEW_ZOOM='' bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_not_contains "zoom binding disabled" "fcb-preview-zoom" "$out"

echo "== info marker =="
mkdir -p "$tmp/fs"
printf 'zoom\n' > "$tmp/fs/preview-zoom"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_contains "info shows zoom" "zoom" "$out"
printf 'normal\n' > "$tmp/fs/preview-zoom"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 \
    bash "$ROOT/plugins/fs/fcb-info")
assert_not_contains "info hides zoom when normal" "zoom" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
