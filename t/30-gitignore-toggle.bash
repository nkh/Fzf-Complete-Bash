#!/usr/bin/env bash
# Dynamic .gitignore toggle across fs, fd, rg, and git plugins.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

command -v git >/dev/null 2>&1 || { echo "  SKIP  git not installed"; echo "0 0"; exit 0; }

repo=$WORKDIR/repo
mkdir -p "$repo"
cd "$repo"
git init -q
printf 'tracked\n' > tracked.txt
printf 'ignored\n' > ignored.log
printf '*.log\n' > .gitignore
git add tracked.txt .gitignore
git -c user.name=Test -c user.email=test@example.com commit -qm init

tmp=$(mktemp -d)
trap 'rm -rf "$tmp" "${HOME:-}" "${WORKDIR:-}"' EXIT

echo "== toggle helper flips the shared session state =="
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$ROOT/scripts/fcb-gitignore" toggle
assert_eq "first toggle turns gitignore off" "0" "$(cat "$tmp/gitignore")"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$ROOT/scripts/fcb-gitignore" toggle
assert_eq "second toggle turns gitignore on" "1" "$(cat "$tmp/gitignore")"
rm -f "$tmp/gitignore"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_GITIGNORE=0 \
    bash "$ROOT/scripts/fcb-gitignore" toggle
assert_eq "toggle starts from FCB_GITIGNORE=0" "1" "$(cat "$tmp/gitignore")"
rm -f "$tmp/gitignore"

echo "== fs source follows session state =="
fs_names() {
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        bash "$ROOT/plugins/fs/fcb-source-fs" | cut -f2 | xargs -n1 basename | tr '\n' ' '
}
assert_not_contains "fs skips ignored file by default" "ignored.log" "$(fs_names)"
printf '0\n' > "$tmp/gitignore"
assert_contains "fs shows ignored file after toggle off" "ignored.log" "$(fs_names)"
printf '1\n' > "$tmp/gitignore"
assert_not_contains "fs skips ignored file after toggle on" "ignored.log" "$(fs_names)"

echo "== git source and status follow session state =="
git_names() {
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        bash "$ROOT/plugins/git/fcb-git-source" | cut -f2 | xargs -n1 basename | tr '\n' ' '
}
assert_not_contains "git skips ignored file by default" "ignored.log" "$(git_names)"
printf '0\n' > "$tmp/gitignore"
assert_contains "git shows ignored file after toggle off" "ignored.log" "$(git_names)"
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 bash -c '"$FCB_BIN/../plugins/git/fcb-git-source" | "$FCB_BIN/../plugins/git/fcb-git-filter"' \
    > "$tmp/filtered"
assert_contains "git status marks ignored file" "!!" "$(grep 'ignored.log' "$tmp/filtered")"
printf '1\n' > "$tmp/gitignore"
assert_not_contains "git hides ignored file after toggle on" "ignored.log" "$(git_names)"

echo "== fd source follows session state =="
fake_fd=$WORKDIR/fake-fd
cat > "$fake_fd" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do printf '%s\n' "\$a"; done > "$tmp/fd-args"
exit 0
EOF
chmod +x "$fake_fd"
run_fd() {
    : > "$tmp/fd-args"
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        FCB_FD_BIN="$fake_fd" bash "$ROOT/plugins/fd/fcb-fd-source" >/dev/null 2>&1
    cat "$tmp/fd-args" | tr '\n' ' '
}
rm -f "$tmp/gitignore"
assert_not_contains "fd honors gitignore by default" "--no-ignore" "$(run_fd)"
printf '0\n' > "$tmp/gitignore"
assert_contains "fd adds --no-ignore after toggle off" "--no-ignore" "$(run_fd)"
printf '1\n' > "$tmp/gitignore"
assert_not_contains "fd drops --no-ignore after toggle on" "--no-ignore" "$(run_fd)"

echo "== rg source follows session state =="
fake_rg=$WORKDIR/fake-rg
cat > "$fake_rg" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do printf '%s\n' "\$a"; done > "$tmp/rg-args"
exit 0
EOF
chmod +x "$fake_rg"
run_rg() {
    : > "$tmp/rg-args"
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        FCB_RG_BIN="$fake_rg" FCB_RG_PATH="$repo" FCB_RG_PATTERN='tracked' \
        bash "$ROOT/plugins/rg/fcb-rg-source" >/dev/null 2>&1
    cat "$tmp/rg-args" | tr '\n' ' '
}
rm -f "$tmp/gitignore"
assert_not_contains "rg honors gitignore by default" "--no-ignore" "$(run_rg)"
printf '0\n' > "$tmp/gitignore"
assert_contains "rg adds --no-ignore after toggle off" "--no-ignore" "$(run_rg)"
printf '1\n' > "$tmp/gitignore"
assert_not_contains "rg drops --no-ignore after toggle on" "--no-ignore" "$(run_rg)"

echo "== bindings in fs, fd, git, and rg =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_contains "fs has gitignore binding" "alt-i" "$out"
assert_contains "fs has uppercase gitignore binding" "alt-I" "$out"
assert_contains "fs gitignore binding calls helper" "fcb-gitignore" "$out"
assert_contains "fs gitignore binding reloads" "fcb-list" "$out"
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fd/fcb-fd-source" >/dev/null 2>&1; \
    env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_contains "fd inherits gitignore binding" "fcb-gitignore" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_FS_DIR="$ROOT/plugins/fs" bash "$ROOT/plugins/git/fcb-git-bindings")
assert_contains "git inherits gitignore binding" "fcb-gitignore" "$out"
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_contains "rg has gitignore binding" "fcb-gitignore" "$out"
assert_contains "rg gitignore binding reloads source" "fcb-rg-source" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TOGGLE_GITIGNORE=alt-x \
    bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_contains "custom gitignore key used" "alt-x" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TOGGLE_GITIGNORE='' \
    bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_not_contains "empty gitignore key disables fs binding" "fcb-gitignore" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TOGGLE_GITIGNORE='' \
    bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_not_contains "empty gitignore key disables rg binding" "fcb-gitignore" "$out"

echo "== help text =="
assert_contains "fs help has gitignore key" "Alt-I" "$(cat "$ROOT/plugins/fs/fcb-help")"
assert_contains "rg help has gitignore key" "Alt-I" "$(cat "$ROOT/plugins/rg/fcb-help")"

rm -rf "$tmp"
echo "$PASS $FAIL"
