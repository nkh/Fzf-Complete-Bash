#!/usr/bin/env bash
# Session directory history and its picker.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p a b
A=$(cd a && pwd -P)
B=$(cd b && pwd -P)
W=$(cd "$WORKDIR" && pwd -P)
DEF="$ROOT/plugins/fs"
export FCB_BIN="$ROOT/scripts"
export FCB_SOURCE="$DEF/fcb-source-fs" FCB_FILTER="$DEF/fcb-filter-fs"
bt=$(mktemp -d)
export FCB_SESSION_DIR=$bt FCB_CWD=$WORKDIR FCB_WORD='' FCB_MODE=widget FCB_LINE='' FCB_POINT=0

echo "== history is recorded per session =="
bash "$DEF/fcb-list" >/dev/null
assert_eq "initial directory in history" "$W" "$(cat "$bt/fs/history")"
bash "$DEF/fcb-fs-state" set-root "$A"
bash "$DEF/fcb-fs-state" set-root "$B"
assert_eq "history newest first" "$(printf '%s\n%s\n%s' "$B" "$A" "$W")" "$(cat "$bt/fs/history")"
bash "$DEF/fcb-fs-state" set-root "$A" >/dev/null
assert_eq "history records repeated visits" "$(printf '%s\n%s\n%s\n%s' "$A" "$B" "$A" "$W")" "$(cat "$bt/fs/history")"

echo "== history pick and jump =="
fake=$HOME/fakebin; mkdir -p "$fake"
cat > "$fake/fzf" <<EOF
#!/usr/bin/env bash
cat > "$HOME/history-stdin"
printf '%s\n' "$B"
EOF
chmod +x "$fake/fzf"
PATH="$fake:$PATH" bash "$DEF/fcb-history" pick
assert_contains "picker lists history" "$A" "$(cat "$HOME/history-stdin")"
assert_eq "picker saves choice" "$B" "$(cat "$bt/fs/history-pick")"

mkdir -p "$bt/bm"; printf 'mode=bookmarks\n' > "$bt/bm/state"
out=$(bash "$DEF/fcb-history" check)
assert_contains "jump reloads list" "fcb-list" "$out"
assert_contains "jump clears query" "clear-query+first" "$out"
assert_contains "jump sets root" "root=$B" "$(grep '^root=' "$bt/fs/state")"
assert_contains "jump leaves bookmark mode" "mode=files" "$(grep '^mode=' "$bt/bm/state")"
assert_eq "jump removes pick file" "no" "$([[ -e $bt/fs/history-pick ]] && echo yes || echo no)"
assert_eq "jump moves dir to history top" "$B" "$(head -n 1 "$bt/fs/history")"

out=$(bash "$DEF/fcb-history" check)
assert_eq "empty check ignores" "ignore" "$out"
printf 'not-a-dir' > "$bt/fs/history-pick"
out=$(bash "$DEF/fcb-history" check)
assert_eq "bad choice ignores" "ignore" "$out"
out=$(bash "$DEF/fcb-history" bogus)
assert_eq "unknown action ignores" "ignore" "$out"

echo "== binding =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$DEF/fcb-bindings-fs")
assert_contains "history binding emitted" $'alt-h\texecute(' "$out"
assert_contains "history binding calls helper" "fcb-history" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_HISTORY='' bash "$DEF/fcb-bindings-fs")
assert_not_contains "history binding can be disabled" "fcb-history" "$out"

unset FCB_SESSION_DIR FCB_CWD FCB_WORD FCB_MODE FCB_BIN FCB_SOURCE FCB_FILTER
rm -rf "$bt"
echo "$PASS $FAIL"
