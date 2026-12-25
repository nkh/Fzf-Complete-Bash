#!/usr/bin/env bash
# Git plugin: config entry, source, filter integration, toggle, bindings.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

command -v git >/dev/null 2>&1 || { echo "  SKIP  git not installed"; echo "0 0"; exit 0; }
repo=$WORKDIR/repo; mkdir -p "$repo/sub"
cd "$repo"
git init -q
printf 'tracked.txt\n' > tracked.txt
printf 'tracked sub\n' > sub/one.txt
printf 'ignored\n' > ignored.log
printf '*.log\n' > .gitignore
printf 'untracked\n' > extra.txt
git add tracked.txt sub/one.txt .gitignore
git -c user.name=Test -c user.email=test@example.com commit -qm init

tmp=$(mktemp -d)
run_src() {
    env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD="${1:-}" FCB_BIN="$ROOT/scripts" \
        bash "$ROOT/plugins/git/fcb-git-source"
}

echo "== plugin entry config =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=git \
      bash -c 'source "$1"; printf "%s|%s|%s|%s|%s" "$FCB_SOURCE" "$FCB_BINDINGS" "$FCB_FILTER" "$FCB_RESULT" "$FCB_BIND_GIT_UNTRACKED"' _ "$SCRIPT")
assert_contains "git entry sets source" "plugins/git/fcb-git-source" "$out"
assert_contains "git entry sets bindings" "plugins/git/fcb-git-bindings" "$out"
assert_contains "git entry sets git filter" "plugins/git/fcb-git-filter" "$out"
assert_contains "git entry keeps fs result" "plugins/fs/fcb-result-fs" "$out"
assert_contains "git defaults set untracked key" "alt-u" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=git FCB_BIND_GIT_UNTRACKED=alt-x \
      bash -c 'source "$1"; printf "%s" "$FCB_BIND_GIT_UNTRACKED"' _ "$SCRIPT")
assert_eq "environment wins over git default" "alt-x" "$out"

echo "== plugin name wins over local directory =="
localdir=$HOME/local-git-test; mkdir -p "$localdir/git"
out=$(cd "$localdir" && env -i PATH="$PATH" HOME="$HOME" \
      FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=git \
      bash -c 'source "$1"; printf "%s|%s" "$FCB_SOURCE" "$FCB_FILTER"' _ "$SCRIPT" 2>&1)
assert_contains "local git dir does not hide bundled git source" "plugins/git/fcb-git-source" "$out"
assert_contains "local git dir does not hide bundled git filter" "plugins/git/fcb-git-filter" "$out"
assert_not_contains "local git dir gives no plugin error" "plugin entry not found" "$out"
conf=$HOME/local-git-config
out=$(cd "$localdir" && env FCB_CONFIG="$conf" XDG_CONFIG_HOME="$HOME/.config" \
    bash "$ROOT/scripts/fcb-ctl" plugin git 2>&1)
assert_eq "plugin command accepts bundled git name in local git dir" "" "$out"
assert_contains "plugin command stores git name" "FCB_PLUGIN=git" "$(cat "$conf")"



echo "== fs plugin in an arbitrary directory =="
custom_fs=$HOME/anywhere/anyname
mkdir -p "$HOME/anywhere"
cp -R "$ROOT/plugins/fs" "$custom_fs"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN="$custom_fs" \
      bash -c 'source "$1"; printf "%s|%s|%s" "$FCB_SOURCE" "$FCB_BINDINGS" "$FCB_FS_DIR"' _ "$SCRIPT")
assert_contains "custom fs source resolved" "$custom_fs/fcb-source-fs" "$out"
assert_contains "custom fs bindings resolved" "$custom_fs/fcb-bindings-fs" "$out"
assert_contains "custom fs dir exported" "$custom_fs" "$out"
custom_tmp=$(mktemp -d)
out=$(cd "$repo" && env FCB_SESSION_DIR="$custom_tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
      FCB_FS_DIR="$custom_fs" bash -c '"$1/fcb-source-fs" | "$2/fcb-filter-fs"' _ "$custom_fs" "$custom_fs")
assert_contains "custom fs source lists file" "tracked.txt" "$out"
rm -rf "$custom_tmp"

echo "== git plugin copied with fs to arbitrary directory =="
plugins=$HOME/copied/plugins
mkdir -p "$plugins"
cp -R "$ROOT/plugins/fs" "$plugins/fs"
cp -R "$ROOT/plugins/git" "$plugins/git"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN="$plugins/git" \
      bash -c 'source "$1"; printf "%s|%s|%s|%s" "$FCB_SOURCE" "$FCB_BINDINGS" "$FCB_FILTER" "$FCB_FS_DIR"' _ "$SCRIPT")
assert_contains "copied git source resolved" "$plugins/git/fcb-git-source" "$out"
assert_contains "copied git filter resolved" "$plugins/git/fcb-git-filter" "$out"
assert_contains "copied git fs dir" "$plugins/fs" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_FS_DIR="$plugins/fs" bash "$plugins/git/fcb-git-bindings")
assert_contains "copied git bindings call copied state" "$plugins/git/fcb-git-state" "$out"
assert_contains "copied git bindings call copied fs" "$plugins/fs/fcb-list" "$out"

