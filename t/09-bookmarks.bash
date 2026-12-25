#!/usr/bin/env bash
# Persistent picks and directory bookmarks.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p a b
echo one > a/one.txt
echo two > b/two.txt
echo root > root.txt
A=$(cd a && pwd -P)
B=$(cd b && pwd -P)
DEF="$ROOT/plugins/fs"
export FCB_BOOKMARKS="$HOME/bookmarks"
export FCB_SOURCE="$DEF/fcb-source-fs" FCB_FILTER="$DEF/fcb-filter-fs"
export FCB_BIN="$ROOT/scripts"
bt=$(mktemp -d)
export FCB_SESSION_DIR=$bt FCB_CWD=$WORKDIR FCB_WORD='' FCB_MODE=widget FCB_LINE='' FCB_POINT=0
bash "$DEF/fcb-list" >/dev/null

echo "== persistent picks across directories =="
bash "$DEF/fcb-pick" toggle "$WORKDIR/root.txt"
assert_eq "pick recorded" "$WORKDIR/root.txt" "$(cut -f2 "$bt/fs/picks")"
bash "$DEF/fcb-pick" toggle "$B/two.txt"
out=$(cut -f2 "$bt/fs/picks")
assert_contains "first pick kept" "$WORKDIR/root.txt" "$out"
assert_contains "second pick added" "$B/two.txt" "$out"
assert_eq "two persistent picks" "2" "$(wc -l < "$bt/fs/picks" | tr -d ' ')"
out=$(FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 bash "$DEF/fcb-info")
assert_contains "info shows picked count" "picked 2" "$out"
bash "$DEF/fcb-pick" toggle "$WORKDIR/root.txt"
assert_eq "toggle removes pick" "$B/two.txt" "$(cut -f2 "$bt/fs/picks")"
bash "$DEF/fcb-pick" clear
assert_eq "clear empties picks" "0" "$(wc -c < "$bt/fs/picks" | tr -d ' ')"
bash "$DEF/fcb-pick" all "$WORKDIR/root.txt" "$B/two.txt"
assert_eq "all adds picks" "2" "$(wc -l < "$bt/fs/picks" | tr -d ' ')"
bash "$DEF/fcb-pick" clear
bash "$DEF/fcb-pick" all '{+2}'
assert_eq "unexpanded {+2} does nothing" "0" "$(wc -c < "$bt/fs/picks" | tr -d ' ')"

echo "== bookmark add =="
bash "$DEF/fcb-fs-state" set-root "$A"
bash "$DEF/fcb-bookmarks" add
assert_eq "bookmark saved with empty name" " : $A" "$(cat "$FCB_BOOKMARKS")"
assert_contains "bookmark feedback" "bookmarked" "$(cat "$bt/bm/status")"
bash "$DEF/fcb-bookmarks" add
assert_eq "bookmark not duplicated" "1" "$(wc -l < "$FCB_BOOKMARKS" | tr -d ' ')"
assert_contains "already saved feedback" "already bookmarked" "$(cat "$bt/bm/status")"
bash "$DEF/fcb-fs-state" set-root "$B"
bash "$DEF/fcb-bookmarks" add
assert_eq "second bookmark saved" "2" "$(wc -l < "$FCB_BOOKMARKS" | tr -d ' ')"

echo "== bookmark mode and list =="
out=$(bash "$DEF/fcb-bookmarks" toggle)
assert_contains "toggle reloads bookmark list" "fcb-bookmarks" "$out"
assert_contains "toggle clears query" "clear-query+first" "$out"
assert_contains "mode is bookmarks" "mode=bookmarks" "$(grep '^mode=' "$bt/bm/state")"
out=$(bash "$DEF/fcb-bookmarks" list)
assert_contains "bookmark list shows first" "$A" "$out"
assert_contains "bookmark list shows second" "$B" "$out"
assert_eq "bookmark records are 3 fields" "3" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_eq "bookmark record data" "0 0 d" "$(printf '%s\n' "$out" | head -1 | cut -f3)"
assert_eq "bookmark list count" "2" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"

echo "== bookmark enter / escape =="
out=$(bash "$DEF/fcb-bookmarks" enter "$A")
assert_contains "enter reloads file list" "fs/fcb-list" "$out"
assert_contains "enter sets files mode" "mode=files" "$(grep '^mode=' "$bt/bm/state")"
assert_contains "enter sets root" "root=$A" "$(grep '^root=' "$bt/fs/state")"
out=$(bash "$DEF/fcb-list")
assert_contains "files listed after jump" "one.txt" "$out"
assert_eq "enter accepted only in bookmark mode" "accept" "$(bash "$DEF/fcb-bookmarks" enter "$A")"
assert_eq "escape aborts in files mode" "abort" "$(bash "$DEF/fcb-bookmarks" escape)"
bash "$DEF/fcb-bookmarks" toggle >/dev/null
out=$(bash "$DEF/fcb-bookmarks" escape)
assert_contains "escape returns to files" "fs/fcb-list" "$out"
assert_contains "escape resets mode" "mode=files" "$(grep '^mode=' "$bt/bm/state")"
out=$(bash "$DEF/fcb-list")
assert_contains "files shown after escape" "one.txt" "$out"

