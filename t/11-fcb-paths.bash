#!/usr/bin/env bash
# fcb command: prints field 2 paths through the result hook in cli mode.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

FCB="$ROOT/scripts/fcb"
fake=$HOME/fakebin; mkdir -p "$fake"
cat > "$fake/fzf" <<'EOF'
#!/usr/bin/env bash
cat > "$FAKE_STDIN"
case ${FAKE_MODE:-single} in
  single) printf '%s\n' "$FAKE_PICK" ;;
  cancel) exit 130 ;;
  picked)
    mkdir -p "$FCB_SESSION_DIR/fs"
    printf '4\t%s\n' "$FAKE_PICK" > "$FCB_SESSION_DIR/fs/picks"
    printf '%s\n' "$FAKE_PICK" ;;
esac
EOF
chmod +x "$fake/fzf"
mkdir -p "$WORKDIR/pick"
touch "$WORKDIR/pick/only.txt"

echo "== prints focused path =="
out=$(cd "$WORKDIR/pick" && PATH="$fake:$PATH" FAKE_STDIN="$HOME/stdin" FAKE_PICK="$WORKDIR/pick/only.txt" bash "$FCB" "$WORKDIR/pick")
assert_eq "prints absolute path" "$WORKDIR/pick/only.txt" "$out"

echo "== default directory is cwd =="
out=$(cd "$WORKDIR/pick" && PATH="$fake:$PATH" FAKE_STDIN="$HOME/stdin" FAKE_PICK="$WORKDIR/pick/only.txt" bash "$FCB")
assert_eq "prints path from cwd" "$WORKDIR/pick/only.txt" "$out"

echo "== prints marked paths =="
out=$(cd "$WORKDIR/pick" && PATH="$fake:$PATH" FAKE_MODE=picked FAKE_STDIN="$HOME/stdin" FAKE_PICK="$WORKDIR/pick/only.txt" bash "$FCB" "$WORKDIR/pick")
assert_eq "prints picked path" "$WORKDIR/pick/only.txt" "$out"

echo "== installed layout finds its own prefix library first =="
prefix=$HOME/fake-prefix; mkdir -p "$prefix/bin" "$prefix/share/fzf-complete"
cp "$FCB" "$prefix/bin/fcb"
cat > "$prefix/share/fzf-complete/fcb-complete.bash" <<'STUB'
fcb_complete_cli() { return 1; }
STUB
mkdir -p "$HOME/.local/share/fzf-complete"
printf 'echo DECOY-USED; exit 99\n' > "$HOME/.local/share/fzf-complete/fcb-complete.bash"
rc=0; out=$(PATH="$fake:$PATH" FAKE_STDIN="$HOME/stdin" FAKE_PICK="$WORKDIR/pick/only.txt" bash "$prefix/bin/fcb" "$WORKDIR/pick" 2>&1) || rc=$?
assert_eq "prefix library chosen (rc 1)" "1" "$rc"
assert_not_contains "home fallback not sourced" "DECOY-USED" "$out"

echo "== cancel and usage =="
rc=0; out=$(PATH="$fake:$PATH" FAKE_STDIN="$HOME/stdin" FAKE_MODE=cancel bash "$FCB" "$WORKDIR/pick" 2>&1) || rc=$?
assert_eq "cancel exit 130" "130" "$rc"
assert_eq "cancel no output" "" "$out"
rc=0; out=$(bash "$FCB" --bogus 2>&1) || rc=$?
assert_eq "bad option exit 2" "2" "$rc"
assert_contains "usage message" "usage: fcb" "$out"
rc=0; out=$(bash "$FCB" /no/such/dir 2>&1) || rc=$?
assert_eq "bad dir exit 2" "2" "$rc"
assert_contains "bad dir message" "not a directory" "$out"

echo "$PASS $FAIL"
