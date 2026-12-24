#!/usr/bin/env bash
# Persistent marks across directories and directory bookmarks.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p a b
echo one > a/one.txt
echo two > b/two.txt
echo root > root.txt
A=$(cd a && pwd -P)
B=$(cd b && pwd -P)
export FZF_COMPLETE_BOOKMARKS="$HOME/bookmarks"
REPO=$ROOT
BM="$REPO/scripts/fcb-bookmarks"
PK="$REPO/scripts/fcb-pick"
REL="$REPO/scripts/fcb-reload"

echo "== persistent picks across directories =="
t=$(scan -- ''); export FZF_COMPLETE_TMP=$t
idx=$(awk -F'\t' -v p="$WORKDIR/root.txt" '$4 == p { print $5 }' "$t/entries")
bash "$PK" toggle "$idx"
assert_eq "pick recorded" "$WORKDIR/root.txt" "$(cut -f2- "$t/picked")"
printf '0\t4\tf\t%s\t1\n' "$B/two.txt" > "$t/entries"
bash "$PK" toggle 1
out=$(cut -f2- "$t/picked")
assert_contains "first dir pick kept" "$WORKDIR/root.txt" "$out"
assert_contains "second dir pick added" "$B/two.txt" "$out"
assert_eq "two persistent picks" "2" "$(wc -l < "$t/picked" | tr -d ' ')"
out=$(FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 FZF_SELECT_COUNT=0 bash "$REPO/scripts/fcb-info")
assert_contains "info shows picked count" "picked 2" "$out"
out=$(FZF_COMPLETE_COLOR=0 FZF_COMPLETE_TMP=$t ROOT=$B KIND=all _fc_render < "$t/entries")
assert_not_contains "no custom mark glyph" "✓" "$out"
assert_contains "picked name shown" "two.txt" "$out"
bash "$PK" toggle 1
assert_eq "toggle removes pick" "$WORKDIR/root.txt" "$(cut -f2- "$t/picked")"
bash "$PK" all '{+4}'
assert_eq "all picks every entry" "2" "$(wc -l < "$t/picked" | tr -d ' ')"
bash "$PK" clear
assert_eq "clear empties picks" "0" "$(wc -c < "$t/picked" | tr -d ' ')"

echo "== bookmark add and jump =="
bt=$(mktemp -d); export FZF_COMPLETE_TMP=$bt
ROOT=$A PREFIX='' HIDDEN=1 SCAN=0 DEPTH=1 KIND=all SHOW_SIZE=0 NAV=0 SETS='' MODE=files
_fc_save_state
bash "$BM" add
assert_eq "bookmark saved" "$A" "$(cat "$FZF_COMPLETE_BOOKMARKS")"
assert_contains "bookmark feedback" "bookmarked" "$(cat "$bt/prompt")"
bash "$BM" add
assert_eq "bookmark not duplicated" "1" "$(wc -l < "$FZF_COMPLETE_BOOKMARKS" | tr -d ' ')"
assert_contains "already saved feedback" "already bookmarked" "$(cat "$bt/prompt")"
ROOT=$B; _fc_save_state
bash "$BM" add
assert_eq "second bookmark saved" "2" "$(wc -l < "$FZF_COMPLETE_BOOKMARKS" | tr -d ' ')"

out=$(bash "$BM" toggle)
assert_contains "bookmark toggle reloads" "reload(" "$out"
assert_eq "mode is bookmarks" "MODE=bookmarks" "$(grep '^MODE=' "$bt/state")"
out=$(FZF_COMPLETE_COLOR=0 bash "$REL" list)
assert_contains "bookmark list shows first" "$A" "$out"
assert_contains "bookmark list shows second" "$B" "$out"
assert_eq "bookmark entries count" "2" "$(wc -l < "$bt/entries" | tr -d ' ')"
assert_contains "bookmark prompt" "bookmarks" "$(cat "$bt/prompt")"
bidx=$(awk -F'\t' -v p="$A" '$4 == p { print $5 }' "$bt/entries")
out=$(bash "$BM" enter "$bidx")
assert_contains "enter bookmark reloads" "reload(" "$out"
assert_eq "enter switches to files mode" "MODE=files" "$(grep '^MODE=' "$bt/state")"
assert_eq "enter sets root to bookmark" "ROOT=$(printf '%q' "$A")" "$(grep '^ROOT=' "$bt/state")"
out=$(bash "$REL" list)
assert_contains "files listed after jump" "one.txt" "$out"
assert_eq "enter accepted only bookmark mode" "accept" "$(bash "$BM" enter 1 | tr -d '\n')"
bash "$BM" toggle > /dev/null
bash "$BM" toggle > /dev/null
assert_eq "second toggle returns to files" "MODE=files" "$(grep '^MODE=' "$bt/state")"

