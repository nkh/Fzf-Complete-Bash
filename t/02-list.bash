#!/usr/bin/env bash
# Default source: 3-field records, find pruning, prefix and glob rules.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p sub/deep .git node_modules web/node_modules web/dist ignored_dir keep .hidden_dir
touch a.txt b.log .hidden sub/deep/c.txt .git/config node_modules/x.js web/node_modules/y.js
mkdir -p web/dist
touch web/app.js web/a.min.js web/a.o web/node_modules/y.js web/dist/z.js
touch ignored_dir/z ignored_dir/inner secret.log neg.log visible.txt skip.o
printf 'secret.log\n*.log\n!neg.log\nignored_dir/\n!keep\n# comment\n' > .gitignore

echo "== 3-field source records =="
t=$(source_records ''); line=$(head -1 "$t/out")
assert_eq "3 fields" "3" "$(printf '%s' "$line" | awk -F'\t' '{print NF}')"
assert_eq "empty display field" "" "$(printf '%s' "$line" | cut -f1)"
assert_contains "path is absolute" "$WORKDIR/" "$(printf '%s' "$line" | cut -f2)"
assert_eq "data has mtime size kind" "3" "$(printf '%s' "$line" | cut -f3 | awk '{print NF}')"
rm -rf "$t"
echo "== filter display for dirs =="
t=$(scan FCB_COLOR=0 -- '')
assert_contains "dirs get trailing slash in display" "sub/" "$(cut -f1 "$t/out")"
rm -rf "$t"

echo "== depth one by default =="
t=$(scan -- ''); out=$(paths "$t")
assert_contains "top file" "a.txt" "$out"
assert_not_contains "no depth 2" "deep/c.txt" "$out"
assert_contains "dir listed" "sub" "$out"
rm -rf "$t"
t=$(scan FCB_SCAN_SUBDIRS=1 FCB_SUBDIRS_DEPTH=2 -- ''); out=$(paths "$t")
assert_contains "deep dir listed" "sub/deep" "$out"
assert_not_contains "no depth 3" "c.txt" "$out"
rm -rf "$t"

echo "== literal prefix and glob prefix =="
t=$(scan -- 'a'); out=$(paths "$t")
assert_eq "prefix matches only a.txt" "a.txt" "$out"
rm -rf "$t"
t=$(scan -- '*.txt'); out=$(paths "$t")
assert_contains "glob matches a.txt" "a.txt" "$out"
assert_not_contains "glob skips non-matching" "b.log" "$out"
rm -rf "$t"
t=$(scan -- 'a.?xt'); out=$(paths "$t")
assert_eq "glob without star matches exactly" "a.txt" "$out"
rm -rf "$t"
t=$(scan FCB_SHOW_HIDDEN=0 -- '*'); out=$(paths "$t")
assert_contains "glob shows hidden when hidden off" ".hidden" "$out"
rm -rf "$t"

echo "== hidden rule =="
t=$(scan FCB_SHOW_HIDDEN=0 -- ''); out=$(paths "$t")
assert_not_contains "hidden pruned" ".hidden" "$out"
assert_not_contains "hidden dir pruned" ".hidden_dir" "$out"
rm -rf "$t"
t=$(scan FCB_SHOW_HIDDEN=0 -- '.'); out=$(paths "$t")
assert_contains "dot prefix shows hidden" ".hidden" "$out"
rm -rf "$t"

echo "== junk, exclude, gitignore, sets =="
t=$(scan FCB_IGNORE_JUNK=1 FCB_GITIGNORE=1 FCB_EXCLUDE='*.o' -- ''); out=$(paths "$t")
assert_not_contains ".git dir pruned" ".git/config" "$out"
assert_eq ".git entry pruned" "0" "$(printf '%s\n' "$out" | grep -cx '\.git' || true)"
assert_not_contains "node_modules pruned" "node_modules" "$out"
assert_not_contains "gitignore file pruned" "secret.log" "$out"
assert_not_contains "gitignore glob pruned" "b.log" "$out"
assert_contains "gitignore negation kept" "neg.log" "$out"
assert_not_contains "gitignore dir pruned" "ignored_dir" "$out"
assert_not_contains "user exclude pruned" "skip.o" "$out"
assert_contains "visible kept" "visible.txt" "$out"
assert_contains "keep kept" "keep" "$out"
rm -rf "$t"
mkdir -p nested_gi
touch nested_gi/keep.txt nested_gi/drop.tmp
printf '*.tmp\n' > nested_gi/.gitignore
t=$(scan FCB_SCAN_SUBDIRS=1 FCB_SUBDIRS_DEPTH=2 FCB_IGNORE_JUNK=0 FCB_GITIGNORE=1 -- ''); out=$(paths "$t")
assert_not_contains "nested gitignore pruned" "nested_gi/drop.tmp" "$out"
assert_contains "nested gitignore keeps other file" "nested_gi/keep.txt" "$out"
rm -rf "$t"
t=$(scan FCB_IGNORE_JUNK=0 FCB_GITIGNORE=0 -- ''); out=$(paths "$t")
assert_contains "junk off keeps .git" ".git" "$out"
assert_contains "gitignore off keeps secret.log" "secret.log" "$out"
rm -rf "$t"
t=$(scan FCB_SCAN_SUBDIRS=1 FCB_SUBDIRS_DEPTH=2 FCB_IGNORE_JUNK=0 FCB_GITIGNORE=0 \
    FCB_FILTER_SETS_ACTIVE=web FCB_FILTER_SET_web='node_modules, dist, *.min.js' -- ''); out=$(paths "$t")
assert_not_contains "active set dir pruned" "web/node_modules" "$out"
assert_not_contains "active set second dir pruned" "web/dist" "$out"
assert_not_contains "active set glob pruned" "web/a.min.js" "$out"
assert_contains "active set keeps other files" "web/app.js" "$out"
rm -rf "$t"
t=$(scan FCB_SCAN_SUBDIRS=1 FCB_SUBDIRS_DEPTH=2 FCB_IGNORE_JUNK=0 FCB_GITIGNORE=0 \
    FCB_FILTER_SET_web='node_modules, dist, *.min.js' -- ''); out=$(paths "$t")
assert_contains "inactive set keeps node_modules" "web/node_modules" "$out"
rm -rf "$t"

echo "== find type =="
t=$(scan FCB_FIND_TYPE=f -- ''); out=$(paths "$t")
assert_not_contains "f only no dir" "sub" "$out"
assert_contains "f only file" "a.txt" "$out"
rm -rf "$t"
t=$(scan FCB_FIND_TYPE=d -- ''); out=$(paths "$t")
assert_contains "d only dir" "sub" "$out"
assert_not_contains "d only no file" "a.txt" "$out"
rm -rf "$t"

echo "== source error paths =="
rc=0
env FCB_SESSION_DIR="$(mktemp -d)" FCB_CWD=/no/such/dir FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-source-fs" >/dev/null 2>&1 || rc=$?
assert_eq "missing root exits 1" "1" "$rc"
rc=0
env FCB_SESSION_DIR="$(mktemp -d)" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/fs/fcb-source-fs" extra >/dev/null 2>&1 || rc=$?
assert_eq "extra arg exits 2" "2" "$rc"

echo "$PASS $FAIL"
