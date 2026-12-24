#!/usr/bin/env bash
# fcb-ctl bookmarks: list, path, edit, add, remove, and completion.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p a b c
A=$(cd a && pwd -P)
B=$(cd b && pwd -P)
C=$(cd c && pwd -P)
ln -s a link
linked=$(cd -P link && pwd -P)
bmfile=$HOME/data/bookmarks
run_ctl() {
    env FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BOOKMARKS="$bmfile" \
        bash "$ROOT/scripts/fcb-ctl" "$@"
}

echo "== path and missing file =="
out=$(run_ctl bookmarks path)
assert_eq "bookmarks path prints file" "$bmfile" "$out"
out=$(run_ctl bookmarks list)
assert_eq "list missing file prints nothing" "" "$out"

echo "== add and duplicate =="
out=$(run_ctl bookmarks add link)
assert_contains "add resolves symlink" "bookmark added: $linked" "$out"
assert_eq "add writes empty name format" " : $linked" "$(cat "$bmfile")"
run_ctl bookmarks add "$linked" >/dev/null
assert_eq "duplicate add keeps one line" "1" "$(wc -l < "$bmfile" | tr -d ' ')"
out=$(run_ctl bookmarks add "$B")
assert_contains "add second bookmark" "bookmark added: $B" "$out"
assert_eq "two bookmark lines" "2" "$(wc -l < "$bmfile" | tr -d ' ')"
out=$(run_ctl bookmarks add myproj : "$C")
assert_contains "add named variant" "bookmark added: $C" "$out"
assert_eq "add named writes name format" "myproj : $C" "$(tail -1 "$bmfile")"
rc=0; out=$(run_ctl bookmarks add bad "$C" 2>&1) || rc=$?
assert_eq "add bad variant exits 2" "2" "$rc"

rm -f "$bmfile"
echo "== list with named entry =="
printf 'proj : %s\n : %s\n' "$C" "$linked" > "$bmfile"
out=$(run_ctl bookmarks list)
assert_contains "list shows named entry" "proj  : $C" "$out"
assert_contains "list shows plain entry" "$linked" "$out"
assert_not_contains "list hides bookmark file path" "bookmark file:" "$out"

echo "== remove named and plain entries =="
printf 'alpha : %s\nbeta : %s\n : %s\n' "$C" "$B" "$linked" > "$bmfile"
out=$(run_ctl bookmarks remove beta)
assert_contains "remove by name reports name" "bookmark removed: beta" "$out"
assert_eq "remove by name drops entry" "2" "$(wc -l < "$bmfile" | tr -d ' ')"
assert_eq "remove by name keeps alpha" "alpha : $C" "$(head -1 "$bmfile")"
out=$(run_ctl bookmarks remove "$C")
assert_contains "remove named reports path" "bookmark removed: $C" "$out"
assert_eq "remove named leaves plain line" " : $linked" "$(cat "$bmfile")"
out=$(run_ctl bookmarks remove link)
assert_contains "remove resolves symlink" "bookmark removed: $linked" "$out"
assert_eq "remove empties file" "" "$(cat "$bmfile")"
rc=0; out=$(run_ctl bookmarks remove "$A" 2>&1) || rc=$?
assert_eq "remove missing exits 1" "1" "$rc"
assert_contains "remove missing reports" "bookmark not found" "$out"

echo "== edit creates file and validates =="
rm -f "$bmfile"
cat > "$WORKDIR/editor-ok" <<'EDITOR_OK'
#!/usr/bin/env bash
printf '%s\n' "$ADD_LINE" >> "$1"
EDITOR_OK
chmod +x "$WORKDIR/editor-ok"
printf 'proj : %s\n' "$C" > "$WORKDIR/valid-line"
out=$(env FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BOOKMARKS="$bmfile" \
    EDITOR="$WORKDIR/editor-ok" ADD_LINE="$(cat "$WORKDIR/valid-line")" \
    bash "$ROOT/scripts/fcb-ctl" bookmarks edit)
rc=$?
assert_eq "edit valid exits 0" "0" "$rc"
assert_eq "edit valid keeps line" "$(cat "$WORKDIR/valid-line")" "$(cat "$bmfile")"

cat > "$WORKDIR/editor-bad" <<'EDITOR_BAD'
#!/usr/bin/env bash
printf 'relative/dir\n%s\n%s\n' "$DUP_LINE" "$DUP_LINE" >> "$1"
EDITOR_BAD
chmod +x "$WORKDIR/editor-bad"
printf ' %s\n' "$A" > "$WORKDIR/dup-line"
rc=0; out=$(env FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BOOKMARKS="$bmfile" \
    EDITOR="$WORKDIR/editor-bad" DUP_LINE="$(cat "$WORKDIR/dup-line")" \
    bash "$ROOT/scripts/fcb-ctl" bookmarks edit 2>&1) || rc=$?
assert_eq "edit invalid exits 1" "1" "$rc"
assert_contains "edit reports relative line" "relative directory: relative/dir" "$out"
assert_contains "edit reports duplicate directory" "duplicate" "$out"
assert_contains "edit keeps user data" "relative/dir" "$(cat "$bmfile")"

echo "== config file sets bookmark path =="
conf=$WORKDIR/custom.conf
printf 'FCB_BOOKMARKS=%s\n' "$WORKDIR/from-config" > "$conf"
out=$(env -u FCB_BOOKMARKS FCB_CONFIG="$ROOT/fcb-complete.conf" bash "$ROOT/scripts/fcb-ctl" -f "$conf" bookmarks path)
assert_eq "bookmarks honors -f config" "$WORKDIR/from-config" "$out"

echo "== completion =="
source "$ROOT/scripts/fcb-ctl-completion.bash"
export FCB_BOOKMARKS="$bmfile"
COMP_WORDS=(fcb-ctl bookmarks ''); COMP_CWORD=2; COMPREPLY=()
_fcb_ctl_completions
out="${COMPREPLY[*]}"
assert_contains "completion lists bookmarks subcommands" "edit" "$out"
assert_contains "completion lists bookmarks remove" "remove" "$out"
printf 'proj : %s\n : %s\n' "$C" "$A" > "$bmfile"
COMP_WORDS=(fcb-ctl bookmarks remove ''); COMP_CWORD=3; COMPREPLY=()
_fcb_ctl_completions
out="${COMPREPLY[*]}"
assert_contains "completion remove lists named directory" "$C" "$out"
assert_contains "completion remove lists plain directory" "$A" "$out"
assert_contains "completion remove lists bookmark name" "proj" "$out"
COMP_WORDS=(fcb-ctl bookmarks add myproj : ''); COMP_CWORD=5; COMPREPLY=()
_fcb_ctl_completions
out="${COMPREPLY[*]}"
assert_contains "completion add named variant lists dirs" "a" "$out"

echo "$PASS $FAIL"
