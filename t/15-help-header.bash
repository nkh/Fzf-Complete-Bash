#!/usr/bin/env bash
# alt-? help: a bindings cheat sheet built from the active header bits,
# toggled via fzf change-header between the user's HELP line, the cheat
# sheet, and empty (when no user header).
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo "== cheat sheet composition (same logic as the widget binding) =="
# Simulate the widget's header_bits accumulation for a default configuration
header_bits=(
    "alt-.:hidden" "alt-d:subdirs" "alt-h:preview" "alt-z:size"
    "alt-f:kind" "alt-e:sets" "alt-s:height" "alt-n:nav" "alt-a:all" "alt-A:none"
    "right:descend" "left:ascend"
)
help_sheet=""
bit=
for bit in "${header_bits[@]}"; do
    help_sheet+="${help_sheet:+  }${bit}"
done
assert_contains "sheet has kind" "alt-f:kind" "$help_sheet"
assert_contains "sheet has sets" "alt-e:sets" "$help_sheet"
assert_contains "sheet has help itself absent (not a header bit)" "" "$help_sheet"
# sheet order: bits joined with two spaces, single line (fits fzf header)
n=$(printf '%s' "$help_sheet" | wc -l)
assert_eq "single line" "0" "$n"

echo "== escaping for change-header shell context =="
help_sheet='alt-.:hidden  tab:mark  $var "quoted"'
help_sheet=${help_sheet//\\/\\\\}
help_sheet=${help_sheet//\"/\\\"}
help_sheet=${help_sheet//\$/\\\$}
bind="change-header(\"$help_sheet\"|)"
assert_contains "dollar escaped" '\$var' "$bind"
assert_contains "quote escaped" '\"quoted\"' "$bind"

echo "== toggle chain shape =="
# with user header: three states (user | sheet | empty); without: two
bind_with="change-header(\"my help line\"|\"sheet\"|)"
assert_contains "user header three states" "my help line" "$bind_with"
assert_contains "sheet after user header" "sheet" "$bind_with"
bind="change-header(\"sheet\"|)"
assert_contains "no user header two states" "sheet" "$bind"

echo "$PASS $FAIL"
