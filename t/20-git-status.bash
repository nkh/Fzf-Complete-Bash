#!/usr/bin/env bash
# git plugin status option: entry config, status source, coloured status filter, root.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

command -v git >/dev/null 2>&1 || { echo "  SKIP  git not installed"; echo "0 0"; exit 0; }
repo=$WORKDIR/repo; mkdir -p "$repo/sub"
cd "$repo"
git init -q
printf 'clean\n' > clean.txt
printf 'modified\n' > modified.txt
printf 'added\n' > added.txt
printf 'deleted\n' > deleted.txt
printf 'nested\n' > sub/nested.txt
printf '*.log\n' > .gitignore
printf '*.tmp\n' > sub/.gitignore
git add clean.txt modified.txt deleted.txt sub/nested.txt .gitignore sub/.gitignore
git -c user.name=Test -c user.email=test@example.com commit -qm init
printf 'changed\n' >> modified.txt
printf 'changed\n' >> sub/nested.txt
printf 'staged\n' > added.txt
git add added.txt
rm deleted.txt
printf 'untracked\n' > extra.txt
printf 'ignored\n' > ignored.log
printf 'ignored\n' > sub/temp.tmp
cd "$WORKDIR"

tmp=$(mktemp -d)
run_filter() {
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
        FCB_MODE=widget FCB_GIT_SHOW_STATUS=1 "$@" bash -c '
        bash "$FCB_BIN/../plugins/git/fcb-git-source" |
            bash "$FCB_BIN/../plugins/git/fcb-git-filter"'
}
status_of() {
    printf '%s\n' "$1" | awk -F'\t' -v p="$2" '$2 == p { print substr($1, 1, 2); exit }'
}

echo "== entry config ==="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=git FCB_GIT_SHOW_STATUS=1 \
      bash -c 'source "$1"; printf "%s|%s|%s|%s|%s|%s|%s|%s" "$FCB_SOURCE" "$FCB_FILTER" "$FCB_RESULT" "$FCB_BINDINGS" "$FCB_PREVIEW_COMMAND" "$FCB_GIT_SHOW_STATUS" "$FCB_GIT_SHOW_CLEAN" "$FCB_GIT_UNTRACKED"' _ "$SCRIPT")
assert_contains "git entry sets source" "plugins/git/fcb-git-source" "$out"
assert_contains "git entry sets filter" "plugins/git/fcb-git-filter" "$out"
assert_contains "git entry keeps fs result" "plugins/fs/fcb-result-fs" "$out"
assert_contains "git entry uses git bindings" "plugins/git/fcb-git-bindings" "$out"
assert_contains "git entry keeps fs preview" "plugins/fs/fcb-preview" "$out"
assert_contains "git entry sets status option" "1" "$out"
assert_contains "git default lists clean files" "1" "$out"
assert_contains "git default includes untracked" "1" "$out"

echo "== source records and status map =="
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" FCB_GIT_SHOW_STATUS=1 \
    bash "$ROOT/plugins/git/fcb-git-source")
assert_eq "status records are 3 fields" "3" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_contains "clean file listed" "clean.txt" "$out"
assert_contains "modified file listed" "modified.txt" "$out"
assert_contains "staged added file listed" "added.txt" "$out"
assert_contains "deleted file listed" "deleted.txt" "$out"
assert_contains "untracked file listed" "extra.txt" "$out"
assert_not_contains "ignored file skipped" "ignored.log" "$out"
assert_not_contains "subdir entry not listed at root" "sub/nested.txt" "$out"
assert_contains "status map written" " M" "$(cat "$tmp/git/status")"
assert_contains "status map has untracked" "??" "$(cat "$tmp/git/status")"
assert_contains "status map has added" "A " "$(cat "$tmp/git/status")"
assert_contains "status map has deleted" " D" "$(cat "$tmp/git/status")"

echo "== untracked option =="
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" FCB_GIT_SHOW_STATUS=1 \
    FCB_GIT_UNTRACKED=0 bash "$ROOT/plugins/git/fcb-git-source")
assert_not_contains "untracked hidden with option off" "extra.txt" "$out"
assert_contains "tracked kept with option off" "clean.txt" "$out"

echo "== filter status column without colour =="
out=$(run_filter FCB_COLOR=0)
assert_eq "filtered records are 3 fields" "3" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_eq "clean status" "  " "$(status_of "$out" "$repo/clean.txt")"
assert_eq "modified status" " M" "$(status_of "$out" "$repo/modified.txt")"
assert_eq "added status" "A " "$(status_of "$out" "$repo/added.txt")"
assert_eq "deleted status" " D" "$(status_of "$out" "$repo/deleted.txt")"
assert_eq "untracked status" "??" "$(status_of "$out" "$repo/extra.txt")"
assert_contains "display keeps file name" "clean.txt" "$out"

