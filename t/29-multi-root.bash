#!/usr/bin/env bash
# Multi-root fcb roots, bookmark roots, --query, --kind, state, and completion.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

work=$WORKDIR/work
notes=$WORKDIR/notes
mkdir -p "$work/sub" "$notes" "$WORKDIR/fakebin" "$WORKDIR/session"
printf 'needle in work\n' > "$work/alpha.txt"
printf 'needle deep\n' > "$work/sub/deep.txt"
printf 'needle in notes\n' > "$notes/beta.txt"
printf 'plain\n' > "$notes/other.txt"

fakebin=$WORKDIR/fakebin
cat > "$fakebin/fzf" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$CAP_ARGS"
cat > "$CAP_IN"
exit 130
EOF
chmod +x "$fakebin/fzf"
argsfile=$WORKDIR/fcb-args
listfile=$WORKDIR/fcb-list
errfile=$WORKDIR/fcb-err

run_fcb() {
    : > "$argsfile"
    : > "$listfile"
    : > "$errfile"
    rc=0
    env -u FCB_START_ROOTS -u FCB_KIND_FILTER -u FCB_INITIAL_QUERY \
        PATH="$fakebin:$PATH" CAP_ARGS="$argsfile" CAP_IN="$listfile" \
        FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_COLOR=0 \
        bash "$ROOT/scripts/fcb" "$@" >/dev/null 2>"$errfile" || rc=$?
}

echo "== multiple roots =="
run_fcb "$work" "$notes"
assert_eq "fcb multi roots aborts with 130" "130" "$rc"
list=$(cat "$listfile")
display=$(cut -f1 "$listfile")
assert_contains "multi root lists work file" "alpha.txt" "$list"
assert_contains "multi root lists notes file" "beta.txt" "$list"
assert_not_contains "multi root display is relative" "$work/alpha.txt" "$display"
assert_contains "multi root keeps absolute path in field 2" "$work/alpha.txt" "$list"
assert_contains "multi root lists subdir" "sub/" "$display"

echo "== duplicate roots =="
run_fcb "$work" "$work"
assert_eq "duplicate roots keep one entry" "1" "$(grep -c 'alpha.txt' "$listfile")"

