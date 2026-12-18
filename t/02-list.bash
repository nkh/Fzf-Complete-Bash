#!/usr/bin/env bash
# One find: depth, hidden, prefix, junk/exclude/gitignore prune, type filter.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p sub/deep .git node_modules web/node_modules web/dist ignored_dir keep .hidden_dir
touch a.txt b.log .hidden sub/deep/c.txt .git/config node_modules/x.js web/node_modules/y.js
mkdir -p web/dist
touch web/app.js web/a.min.js web/a.o web/node_modules/y.js web/dist/z.js
touch ignored_dir/z ignored_dir/inner secret.log neg.log visible.txt skip.o
printf 'secret.log\n*.log\n!neg.log\nignored_dir/\n!keep\n# comment\n' > .gitignore

paths() { cut -f4 "$1/entries" | sed "s|^$WORKDIR/||" | sort; }

echo "== depth one by default =="
t=$(scan -- ''); out=$(paths "$t")
assert_contains "top file" "a.txt" "$out"
assert_not_contains "no depth 2" "deep/c.txt" "$out"
assert_contains "dir listed" "sub" "$out"
rm -rf "$t"

echo "== deep scan =="
t=$(scan SCAN=1 DEPTH=2 -- ''); out=$(paths "$t")
assert_contains "depth 2 file" "sub/deep" "$out"
assert_not_contains "no depth 3" "c.txt" "$out"
rm -rf "$t"

echo "== prefix in find =="
t=$(scan -- 'a'); out=$(paths "$t")
assert_eq "prefix matches only a.txt" "a.txt" "$out"
rm -rf "$t"

echo "== hidden =="
t=$(scan HIDDEN=0 -- ''); out=$(paths "$t")
assert_not_contains "hidden pruned" ".hidden" "$out"
assert_not_contains "hidden dir pruned" ".hidden_dir" "$out"
rm -rf "$t"
t=$(scan HIDDEN=0 -- '.'); out=$(paths "$t")
assert_contains "dot prefix shows hidden" ".hidden" "$out"
rm -rf "$t"

echo "== junk, exclude, gitignore prune in find =="
t=$(scan FZF_COMPLETE_IGNORE_JUNK=1 FZF_COMPLETE_GITIGNORE=1 FZF_COMPLETE_EXCLUDE='*.o' -- '')
out=$(paths "$t")
assert_not_contains ".git pruned" ".git/" "$out"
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
t=$(scan FZF_COMPLETE_IGNORE_JUNK=0 FZF_COMPLETE_GITIGNORE=0 -- '')
out=$(paths "$t")
assert_contains "junk off keeps .git" ".git" "$out"
assert_contains "gitignore off keeps secret.log" "secret.log" "$out"
rm -rf "$t"

echo "== named filter sets prune in find =="
t=$(scan SCAN=1 DEPTH=2 FZF_COMPLETE_IGNORE_JUNK=0 FZF_COMPLETE_GITIGNORE=0 \
    FZF_COMPLETE_FILTER_SETS_ACTIVE=web FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js' -- '')
out=$(paths "$t")
assert_not_contains "active set dir pruned" "web/node_modules" "$out"
assert_not_contains "active set second dir pruned" "web/dist" "$out"
assert_not_contains "active set glob pruned" "web/a.min.js" "$out"
assert_contains "active set keeps other files" "web/app.js" "$out"
assert_contains "active set keeps non-matching" "web/a.o" "$out"
rm -rf "$t"
t=$(scan SCAN=1 DEPTH=2 FZF_COMPLETE_IGNORE_JUNK=0 FZF_COMPLETE_GITIGNORE=0 \
    FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js' -- '')
out=$(paths "$t")
assert_contains "inactive set keeps node_modules" "web/node_modules" "$out"
assert_contains "inactive set keeps min.js" "web/a.min.js" "$out"
rm -rf "$t"

echo "== custom source replaces find =="
t=$(scan FZF_COMPLETE_SOURCE="printf '1000\\t10\\tf\\tcustom_only_file\\n'" -- '')
out=$(paths "$t")
assert_eq "custom source only" "custom_only_file" "$out"
rm -rf "$t"

echo "== find type =="
t=$(scan FZF_COMPLETE_FIND_TYPE=f -- ''); out=$(paths "$t")
assert_not_contains "f only no dir" "sub" "$out"
assert_contains "f only file" "a.txt" "$out"
rm -rf "$t"

echo "== five plain fields =="
t=$(scan -- ''); line=$(head -1 "$t/entries")
assert_eq "5 fields" "5" "$(printf '%s' "$line" | awk -F'\t' '{print NF}')"
assert_not_contains "entries are plain" $'\033' "$(cat "$t/entries")"
assert_contains "record has kind" $'\t' "$line"
rm -rf "$t"

echo "$PASS $FAIL"
