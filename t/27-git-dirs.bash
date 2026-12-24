#!/usr/bin/env bash
# Git plugin: directories, directory glyphs, navigation, and command-line vars.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

command -v git >/dev/null 2>&1 || { echo "  SKIP  git not installed"; echo "0 0"; exit 0; }
repo=$WORKDIR/repo
mkdir -p "$repo/sub/deep" "$repo/clean" "$repo/untracked"
cd "$repo"
git init -q
printf 'root\n' > a.txt
printf 'clean\n' > clean/c.txt
printf 'sub\n' > sub/b.txt
printf 'deep\n' > sub/deep/d.txt
printf '*.log\n' > .gitignore
git add a.txt clean/c.txt sub/b.txt sub/deep/d.txt .gitignore
git -c user.name=Test -c user.email=test@example.com commit -qm init
printf 'changed\n' >> a.txt
printf 'changed\n' >> sub/b.txt
printf 'changed\n' >> sub/deep/d.txt
printf 'untracked\n' > extra.txt
printf 'untracked\n' > untracked/u.txt
printf 'ignored\n' > ignored.log
cd "$WORKDIR"

tmp=$(mktemp -d)
run_filter() {
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        FCB_MODE=widget FCB_COLOR=0 "$@" bash -c '
        bash "$FCB_BIN/../plugins/git/fcb-git-source" |
            bash "$FCB_BIN/../plugins/git/fcb-git-filter"'
}
display_of() {
    printf '%s\n' "$1" | awk -F'\t' -v p="$2" '$2 == p { print $1; exit }'
}
status_of() {
    printf '%s\n' "$1" | awk -F'\t' -v p="$2" '$2 == p { print substr($1, 1, 2); exit }'
}

echo "== directories are listed at default depth =="
out=$(run_filter)
paths=$(printf '%s\n' "$out" | cut -f2)
assert_contains "root file listed" "$repo/a.txt" "$paths"
assert_contains "sub directory listed" "$repo/sub" "$paths"
assert_contains "clean directory listed" "$repo/clean" "$paths"
assert_contains "untracked directory listed" "$repo/untracked" "$paths"
assert_not_contains "nested file hidden at root depth" "$repo/sub/b.txt" "$paths"
assert_not_contains "nested untracked file hidden at root depth" "$repo/untracked/u.txt" "$paths"
assert_not_contains "ignored file skipped" "$repo/ignored.log" "$paths"
assert_contains "directory entry has trailing slash" "sub/" "$(display_of "$out" "$repo/sub")"
assert_contains "directory records are 3 fields" "$(printf '%s\n' "$out" | grep -F "$repo/sub"$'\t' | awk -F'\t' '{print NF}')" "3"
dir_mtime=$(stat -c %Y "$repo/sub")
got_mtime=$(printf '%s\n' "$out" | awk -F'\t' -v p="$repo/sub" '$2 == p { split($3, a, " "); print a[1]; exit }')
assert_eq "directory record uses real mtime" "$dir_mtime" "$got_mtime"

echo "== directory glyphs follow contained changes =="
assert_eq "modified directory has modified glyph" " M" "$(status_of "$out" "$repo/sub")"
assert_eq "modified file glyph shown by default" " M" "$(status_of "$out" "$repo/a.txt")"
assert_eq "untracked-only directory has untracked glyph" "??" "$(status_of "$out" "$repo/untracked")"
assert_eq "clean directory has clean glyph" "  " "$(status_of "$out" "$repo/clean")"
assert_eq "untracked root file has untracked glyph" "??" "$(status_of "$out" "$repo/extra.txt")"
assert_contains "default display contains status prefix" " M " "$out"

echo "== status can be hidden explicitly =="
out=$(run_filter FCB_GIT_SHOW_STATUS=0)
assert_not_contains "status hidden with option off" " M " "$out"
assert_contains "files still listed with status off" "$repo/a.txt" "$(printf '%s\n' "$out" | cut -f2)"

echo "== untracked option works from environment =="
out=$(run_filter FCB_GIT_UNTRACKED=0)
paths=$(printf '%s\n' "$out" | cut -f2)
assert_not_contains "untracked file hidden with env option" "$repo/extra.txt" "$paths"
assert_not_contains "untracked-only directory hidden with env option" "$repo/untracked" "$paths"
assert_contains "tracked directory still listed" "$repo/sub" "$paths"

echo "== navigation scans the new directory =="
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_MODE=widget FCB_COLOR=0 bash -c '
    bash "$FCB_BIN/../plugins/git/fcb-git-source" | bash "$FCB_BIN/../plugins/git/fcb-git-filter"' >/dev/null
