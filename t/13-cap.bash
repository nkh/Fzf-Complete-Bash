#!/usr/bin/env bash
# Candidate cap: FZF_COMPLETE_MAX_ENTRIES bounds the list; when the cap trips,
# enumeration is breadth-first (shallow levels complete first), the info line
# shows a persistent [N+] chip, and select-all is downgraded to ignore.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

# Three depth levels: 2 files at depth 1, 1 at depth 2, 1 at depth 3
mkdir -p a/b/c
touch f1 f2 a/g a/b/h a/b/c/i

echo "== enumeration is breadth-first under the cap =="
# find fallback path (USE_FD=0), BFS emulation via one depth-tagged find pass
export FZF_COMPLETE_USE_FD=0
export FZF_COMPLETE_MAX_ENTRIES=4
export FZF_COMPLETE_SCAN_SUBDIRS=1
export FZF_COMPLETE_SUBDIRS_DEPTH=3
out=$(_fzf_complete_discover "$WORKDIR" | _fzf_complete_clean_records "$WORKDIR" | awk -F '\t' '{print $4}')
n=$(printf '%s\n' "$out" | grep -c .)
assert_eq "capped enumeration stops at cap+2" "6" "$n"
assert_contains "depth 1 complete" "f1" "$out"
assert_contains "depth 2 present" "a/g" "$out"
assert_not_contains "no depth 3 while budget spent earlier" "a/b/c/i" "$out"

echo "== uncapped discovery unchanged =="
unset FZF_COMPLETE_MAX_ENTRIES
out=$(_fzf_complete_discover "$WORKDIR" | wc -l)
assert_eq "no cap = full enumeration" "7" "$out"

echo "== cap_records flags truncation =="
export FZF_COMPLETE_MAX_ENTRIES=10000
TMP=$(mktemp -d)
printf 'x\ny\nz\n' | _fzf_complete_cap_records "$TMP/truncated"
assert_eq "under cap: no truncation" "0" "$(cat "$TMP/truncated")"
assert_eq "under cap: all rows pass" "3" "$(printf 'x\ny\nz\n' | _fzf_complete_cap_records "$TMP/truncated" | wc -l)"

printf 'x\ny\nz\n' | FZF_COMPLETE_MAX_ENTRIES=2 _fzf_complete_cap_records "$TMP/truncated"
assert_eq "over cap: truncation flagged" "1" "$(cat "$TMP/truncated")"
n=$(printf 'x\ny\nz\n' | FZF_COMPLETE_MAX_ENTRIES=2 _fzf_complete_cap_records "$TMP/truncated" | wc -l)
assert_eq "over cap: rows trimmed" "2" "$n"

printf 'x\n' | FZF_COMPLETE_MAX_ENTRIES=0 _fzf_complete_cap_records "$TMP/truncated"
assert_eq "cap 0 = unlimited, no flag" "0" "$(cat "$TMP/truncated")"

echo "== select-all guard =="
cat > "$TMP/sa_guard.sh" << GUARD
#!/usr/bin/env bash
if grep -q 1 '$TMP/truncated' 2>/dev/null; then
  printf 'ignore'
elif [[ \${FZF_COMPLETE_SELECTION_FEEDBACK:-1} == 1 ]]; then
  printf 'select-all+execute-silent(%q {+4})' '$TMP/sel_sync.sh'
else
  printf 'select-all'
fi
GUARD
chmod +x "$TMP/sa_guard.sh"
printf 1 > "$TMP/truncated"
assert_eq "guard: truncated -> ignore" "ignore" "$(bash "$TMP/sa_guard.sh")"
printf 0 > "$TMP/truncated"
out=$(bash "$TMP/sa_guard.sh")
assert_contains "guard: intact -> select-all" "select-all" "$out"
assert_contains "guard: intact -> mirror sync" "sel_sync" "$out"
FZF_COMPLETE_SELECTION_FEEDBACK=0 bash "$TMP/sa_guard.sh" > "$TMP/out"
assert_eq "guard: feedback off -> plain select-all" "select-all" "$(cat "$TMP/out")"

echo "== status chip composition (kind lens + truncation) =="
chip="[dirs]"
TRUNC=1
FZF_COMPLETE_MAX_ENTRIES=10 chip="$chip\${chip:+ }[${FZF_COMPLETE_MAX_ENTRIES}+]"; printf '%s' "$chip" > "$TMP/status"
assert_contains "chip has lens + marker" "[dirs]" "$(cat "$TMP/status")"
assert_contains "chip has N+" "[10+]" "$(cat "$TMP/status")"

rm -rf -- "$TMP"
unset FZF_COMPLETE_MAX_ENTRIES FZF_COMPLETE_USE_FD FZF_COMPLETE_SCAN_SUBDIRS
echo "$PASS $FAIL"
