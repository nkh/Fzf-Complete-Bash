#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo hello > a.txt

echo "== record format =="
line=$(_fzf_complete_prefix "$WORKDIR" "a.txt" | head -1)
fields=$(printf '%s' "$line" | awk -F '\t' '{print NF}')
assert_eq "4 fields" "4" "$fields"
assert_eq "kind f" "f" "$(printf '%s' "$line" | cut -f3)"

echo "== display always has 4 fields (size may be hidden via with-nth) =="
_fzf_complete_prefix "$WORKDIR" "a.txt" | _fzf_complete_sort > "$WORKDIR/e"
FZF_COMPLETE_SHOW_SIZE=0 FZF_COMPLETE_COLOR=0 FZF_COMPLETE_SHOW_FULL_PATH=0 \
  _fzf_complete_display "$WORKDIR/e" "$WORKDIR" > "$WORKDIR/d"
dline=$(head -1 "$WORKDIR/d")
assert_eq "display fields always 4" "4" "$(printf '%s' "$dline" | awk -F '\t' '{print NF}')"
assert_eq "visible name is field 3" "a.txt" "$(printf '%s' "$dline" | cut -f3)"
assert_contains "accept field is full path" "/" "$(printf '%s' "$dline" | cut -f4)"
assert_eq "path field index always 4" "4" "$(_fzf_complete_path_field)"

echo "== display with size column still 4 fields =="
FZF_COMPLETE_SHOW_SIZE=1
assert_eq "path field index with size" "4" "$(_fzf_complete_path_field)"
FZF_COMPLETE_SHOW_SIZE=1 FZF_COMPLETE_COLOR=0 FZF_COMPLETE_SHOW_FULL_PATH=0 \
  _fzf_complete_display "$WORKDIR/e" "$WORKDIR" > "$WORKDIR/ds"
dline=$(head -1 "$WORKDIR/ds")
assert_eq "display fields (size)" "4" "$(printf '%s' "$dline" | awk -F '\t' '{print NF}')"
sz=$(printf '%s' "$dline" | cut -f2 | tr -d ' ')
assert_contains "size column present" "B" "$sz"
assert_eq "name is field 3" "a.txt" "$(printf '%s' "$dline" | cut -f3)"
assert_contains "path is field 4" "/" "$(printf '%s' "$dline" | cut -f4)"
unset FZF_COMPLETE_SHOW_SIZE

echo "== preview path field =="
cmd=$(_fzf_complete_preview_cmd 3)
assert_contains "preview has {3}" "{3}" "$cmd"
cmd=$(_fzf_complete_preview_cmd 4)
assert_contains "preview has {4}" "{4}" "$cmd"

echo "$PASS $FAIL"