echo "== bookmark remove =="
ROOT=$B; _fc_save_state
out=$(bash "$BM" remove)
assert_contains "remove reloads render" "reload(" "$out"
assert_eq "remove drops bookmark" "$A" "$(cat "$FZF_COMPLETE_BOOKMARKS")"
assert_contains "remove feedback" "removed" "$(cat "$bt/prompt")"
bash "$BM" add > /dev/null
assert_eq "bookmark added back" "2" "$(wc -l < "$FZF_COMPLETE_BOOKMARKS" | tr -d ' ')"
bash "$BM" toggle > /dev/null
bash "$REL" list > /dev/null
bidx=$(awk -F'\t' -v p="$B" '$4 == p { print $5 }' "$bt/entries")
out=$(bash "$BM" remove "$bidx")
assert_contains "remove bookmark reloads list" "reload(" "$out"
assert_eq "remove focused bookmark" "$A" "$(cat "$FZF_COMPLETE_BOOKMARKS")"
assert_eq "still in bookmark mode" "MODE=bookmarks" "$(grep '^MODE=' "$bt/state")"

echo "== escape leaves bookmarks =="
bash "$REL" list > /dev/null
out=$(bash "$BM" escape)
assert_contains "escape returns to files" "reload(" "$out"
assert_eq "escape resets mode" "MODE=files" "$(grep '^MODE=' "$bt/state")"
out=$(bash "$REL" list)
assert_contains "files shown after escape" "two.txt" "$out"
assert_eq "escape aborts in files" "abort" "$(bash "$BM" escape | tr -d '\n')"

echo "== bookmarks mode ignores picks =="
: > "$bt/picked"
MODE=bookmarks; _fc_save_state
bash "$PK" toggle 1
assert_eq "no pick in bookmarks mode" "0" "$(wc -c < "$bt/picked" | tr -d ' ')"
unset FZF_COMPLETE_TMP

echo "== bindings passed to fzf =="
fake=$HOME/fakebin; mkdir -p "$fake"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > %q\nexit 1\n' "$HOME/fzf-args" > "$fake/fzf"
chmod +x "$fake/fzf"
( set +e; PATH="$fake:$PATH"; READLINE_LINE=""; READLINE_POINT=0; fzf_complete_path >/dev/null 2>&1 )
args=$(cat "$HOME/fzf-args")
assert_contains "bookmark add bind" "alt-m:execute-silent" "$args"
assert_contains "bookmark remove bind" "alt-r:transform" "$args"
assert_contains "bookmarks list bind" "alt-':transform" "$args"
assert_contains "escape bind" "esc:transform" "$args"
assert_contains "escape falls back to abort" "escape || echo abort" "$args"
assert_contains "enter transform bind" "enter:transform" "$args"
assert_contains "tab pick bind" "tab:toggle+execute-silent" "$args"
assert_contains "tab advances cursor" "+down" "$args"
assert_contains "top bind" "alt-t:first" "$args"
assert_contains "bottom bind" "alt-b:last" "$args"

echo "== widget inserts picks from two directories =="
outside=$HOME/outside.txt
echo out > "$outside"
cat > "$fake/fzf" <<EOF
#!/usr/bin/env bash
cat >/dev/null
printf '5\t%s\n' "$WORKDIR/root.txt" > "\$FZF_COMPLETE_TMP/picked"
printf '4\t%s\n' "$outside" >> "\$FZF_COMPLETE_TMP/picked"
echo 1
exit 0
EOF
chmod +x "$fake/fzf"
line=$( set +e; PATH="$fake:$PATH"; READLINE_LINE="cmd "; READLINE_POINT=4; fzf_complete_path >/dev/null 2>&1; printf '%s' "$READLINE_LINE" )
assert_eq "widget inserts picks from two dirs" "cmd root.txt $outside " "$line"

cat > "$fake/fzf" <<EOF
#!/usr/bin/env bash
cat >/dev/null
awk -F'\\t' -v p="$WORKDIR/root.txt" '\$4 == p { print \$5; exit }' "\$FZF_COMPLETE_TMP/entries"
exit 0
EOF
chmod +x "$fake/fzf"
line=$( set +e; PATH="$fake:$PATH"; READLINE_LINE="cmd "; READLINE_POINT=4; fzf_complete_path >/dev/null 2>&1; printf '%s' "$READLINE_LINE" )
assert_contains "single focus still inserts" "cmd root.txt " "$line"

echo "$PASS $FAIL"