reload_out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-reload" descend "$repo/sub")
assert_contains "descend returns reload action" "reload(" "$reload_out"
assert_contains "descend clears query" "clear-query" "$reload_out"
out=$(run_filter)
paths=$(printf '%s\n' "$out" | cut -f2)
assert_contains "new root file listed after descend" "$repo/sub/b.txt" "$paths"
assert_contains "new root nested directory listed after descend" "$repo/sub/deep" "$paths"
assert_not_contains "old root file excluded after descend" "$repo/a.txt" "$paths"
assert_eq "nested directory glyph propagates up" " M" "$(status_of "$out" "$repo/sub/deep")"
assert_eq "new root file glyph shown" " M" "$(status_of "$out" "$repo/sub/b.txt")"
reload_out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-reload" descend "$repo/sub/deep")
out=$(run_filter)
assert_contains "second descend lists deep file" "$repo/sub/deep/d.txt" "$(printf '%s\n' "$out" | cut -f2)"
assert_not_contains "descend skips file entry" "ignore" "$reload_out"

echo "== directories need visible existing files =="
empty_repo=$WORKDIR/emptyrepo
mkdir -p "$empty_repo/gone" "$empty_repo/hidden" "$empty_repo/keep"
printf 'gone\n' > "$empty_repo/gone/old.txt"
printf 'hidden\n' > "$empty_repo/hidden/.gitkeep"
printf 'keep\n' > "$empty_repo/keep/k.txt"
(git -C "$empty_repo" init -q &&
 git -C "$empty_repo" add . &&
 git -C "$empty_repo" -c user.name=Test -c user.email=test@example.com commit -qm init &&
 rm -f "$empty_repo/gone/old.txt")