echo "== longest matching root =="
session=$WORKDIR/session-latest
mkdir -p "$session"
FCB_START_ROOTS="$(printf '%s\n' "$work" "$work/sub")"
out=$(env FCB_SESSION_DIR="$session" FCB_CWD="$work" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 FCB_START_ROOTS="$FCB_START_ROOTS" \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
display=$(printf '%s\n' "$out" | cut -f1)
assert_contains "longest root shows deep file relative" "deep.txt" "$display"
assert_not_contains "longest root hides prefix directory" "sub/deep.txt" "$display"

echo "== query and kind =="
run_fcb --query foo --kind dirs "$work"
assert_eq "query/kind run aborts with 130" "130" "$rc"
assert_contains "query passed to fzf" "--query=foo" "$(cat "$argsfile")"
assert_contains "kind dirs lists directory" "sub/" "$(cat "$listfile")"
assert_not_contains "kind dirs hides files" "alpha.txt" "$(cat "$listfile")"
run_fcb --query=-dash --kind=files "$work"
assert_eq "query equals and kind equals run" "130" "$rc"
assert_contains "query leading dash preserved" "--query=-dash" "$(cat "$argsfile")"
assert_contains "kind files lists files" "alpha.txt" "$(cat "$listfile")"
run_fcb --kind bogus "$work"
assert_eq "invalid kind exits 2" "2" "$rc"
assert_contains "invalid kind reports" "invalid kind" "$(cat "$errfile")"
run_fcb -p rg --kind dirs "$work"
assert_eq "kind rejected for plugin without variable" "2" "$rc"
assert_contains "kind rejection message" "not supported by plugin" "$(cat "$errfile")"

echo "== bad directory and option before source =="
run_fcb "$WORKDIR/missing"
assert_eq "missing directory exits 2" "2" "$rc"
assert_contains "missing directory message" "not a directory" "$(cat "$errfile")"
run_fcb --bad-option
assert_eq "bad option exits 2" "2" "$rc"
assert_contains "bad option message" "unknown option" "$(cat "$errfile")"

echo "== bookmark roots =="
printf 'work  : %s\n' "$work" > "$WORKDIR/bookmarks"
export FCB_BOOKMARKS=$WORKDIR/bookmarks
run_fcb work:
assert_eq "bookmark root run" "130" "$rc"
assert_contains "bookmark root lists work" "alpha.txt" "$(cat "$listfile")"
assert_not_contains "bookmark root excludes notes" "beta.txt" "$(cat "$listfile")"
run_fcb "$notes" work:
assert_contains "mixed roots lists notes" "beta.txt" "$(cat "$listfile")"
assert_contains "mixed roots lists bookmark" "alpha.txt" "$(cat "$listfile")"
run_fcb nope:
assert_eq "missing bookmark exits 2" "2" "$rc"
assert_contains "missing bookmark reports name" "bookmark not found: nope:" "$(cat "$errfile")"

echo "== preset roots overridden by CLI =="
printf 'FCB_START_ROOTS=%q\n' "$notes" > "$WORKDIR/roots.conf"
run_fcb -c "$WORKDIR/roots.conf" "$work"
assert_eq "preset roots with CLI root succeeds" "130" "$rc"
assert_contains "CLI root wins over preset" "alpha.txt" "$(cat "$listfile")"
assert_not_contains "preset root not listed when CLI root given" "beta.txt" "$(cat "$listfile")"

echo "== state stores roots and navigation clears multi-root =="
session2=$WORKDIR/session-nav
mkdir -p "$session2"
state=$(env FCB_SESSION_DIR="$session2" FCB_CWD="$work" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_START_ROOTS="$(printf '%s\n' "$work" "$notes")" \
    bash -c 'source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-common.bash"; fcb_state_load; printf "roots:%s\n" "${roots[*]}"; fcb_state_save; cat "$FCB_SESSION_DIR/fs/state"')
assert_contains "state stores both roots" "roots=( $work $notes )" "$state"
assert_contains "state root is first root" "root=$work" "$state"

: > "$session2/fs/state"
env FCB_SESSION_DIR="$session2" FCB_CWD="$work" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_START_ROOTS="$(printf '%s\n' "$work" "$notes")" \
    bash "$ROOT/plugins/fs/fcb-reload" descend "$work/sub" >/dev/null
state=$(cat "$session2/fs/state")
assert_contains "descend root is child" "root=$work/sub" "$state"
assert_not_contains "descend clears multi roots" "$notes" "$state"
out=$(env FCB_SESSION_DIR="$session2" FCB_CWD="$work" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 FCB_START_ROOTS="$(printf '%s\n' "$work" "$notes")" \
    bash -c 'bash "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
assert_contains "descend list has child file" "deep.txt" "$out"
assert_not_contains "descend list excludes other root" "beta.txt" "$out"

echo "== fd multi roots =="
session3=$WORKDIR/session-fd
mkdir -p "$session3"
out=$(env FCB_SESSION_DIR="$session3" FCB_CWD="$work" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 FCB_START_ROOTS="$(printf '%s\n' "$work" "$notes")" \
    bash -c 'bash "$FCB_BIN/../plugins/fd/fcb-fd-source" | bash "$FCB_BIN/../plugins/fd/fcb-fd-filter"')
assert_contains "fd lists work root" "alpha.txt" "$out"
assert_contains "fd lists notes root" "beta.txt" "$out"

echo "== rg multi roots =="
session4=$WORKDIR/session-rg
mkdir -p "$session4"
out=$(env FCB_SESSION_DIR="$session4" FCB_CWD="$work" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_RG_PATTERN=needle FCB_RG_COLOR=0 \
    FCB_START_ROOTS="$(printf '%s\n' "$work" "$notes")" \
    bash "$ROOT/plugins/rg/fcb-rg-source")
assert_contains "rg searches work root" "alpha.txt" "$out"
assert_contains "rg searches notes root" "beta.txt" "$out"
assert_contains "rg display relative to roots" "beta.txt:1:1:" "$out"
assert_not_contains "rg display avoids parent path" "../notes/beta.txt" "$out"

echo "== completion =="
source "$ROOT/scripts/fcb-ctl-completion.bash"
COMP_WORDS=(fcb ''); COMP_CWORD=1; COMPREPLY=()
_fcb_completions
out="${COMPREPLY[*]}"
assert_contains "fcb completion includes bookmark root" "work:" "$out"
assert_contains "fcb completion includes directories" "work" "$out"
COMP_WORDS=(fcb "$work" ''); COMP_CWORD=2; COMPREPLY=()
_fcb_completions
out="${COMPREPLY[*]}"
assert_contains "fcb completion after one root includes bookmark root" "work:" "$out"
assert_contains "fcb completion after one root includes directories" "work" "$out"
COMP_WORDS=(fcb --); COMP_CWORD=1; COMPREPLY=()
_fcb_completions
out="${COMPREPLY[*]}"
assert_contains "fcb completion includes query option" "--query" "$out"
assert_contains "fcb completion includes kind option" "--kind" "$out"
COMP_WORDS=(fcb -k ''); COMP_CWORD=2; COMPREPLY=()
_fcb_completions
out="${COMPREPLY[*]}"
assert_contains "fcb kind completion has dirs" "dirs" "$out"
assert_contains "fcb kind completion has files" "files" "$out"

echo "$PASS $FAIL"
