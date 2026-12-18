#!/usr/bin/env bash
# Display rows: 4 fields, field 4 is index; path_at resolves; colour name only.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo hello > a.txt
mkdir -p sub
echo world > sub/b.txt

echo "== display has 4 fields, index in field 4 =="
t=$(scan -- ''); FZF_COMPLETE_COLOR=0
dline=$(head -1 "$t/display")
assert_eq "4 display fields" "4" "$(printf '%s' "$dline" | awk -F'\t' '{print NF}')"
assert_eq "field 4 is numeric index" "1" "$(printf '%s' "$dline" | cut -f4)"
n=$(wc -l < "$t/entries")
idx=$(tail -1 "$t/display" | cut -f4)
assert_eq "last index equals entries count" "$n" "$idx"
FZF_COMPLETE_TMP=$t path=$(_fc_path_at "$idx")
unset FZF_COMPLETE_TMP
assert_eq "path_at resolves index" "$(sed -n "${idx}p" "$t/entries" | cut -f4)" "$path"
assert_contains "path is absolute" "$WORKDIR/" "$path"
assert_not_contains "path not in display rows" "$WORKDIR" "$(cat "$t/display")"
rm -rf "$t"

echo "== colour off passes plain rows =="
t=$(scan -- '')
tmp=$t; (FZF_COMPLETE_TMP=$tmp ROOT=$WORKDIR PATH=/usr/bin:/bin _fc_render < "$t/entries" > "$t/plain")
assert_not_contains "no ANSI without lscolors" $'\033' "$(cat "$t/plain")"
rm -rf "$t"

echo "== colour on: ANSI in name column only, entries stay plain =="
if command -v lscolors >/dev/null 2>&1; then
  t=$(scan -- ''); tmp=$t
  (FZF_COMPLETE_TMP=$tmp ROOT=$WORKDIR FZF_COMPLETE_COLOR=1 LS_COLORS='di=01;34:*.txt=01;32' _fc_render < "$t/entries" > "$t/col")
  assert_contains "name column has colour" $'\033' "$(cat "$t/col")"
  assert_not_contains "index column plain" $'\033' "$(cut -f4 "$t/col")"
  assert_not_contains "age/size columns plain" $'\033' "$(cut -f1,2 "$t/col")"
  assert_not_contains "entries plain" $'\033' "$(cat "$t/entries")"
  rm -rf "$t"
else
  echo "  SKIP  lscolors not installed"
fi

echo "== preview helper resolves index =="
t=$(scan -- 'a.txt'); export FZF_COMPLETE_TMP=$t
out=$("$ROOT/scripts/fcb-preview" 1)
unset FZF_COMPLETE_TMP
assert_contains "preview shows file text" "hello" "$out"
rm -rf "$t"

echo "== path title keeps 25% head and 75% tail =="
p=/a/very/long/path/to/a/deep/directory/name
out=$(FZF_COMPLETE_PATH_WIDTH=20 _fc_short_path "$p")
assert_eq "title truncation split" "${p:0:4}…${p: -15}" "$out"
assert_eq "title truncated length" "20" "${#out}"
out=$(FZF_COMPLETE_PATH_WIDTH=50 _fc_short_path "$p")
assert_eq "short path unchanged" "$p" "$out"

# small HOME path stays unchanged
out=$(FZF_COMPLETE_PATH_WIDTH=20 _fc_short_path "$HOME")
assert_eq "home shown as tilde" "~" "$out"

echo "$PASS $FAIL"