tmp_empty=$(mktemp -d)
out=$(env FCB_SESSION_DIR="$tmp_empty" FCB_CWD="$empty_repo" FCB_WORD='' \
    FCB_BIN="$ROOT/scripts" FCB_MODE=widget FCB_COLOR=0 bash -c '
    bash "$FCB_BIN/../plugins/git/fcb-git-source" |
        bash "$FCB_BIN/../plugins/git/fcb-git-filter"')
paths=$(printf '%s\n' "$out" | cut -f2)
assert_not_contains "deleted-only directory not listed" "$empty_repo/gone" "$paths"
assert_contains "hidden directory listed when hidden is on" "$empty_repo/hidden" "$paths"
assert_contains "directory with visible file listed" "$empty_repo/keep" "$paths"
out=$(env FCB_SESSION_DIR="$tmp_empty" FCB_CWD="$empty_repo" FCB_WORD='' \
    FCB_SHOW_HIDDEN=0 FCB_BIN="$ROOT/scripts" FCB_MODE=widget FCB_COLOR=0 bash -c '
    bash "$FCB_BIN/../plugins/git/fcb-git-source" |
        bash "$FCB_BIN/../plugins/git/fcb-git-filter"')
paths=$(printf '%s\n' "$out" | cut -f2)
assert_not_contains "hidden-only directory not listed" "$empty_repo/hidden" "$paths"
assert_contains "visible directory still listed" "$empty_repo/keep" "$paths"
rm -rf "$tmp_empty"

echo "== command-line environment works with fcb =="
fake_bin=$HOME/fakebin
mkdir -p "$fake_bin"
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > "$FAKE_STDIN"
: > "$FAKE_OUT"
exit 130
FZF
chmod +x "$fake_bin/fzf"
: > "$HOME/cli-stdin"
(cd "$repo" && env -i PATH="$fake_bin:$PATH" HOME="$HOME" \
    FAKE_STDIN="$HOME/cli-stdin" FAKE_OUT="$HOME/cli-out" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_GIT_UNTRACKED=0 FCB_GIT_SHOW_STATUS=0 \
    bash "$ROOT/scripts/fcb" -p git . >/dev/null 2>&1) || true
out=$(cat "$HOME/cli-stdin")
assert_contains "env assignment keeps tracked file" "$repo/a.txt" "$out"
assert_not_contains "env assignment hides untracked file" "$repo/extra.txt" "$out"
assert_contains "env assignment keeps directory" "$repo/sub" "$out"
assert_not_contains "env assignment disables glyphs" " M " "$out"

: > "$HOME/cli-stdin2"
(cd "$repo" && env -i PATH="$fake_bin:$PATH" HOME="$HOME" \
    FAKE_STDIN="$HOME/cli-stdin2" FAKE_OUT="$HOME/cli-out" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_GIT_UNTRACKED=1 FCB_GIT_UNTRACKED=1 FCB_GIT_SHOW_STATUS=1 \
    bash "$ROOT/scripts/fcb" -p git . >/dev/null 2>&1) || true
out=$(cat "$HOME/cli-stdin2")
assert_contains "repeated env assignment shows untracked" "$repo/extra.txt" "$out"
assert_contains "repeated env assignment shows glyphs" " M " "$out"

echo "== command-line assignments in the widget =="
out=$(cd "$repo" && env -i PATH="$fake_bin:$PATH" HOME="$HOME" \
    FAKE_STDIN="$HOME/widget-stdin" FAKE_OUT="$HOME/widget-out" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" FCB_PLUGIN=git \
    bash -c '
        source "$1"
        READLINE_LINE="FCB_GIT_UNTRACKED=0 FCB_GIT_UNTRACKED=0 FCB_GIT_SHOW_STATUS=1 "
        READLINE_POINT=${#READLINE_LINE}
        fzf_complete_path
        printf "%s|%s" "${FCB_GIT_UNTRACKED-}" "${FCB_GIT_SHOW_STATUS-}"' _ "$SCRIPT" 2>/dev/null)
stdin=$(cat "$HOME/widget-stdin")
assert_contains "widget line assignment keeps tracked file" "$repo/a.txt" "$stdin"
assert_not_contains "widget line assignment hides untracked file" "$repo/extra.txt" "$stdin"
assert_contains "widget line assignment shows glyph" " M " "$stdin"
assert_eq "widget line assignments restore after completion" "1|1" "$out"

out=$(cd "$repo" && env -i PATH="$fake_bin:$PATH" HOME="$HOME" \
    FAKE_STDIN="$HOME/widget-stdin2" FAKE_OUT="$HOME/widget-out" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" FCB_PLUGIN=git \
    bash -c '
        source "$1"
        READLINE_LINE="FCB_GIT_UNTRACKED=1 FCB_GIT_UNTRACKED=1 FCB_GIT_SHOW_STATUS=1 "
        READLINE_POINT=${#READLINE_LINE}
        fzf_complete_path' _ "$SCRIPT" 2>/dev/null)
stdin=$(cat "$HOME/widget-stdin2")
assert_contains "widget repeated assignment shows untracked" "$repo/extra.txt" "$stdin"
assert_contains "widget repeated assignment shows glyph" " M " "$stdin"

out=$(cd "$repo" && env -i PATH="$fake_bin:$PATH" HOME="$HOME" \
    FAKE_STDIN="$HOME/widget-stdin3" FAKE_OUT="$HOME/widget-out" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" \
    bash -c '
        source "$1"
        READLINE_LINE="FCB_PLUGIN=git FCB_GIT_UNTRACKED=0 FCB_GIT_SHOW_STATUS=1 vim "
        READLINE_POINT=${#READLINE_LINE}
        fzf_complete_path
        printf "%s" "$FCB_PLUGIN"' _ "$SCRIPT" 2>/dev/null)
stdin=$(cat "$HOME/widget-stdin3")
assert_eq "widget plugin override restores after completion" "fs" "$out"
assert_contains "widget plugin override lists git files" "$repo/a.txt" "$stdin"
assert_not_contains "widget plugin override applies other line var" "$repo/extra.txt" "$stdin"

echo "== session does not leak config exports to child fcb =="
out=$(cd "$repo" && env -i PATH="$fake_bin:$PATH" HOME="$HOME" \
    FAKE_STDIN="$HOME/leak-stdin" FAKE_OUT="$HOME/leak-out" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" \
    bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path
        printf "%s|%s\n" "${FCB_CONFIG:+set}" "$(export -p | grep -c "^declare -x FCB_SOURCE=" || true)"
        PATH="'"$fake_bin"':$PATH" FAKE_STDIN="'"$HOME"'/leak-stdin2" FAKE_OUT="'"$HOME"'/leak-out" \
            FCB_GIT_UNTRACKED=0 "$2" -p git . >/dev/null 2>&1 || true' _ "$SCRIPT" "$ROOT/scripts/fcb" 2>/dev/null)
assert_eq "config stays set and hooks are not exported" "set|0" "$out"
stdin=$(cat "$HOME/leak-stdin2")
assert_contains "child fcb after widget uses git plugin" "$repo/a.txt" "$stdin"
assert_not_contains "child fcb hides untracked after widget" "$repo/extra.txt" "$stdin"

rm -rf "$tmp"
echo "$PASS $FAIL"