echo "== tracked and untracked =="
out=$(run_src '')
assert_contains "tracked file listed" "tracked.txt" "$out"
assert_not_contains "nested file outside current dir skipped" "sub/one.txt" "$out"
assert_contains "untracked file listed" "extra.txt" "$out"
assert_not_contains "ignored file skipped" "ignored.log" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    FCB_GITIGNORE=0 bash "$ROOT/plugins/git/fcb-git-source")
assert_contains "FCB_GITIGNORE=0 lists ignored untracked file" "ignored.log" "$out"
assert_eq "records are 3 fields" "3" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_contains "absolute path in field 2" "$repo/" "$(printf '%s\n' "$out" | cut -f2)"

echo "== core widget with git plugin =="
fake_bin=$HOME/fakebin; mkdir -p "$fake_bin"
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > "$FAKE_STDIN"
printf '%s\n' "$FAKE_OUT"
exit 0
FZF
chmod +x "$fake_bin/fzf"
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" FAKE_OUT="$repo/tracked.txt" FAKE_STDIN="$HOME/git-stdin" \
      FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=git FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path
        printf "%s|%s" "$READLINE_LINE" "$READLINE_POINT"' _ "$SCRIPT")
assert_contains "widget inserts git path" "cat tracked.txt " "$out"
assert_contains "widget stdin has tracked file" "tracked.txt" "$(cat "$HOME/git-stdin")"
assert_contains "widget stdin has untracked file" "extra.txt" "$(cat "$HOME/git-stdin")"

echo "== prefix and glob =="
out=$(run_src 'tr')
assert_contains "prefix matches tracked" "tracked.txt" "$out"
assert_not_contains "prefix skips extra" "extra.txt" "$out"
out=$(run_src '*.txt')
assert_contains "glob matches tracked" "tracked.txt" "$out"
out=$(run_src 'sub/')
assert_contains "subdir prefix matches" "sub/one.txt" "$out"
assert_not_contains "subdir prefix skips root" "tracked.txt" "$out"

echo "== works with default filter =="
filter_out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" FCB_MODE=widget \
    bash -c 'source "$FCB_BIN/lib/fcb-common.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash"; "$FCB_BIN/../plugins/git/fcb-git-source" | "$FCB_BIN/../plugins/fs/fcb-filter-fs"')
assert_contains "filter shows tracked file" "tracked.txt" "$filter_out"
assert_contains "filter shows untracked file" "extra.txt" "$filter_out"
assert_eq "filtered records are 3 fields" "3" "$(printf '%s\n' "$filter_out" | head -1 | awk -F'\t' '{print NF}')"

filter_out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" FCB_MODE=widget FCB_COLOR=0 FCB_SHOW_FULL_PATH=1 \
    bash -c 'source "$FCB_BIN/lib/fcb-common.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash"; "$FCB_BIN/../plugins/git/fcb-git-source" | "$FCB_BIN/../plugins/git/fcb-git-filter"')
names=$(printf '%s\n' "$filter_out" | cut -f1)
assert_not_contains "git display root skips nested file" "sub/one.txt" "$names"
assert_not_contains "git display has no absolute path" "$repo/" "$names"

env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-fs-state" set-root "$repo/sub"
filter_out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" FCB_MODE=widget FCB_COLOR=0 \
    bash -c 'source "$FCB_BIN/lib/fcb-common.bash"; source "$FCB_BIN/../plugins/fs/fcb-fs-defaults.bash"; "$FCB_BIN/../plugins/git/fcb-git-source" | "$FCB_BIN/../plugins/git/fcb-git-filter"')
names=$(printf '%s\n' "$filter_out" | cut -f1)
assert_contains "git display under root is relative to root" "one.txt" "$names"
assert_not_contains "git display under root has no sub prefix" "sub/one.txt" "$names"
assert_not_contains "git source skips files outside root" "tracked.txt" "$names"
assert_not_contains "git display under root has no absolute path" "$repo/" "$names"
env FCB_SESSION_DIR="$tmp" FCB_CWD="$repo" FCB_WORD='' FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-fs-state" set-root "$repo"

echo "== untracked toggle =="
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/git/fcb-git-state" toggle
assert_contains "toggle writes flag" "untracked=0" "$(cat "$tmp/git/state")"
out=$(run_src '')
assert_contains "tracked still listed" "tracked.txt" "$out"
assert_not_contains "untracked hidden after toggle" "extra.txt" "$out"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/git/fcb-git-state" toggle
out=$(run_src '')
assert_contains "untracked back after second toggle" "extra.txt" "$out"

echo "== outside repository =="
outdir=$WORKDIR/plain; mkdir -p "$outdir"
rm -f "$tmp/fs/state"
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$outdir" FCB_WORD='' FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/git/fcb-git-source"); rc=$?
assert_eq "outside repo exit 0" "0" "$rc"
assert_eq "outside repo empty list" "" "$out"

echo "== git bindings =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/git/fcb-git-bindings")
assert_contains "default bindings kept" "alt-s" "$out"
assert_contains "untracked toggle present" "fcb-git-state" "$out"
assert_contains "untracked action toggles" "toggle" "$out"
assert_contains "untracked reload uses fs list" "fs/fcb-list" "$out"
assert_contains "untracked label" "untracked" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_GIT_UNTRACKED='' bash "$ROOT/plugins/git/fcb-git-bindings")
assert_not_contains "empty untracked bind disables toggle" "untracked" "$out"

unset FCB_SESSION_DIR
rm -rf "$tmp"
echo "$PASS $FAIL"