out=$(run_filter FCB_COLOR=0 FCB_SHOW_FULL_PATH=1)
names=$(printf '%s\n' "$out" | cut -f1)
assert_contains "display stays relative to root" "clean.txt" "$names"
assert_not_contains "display has no full path" "$repo/" "$names"

echo "== filter colour =="
out=$(run_filter FCB_COLOR=1)
assert_contains "coloured status has ANSI" $'\033[' "$out"
assert_contains "untracked coloured yellow" $'\033[33m??\033[0m' "$out"
assert_contains "added coloured green" $'\033[32mA \033[0m' "$out"
assert_contains "deleted coloured red" $'\033[31m D\033[0m' "$out"

echo "== show clean option =="
out=$(run_filter FCB_COLOR=0 FCB_GIT_SHOW_CLEAN=0)
assert_not_contains "clean file hidden when disabled" "clean.txt" "$out"
assert_contains "changed file still listed" "modified.txt" "$out"

echo "== cwd subdir title and relative names =="
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo/sub" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_COLOR=0 FCB_GIT_SHOW_STATUS=1 FCB_MODE=widget FCB_PATH_WIDTH=200 FCB_PREVIEW='--preview-window=right:50%:wrap' \
    bash -c 'source "$FCB_BIN/lib/fcb-common.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash";
        "$FCB_BIN/../plugins/git/fcb-git-source" | "$FCB_BIN/../plugins/git/fcb-git-filter"')
names=$(printf '%s\n' "$out" | cut -f1)
assert_contains "cwd subdir lists nested file" "nested.txt" "$names"
assert_not_contains "cwd subdir honors current gitignore" "temp.tmp" "$names"
assert_not_contains "cwd subdir has no full path" "$repo/" "$names"
assert_eq "title shows cwd not repo root" "$repo/sub" "$(cat "$tmp/fs/title")"

rm -f "$tmp/fs/state"
echo "== honours filesystem root after navigation =="
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-fs-state" set-root "$repo/sub"
out=$(run_filter FCB_COLOR=0 FCB_PATH_WIDTH=200)
assert_contains "subdir file listed under root" "nested.txt" "$out"
assert_not_contains "root file excluded under subdir root" "clean.txt" "$out"
assert_eq "subdir modified status" " M" "$(status_of "$out" "$repo/sub/nested.txt")"
assert_eq "title shows current scan root" "$repo/sub" "$(cat "$tmp/fs/title")"
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-fs-state" set-root "$repo" >/dev/null

echo "== navigation uses the repository of the new root =="
other=$WORKDIR/other; mkdir -p "$other"
cd "$other"
git init -q
printf 'other\n' > other.txt
git add other.txt
git -c user.name=Test -c user.email=test@example.com commit -qm init
cd "$WORKDIR"
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-fs-state" set-root "$other" >/dev/null
out=$(run_filter FCB_COLOR=0 FCB_PATH_WIDTH=200)
assert_contains "navigation lists new root repo file" "other.txt" "$out"
assert_not_contains "navigation ignores cwd repo file" "clean.txt" "$out"
assert_eq "navigation title shows new root" "$other" "$(cat "$tmp/fs/title")"
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-fs-state" set-root "$repo" >/dev/null

echo "== plugin can be selected =="
conf=$HOME/git-config
out=$(env FCB_CONFIG="$conf" XDG_CONFIG_HOME="$HOME/.config" \
    bash "$ROOT/scripts/fcb-ctl" plugin git 2>&1)
assert_eq "plugin git is silent" "" "$out"
assert_contains "config has git plugin" "FCB_PLUGIN=git" "$(cat "$conf")"
out=$(env FCB_CONFIG="$conf" bash "$ROOT/scripts/fcb-ctl" check-config 2>&1)
assert_contains "git check-config ok" "config ok" "$out"

echo "== copied plugin works from another directory =="
plugins=$HOME/copied/plugins
mkdir -p "$plugins"
cp -R "$ROOT/plugins/fs" "$plugins/fs"
cp -R "$ROOT/plugins/git" "$plugins/git"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
      FCB_PLUGIN="$plugins/git" \
      bash -c 'source "$1"; printf "%s|%s|%s" "$FCB_SOURCE" "$FCB_FILTER" "$FCB_FS_DIR"' _ "$SCRIPT")
assert_contains "copied git source" "$plugins/git/fcb-git-source" "$out"
assert_contains "copied git filter" "$plugins/git/fcb-git-filter" "$out"
assert_contains "copied git uses sibling fs" "$plugins/fs" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
