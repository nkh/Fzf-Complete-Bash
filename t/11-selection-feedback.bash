#!/usr/bin/env bash
# Selection feedback in the info line:
#  - info script renders prompt + counts + "· sel N · SIZE" when a selection
#    mirror exists, and drops the segment when the selection is empty
#  - the selset mirror is pruned on reload to paths still listed
#  - select-all over an oversized list leaves the literal {+4}, which marks
#    the size total as unknown
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo hello > a.txt
mkdir -p sub
echo world > sub/b.txt

TMP=$(mktemp -d)
# Build a fixture entries file (mtime size kind path) and a mirror of marked paths
printf '100\t10\tf\t%s/a.txt\n'   "$WORKDIR" > "$TMP/entries"
printf '200\t2048\td\t%s/sub\n'   "$WORKDIR" >> "$TMP/entries"
printf '300\t1048576\tf\t%s/sub/b.txt\n' "$WORKDIR" >> "$TMP/entries"
printf '%s/a.txt\n%s/sub/b.txt\n' "$WORKDIR" "$WORKDIR" > "$TMP/selset"
printf 'mytitle' > "$TMP/prompt"
: > "$TMP/status"

_fzf_complete_info_script "$TMP" > "$TMP/info_cmd.sh"
chmod +x "$TMP/info_cmd.sh"

echo "== info line with selection =="
out=$(FZF_POS=2 FZF_MATCH_COUNT=3 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=2 bash "$TMP/info_cmd.sh")
assert_contains "selection count shown" "sel 2" "$out"
assert_contains "selection size summed" "1.0M" "$out"   # 10 + 1048576 ≈ 1.0M
assert_contains "path title shown" "mytitle" "$out"
assert_contains "counts shown" "2/3 (3)" "$out"

echo "== info line: no selection, no segment =="
out=$(FZF_POS=1 FZF_MATCH_COUNT=3 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=0 bash "$TMP/info_cmd.sh")
assert_not_contains "no sel segment" "sel " "$out"
assert_contains "counts still shown" "1/3 (3)" "$out"

echo "== info line: unknown size after oversized select-all =="
printf '%s/a.txt\n' "$WORKDIR" > "$TMP/selset"
: > "$TMP/selall"
out=$(FZF_POS=1 FZF_MATCH_COUNT=3 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=1 bash "$TMP/info_cmd.sh")
assert_contains "unknown size shown" "sel 1 · ?" "$out"

echo "== selset mirror pruning (paths still listed survive a reload) =="
printf '%s/a.txt\n%s/gone.txt\n' "$WORKDIR" "$WORKDIR" > "$TMP/selset"
awk -F '\t' 'NR==FNR { ok[$4]=1; next } ($0 in ok)' "$TMP/entries" "$TMP/selset" > "$TMP/selset.n" \
  && mv "$TMP/selset.n" "$TMP/selset"
assert_eq "pruned mirror keeps listed paths" "$(printf '%s/a.txt' "$WORKDIR")" "$(cat "$TMP/selset")"

echo "== sel sync script: arguments to mirror, literal {+4} to unknown =="
_fzf_complete_sel_sync_script "$TMP" > "$TMP/sync.sh"
chmod +x "$TMP/sync.sh"
rm -f "$TMP/selall"
bash "$TMP/sync.sh" "$WORKDIR/a.txt" "$WORKDIR/sub"
assert_eq "mirror holds marked paths" "$(printf '%s/a.txt\n%s/sub' "$WORKDIR" "$WORKDIR")" "$(cat "$TMP/selset")"
[[ -f $TMP/selall ]] && assert_eq "no unknown marker" "" "selall-exists" || assert_eq "no unknown marker" "" ""
bash "$TMP/sync.sh" '{+4}'
assert_eq "literal placeholder marks unknown" "1" "$([[ -f $TMP/selall ]] && echo 1 || echo 0)"

rm -rf -- "$TMP"
echo "$PASS $FAIL"