echo "== bookmark remove =="
bash "$DEF/fcb-fs-state" set-root "$B"
out=$(bash "$DEF/fcb-bookmarks" remove)
assert_contains "remove reloads list" "fs/fcb-list" "$out"
assert_eq "remove drops bookmark" " : $A" "$(cat "$FCB_BOOKMARKS")"
assert_contains "remove feedback" "removed" "$(cat "$bt/bm/status")"
bash "$DEF/fcb-bookmarks" add >/dev/null
assert_eq "bookmark added back" "2" "$(wc -l < "$FCB_BOOKMARKS" | tr -d ' ')"
bash "$DEF/fcb-bookmarks" toggle >/dev/null
out=$(bash "$DEF/fcb-bookmarks" remove "$B")
assert_contains "remove bookmark reloads bookmark list" "fcb-bookmarks" "$out"
assert_eq "remove focused bookmark" " : $A" "$(cat "$FCB_BOOKMARKS")"
assert_contains "still in bookmark mode" "mode=bookmarks" "$(grep '^mode=' "$bt/bm/state")"

echo "== named bookmark format =="
printf 'proj : %s\n : %s\n' "$B" "$A" > "$FCB_BOOKMARKS"
out=$(bash "$DEF/fcb-bookmarks" list)
assert_contains "named bookmark display keeps name" "proj  : $B" "$out"
assert_eq "named bookmark field 2 is directory" "$B" "$(printf '%s\n' "$out" | sed -n '1p' | cut -f2)"
printf 'mode=files\n' > "$bt/bm/state"
bash "$DEF/fcb-fs-state" set-root "$B"
bash "$DEF/fcb-bookmarks" add
assert_eq "named entry prevents duplicate add" "2" "$(wc -l < "$FCB_BOOKMARKS" | tr -d ' ')"
bash "$DEF/fcb-bookmarks" remove "$B" >/dev/null
assert_eq "remove by directory keeps other lines" " : $A" "$(cat "$FCB_BOOKMARKS")"
printf 'mode=bookmarks\n' > "$bt/bm/state"

echo "== bookmarks mode ignores picks =="
: > "$bt/fs/picks"
bash "$DEF/fcb-pick" toggle "$A/one.txt"
assert_eq "no pick in bookmarks mode" "0" "$(wc -c < "$bt/fs/picks" | tr -d ' ')"

echo "== bindings passed to fzf =="
fake=$HOME/fakebin; mkdir -p "$fake"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > %q\nexit 1\n' "$HOME/fzf-args" > "$fake/fzf"
chmod +x "$fake/fzf"
( set +e; PATH="$fake:$PATH"; FCB_CONFIG=/dev/null READLINE_LINE=""; READLINE_POINT=0; fzf_complete_path >/dev/null 2>&1 )
args=$(cat "$HOME/fzf-args")
assert_contains "bookmark add bind" "alt-m:execute-silent" "$args"
assert_contains "bookmark remove bind" "alt-r:transform" "$args"
assert_contains "bookmarks list bind" "alt-l,alt-':transform" "$args"
assert_contains "escape bind" "esc:transform" "$args"
assert_contains "enter transform bind" "enter:transform" "$args"
assert_contains "tab pick bind" "tab:toggle+execute-silent" "$args"
assert_contains "tab advances cursor" "+down" "$args"
assert_contains "top bind" "alt-t:first" "$args"
assert_contains "bottom bind" "alt-b:last" "$args"

echo "== widget inserts picks from two directories =="
echo out > "$HOME/outside.txt"
cat > "$fake/fzf" <<EOF
#!/usr/bin/env bash
cat >/dev/null
printf '%s\n' "$WORKDIR/root.txt"
mkdir -p "\$FCB_SESSION_DIR/fs"
printf '5\t%s\n4\t%s\n' "$WORKDIR/root.txt" "$HOME/outside.txt" > "\$FCB_SESSION_DIR/fs/picks"
EOF
chmod +x "$fake/fzf"
line=$( set +e; PATH="$fake:$PATH"; READLINE_LINE="cmd "; READLINE_POINT=4; fzf_complete_path >/dev/null 2>&1; printf '%s' "$READLINE_LINE" )
assert_eq "widget inserts picks from two dirs" "cmd root.txt $HOME/outside.txt " "$line"

cat > "$fake/fzf" <<EOF
#!/usr/bin/env bash
cat >/dev/null
printf '%s\n' "$WORKDIR/a/one.txt"
EOF
chmod +x "$fake/fzf"
line=$( set +e; PATH="$fake:$PATH"; READLINE_LINE="cmd "; READLINE_POINT=4; fzf_complete_path >/dev/null 2>&1; printf '%s' "$READLINE_LINE" )
assert_contains "single focus inserts relative path" "cmd a/one.txt " "$line"

unset FCB_SESSION_DIR FCB_CWD FCB_WORD FCB_MODE FCB_BIN FCB_BOOKMARKS FCB_SOURCE FCB_FILTER
rm -rf "$bt"
echo "$PASS $FAIL"
