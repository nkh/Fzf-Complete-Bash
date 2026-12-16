#!/usr/bin/env bash
# Named filter sets + native .gitignore:
#  - set definitions (FZF_COMPLETE_FILTER_SET_<NAME>) become the setdefs table
#  - the record-level exclude engine drops records matching enabled set
#    patterns, the degenerate FZF_COMPLETE_EXCLUDE var, or applicable
#    .gitignore rules (works outside git; negations honored; deeper files win)
#  - alt-e cycles the active set selection; chips land in the status strip
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p web/node_modules web/dist py/__pycache__ keep
touch a.o web/app.js web/node_modules/x.js web/dist/y.js py/c.pyc py/__pycache__/z.pyc keep/inner.txt

TMP=$(mktemp -d)
_fzf_complete_exclude_engine > "$TMP/engine.sh"
chmod +x "$TMP/engine.sh"

echo "== setdefs table from environment =="
export FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js'
export FZF_COMPLETE_FILTER_SET_python='__pycache__, *.pyc'
export FZF_COMPLETE_FILTER_SET_badname='ok'    # valid: hyphen allowed
unset FZF_COMPLETE_FILTER_SET_badname
_fzf_complete_write_set_defs "$TMP/setdefs"
assert_eq "two sets defined" "2" "$(wc -l < "$TMP/setdefs")"
assert_contains "web set listed" "web" "$(cat "$TMP/setdefs")"
assert_contains "python set listed" "python" "$(cat "$TMP/setdefs")"

echo "== valid_sets filters names =="
assert_eq "valid names kept" "web python" "$(_fzf_complete_valid_sets "web nope python" "$TMP/setdefs")"
assert_eq "garbage dropped" "web" "$(_fzf_complete_valid_sets "web 'x;y'" "$TMP/setdefs")"

records=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)

echo "== engine: named set excludes the tree and its contents =="
records=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
# depth-2 scan so nested entries (web/app.js, node_modules contents) exist
records=$(FZF_COMPLETE_SCAN_SUBDIRS=1 FZF_COMPLETE_SUBDIRS_DEPTH=3 _fzf_complete_discover "$WORKDIR" | _fzf_complete_clean_records "$WORKDIR" | _fzf_complete_sort)
out=$(printf '%s\n' "$records" | "$TMP/engine.sh" "$WORKDIR" "web" "$TMP/setdefs" 1)
assert_not_contains "node_modules tree dropped" "node_modules" "$out"
assert_not_contains "dist tree dropped" "dist/" "$out"
assert_contains "keep survives" "keep" "$out"
assert_contains "a.o survives (web only)" "a.o" "$out"
assert_contains "app.js survives" "app.js" "$out"

echo "== engine: sets compose additively =="
out=$(printf '%s\n' "$records" | "$TMP/engine.sh" "$WORKDIR" "web python" "$TMP/setdefs" 2)
assert_not_contains "pyc dropped" ".pyc" "$out"
assert_not_contains "__pycache__ dropped" "__pycache__" "$out"
assert_not_contains "node_modules dropped" "node_modules" "$out"

echo "== engine: degenerate FZF_COMPLETE_EXCLUDE var =="
out=$(printf '%s\n' "$records" | FZF_COMPLETE_EXCLUDE='*.o' "$TMP/engine.sh" "$WORKDIR" "" "$TMP/setdefs" 2)
assert_not_contains "single-var excludes" "a.o" "$out"
assert_contains "rest survives" "app.js" "$out"

echo "== engine: no rules = passthrough =="
out=$(printf '%s\n' "$records" | FZF_COMPLETE_GITIGNORE=0 "$TMP/engine.sh" "$WORKDIR" "" "$TMP/setdefs" 1)
assert_eq "passthrough count" "$(printf '%s\n' "$records" | wc -l)" "$(printf '%s\n' "$out" | wc -l)"

echo "== native .gitignore outside git =="
printf 'ignored_dir/\nsecret.txt\n' > .gitignore
mkdir -p ignored_dir
touch ignored_dir/deep.txt secret.txt visible.txt
records=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
out=$(printf '%s\n' "$records" | FZF_COMPLETE_GITIGNORE=1 "$TMP/engine.sh" "$WORKDIR" "" "$TMP/setdefs" 2)
assert_not_contains "gitignore dir excluded" "ignored_dir" "$out"
assert_not_contains "gitignore file excluded" "secret.txt" "$out"
assert_contains "visible survives" "visible.txt" "$out"
out=$(printf '%s\n' "$records" | FZF_COMPLETE_GITIGNORE=0 "$TMP/engine.sh" "$WORKDIR" "" "$TMP/setdefs" 2)
assert_contains "gitignore off keeps" "secret.txt" "$out"

echo "== .gitignore negation re-includes =="
printf '/*.txt\n!visible.txt\n' > .gitignore
records=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
out=$(printf '%s\n' "$records" | "$TMP/engine.sh" "$WORKDIR" "" "$TMP/setdefs" 1)
assert_not_contains "root txt excluded" "secret.txt" "$out"
assert_contains "negated re-included" "visible.txt" "$out"

echo "== deeper .gitignore wins =="
printf 'visible.txt\n' > keep/.gitignore
records=$(_fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort)
out=$(printf '%s\n' "$records" | "$TMP/engine.sh" "$WORKDIR" "" "$TMP/setdefs" 2)
assert_not_contains "deeper gitignore excludes" "inner.txt" "$out"

echo "== 32-pattern cap warns =="
pats=$(printf 'p%d,' {1..40})
export FZF_COMPLETE_FILTER_SET_big="$pats"
_fzf_complete_write_set_defs "$TMP/setdefs"
err=$(printf '%s\n' "$records" | "$TMP/engine.sh" "$WORKDIR" "big" "$TMP/setdefs" 1 2>&1 >/dev/null)
assert_contains "cap warning" "capped at 32" "$err"
unset FZF_COMPLETE_FILTER_SET_big

echo "== sets cycle action (reload-script semantics) =="
SETS=''
all_sets="web python"
for s in $all_sets; do
  case " $SETS " in *" $s "*) ;; *) SETS="$SETS${SETS:+ }$s"; found=1; break ;; esac
done
assert_eq "cycle adds first set" "web" "$SETS"
found=''
for s in $all_sets; do
  case " $SETS " in *" $s "*) ;; *) SETS="$SETS${SETS:+ }$s"; found=1; break ;; esac
done
assert_eq "cycle adds second set" "web python" "$SETS"
found=''
for s in $all_sets; do
  case " $SETS " in *" $s "*) ;; *) SETS="$SETS${SETS:+ }$s"; found=1; break ;; esac
done
if [[ -z ${found:-} ]]; then SETS=''; fi
assert_eq "all active -> clear" "" "$SETS"

rm -rf -- "$TMP"
echo "$PASS $FAIL"
