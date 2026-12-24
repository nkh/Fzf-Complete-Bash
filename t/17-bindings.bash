#!/usr/bin/env bash
# Top/bottom empty bindings and leader multi-key bindings.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

DEF="$ROOT/plugins/fs"
export FCB_BIN="$ROOT/scripts"

echo "== top and bottom bindings can be disabled =="
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TOP='' FCB_BIND_BOTTOM='' bash "$DEF/fcb-bindings-fs")
assert_not_contains "empty top disabled" "alt-t" "$out"
assert_not_contains "empty bottom disabled" "alt-b" "$out"
assert_contains "other bindings remain" "toggle-preview" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TOP='' bash "$DEF/fcb-bindings-fs")
assert_not_contains "only top disabled" "alt-t" "$out"
assert_contains "bottom remains" "alt-b" "$out"

echo "== fcb-keys emit =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$DEF/fcb-keys" emit)
assert_eq "leader disabled by default" "" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_LEADER=alt-g FCB_LEADER_BINDINGS='t=top; b=bottom' \
    bash "$DEF/fcb-keys" emit)
assert_contains "leader key emitted" $'alt-g\texecute-silent(' "$out"
assert_contains "leader saves query" "start {q}" "$out"
assert_contains "leader disables search" "disable-search" "$out"
assert_contains "leader sets prompt" "change-prompt(Leader> )" "$out"
assert_contains "change event emitted" $'change\ttransform(' "$out"
assert_contains "enter override emitted" $'enter\ttransform(' "$out"
assert_contains "esc override emitted" $'esc\ttransform(' "$out"
assert_contains "leader label" "leader" "$out"

echo "== bindings hook includes leader lines =="
out=$(env FCB_BIN="$ROOT/scripts" FCB_LEADER=alt-g FCB_LEADER_BINDINGS='t=top' \
    bash "$DEF/fcb-bindings-fs")
assert_contains "hook emits leader key" "alt-g" "$out"
assert_contains "hook emits change event" $'change\ttransform(' "$out"
assert_contains "hook emits esc override" $'esc\ttransform(' "$out"

tmp=$(mktemp -d)
keys_env=(FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR"
    FCB_WORD='' FCB_LEADER=alt-g
    FCB_LEADER_BINDINGS='t=top; b=bottom; g=plugin git; s=source git; gg=bottom; h=preview'
    FCB_BINDINGS="$DEF/fcb-bindings-fs")

echo "== start, run, restore query =="
env "${keys_env[@]}" bash "$DEF/fcb-keys" start 'a)b'
assert_eq "active flag written" "1" "$(cat "$tmp/keys/active")"
assert_eq "query saved" "a)b" "$(cat "$tmp/keys/query")"
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" change 't')
assert_contains "restores search" "enable-search" "$out"
assert_contains "restores prompt" "change-prompt(> )" "$out"
assert_contains "restores query with safe delimiter" "change-query~a)b~" "$out"
assert_contains "top resolves to first" "+first" "$out"
[[ ! -f $tmp/keys/active ]] && { echo "  PASS  active cleared"; PASS=$((PASS+1)); } || { echo "  FAIL  active left"; FAIL=$((FAIL+1)); }

echo "== unknown sequence cancels and restores =="
env "${keys_env[@]}" bash "$DEF/fcb-keys" start 'foo'
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" change 'z')
assert_contains "unknown restores query" "change-query~foo~" "$out"
assert_contains "unknown ignores" "ignore" "$out"
[[ ! -f $tmp/keys/active ]] && { echo "  PASS  unknown clears active"; PASS=$((PASS+1)); } || { echo "  FAIL  unknown keeps active"; FAIL=$((FAIL+1)); }

echo "== prefix waits, enter commits exact, longer runs =="
env "${keys_env[@]}" bash "$DEF/fcb-keys" start 'orig'
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" change 'g')
assert_eq "prefix waits" "ignore" "$out"
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" change 'gg')
assert_contains "longer sequence runs bottom" "+last" "$out"
[[ ! -f $tmp/keys/active ]] && { echo "  PASS  longer clears active"; PASS=$((PASS+1)); } || { echo "  FAIL  longer keeps active"; FAIL=$((FAIL+1)); }

env "${keys_env[@]}" bash "$DEF/fcb-keys" start 'orig'
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" enter '')
assert_contains "enter without exact cancels" "enable-search" "$out"
assert_contains "enter without exact ignores" "ignore" "$out"

# With both g and gg, enter commits exact g (plugin switch).
env "${keys_env[@]}" FCB_SESSION_DIR="$tmp" bash "$DEF/fcb-keys" start 'g'
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" enter '')
assert_contains "enter commits exact plugin action" "fcb-plugins" "$out"
assert_contains "plugin action selects git" "select git" "$out"
assert_contains "plugin action aborts" "abort" "$out"

echo "== escape and cancel =="
env "${keys_env[@]}" bash "$DEF/fcb-keys" start 'foo'
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" escape)
assert_contains "escape restores query" "change-query~foo~" "$out"
assert_contains "escape ignores" "ignore" "$out"
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" escape)
assert_eq "escape outside leader aborts" "abort" "$out"
mkdir -p "$tmp/bm"
printf 'mode=bookmarks\n' > "$tmp/bm/state"
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" escape)
assert_contains "escape in bookmarks delegates" "fcb-list" "$out"
assert_contains "escape in bookmarks restores files" "clear-query+first" "$out"
rm -f "$tmp/bm/state"
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" enter '/tmp')
assert_eq "enter outside leader accepts" "accept" "$out"

echo "== source action and raw action =="
env "${keys_env[@]}" bash "$DEF/fcb-keys" start ''
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" change 's')
assert_contains "source action sets source" "set-source git" "$out"
assert_contains "source action reloads list" "reload(" "$out"
assert_contains "source action clears query" "clear-query+first" "$out"
env "${keys_env[@]}" bash "$DEF/fcb-keys" start ''
out=$(env "${keys_env[@]}" bash "$DEF/fcb-keys" change 'h')
assert_contains "label maps to fs action" "toggle-preview" "$out"

echo "== newline separated config =="
out=$(env "${keys_env[@]}" FCB_LEADER_BINDINGS=$'x=top\ny=bottom' bash "$DEF/fcb-keys" emit)
assert_contains "newline config accepted" "alt-g" "$out"
env "${keys_env[@]}" FCB_LEADER_BINDINGS=$'x=top\ny=bottom' bash "$DEF/fcb-keys" start ''
out=$(env "${keys_env[@]}" FCB_LEADER_BINDINGS=$'x=top\ny=bottom' bash "$DEF/fcb-keys" change 'y')
assert_contains "newline config action resolves" "+last" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
