#!/usr/bin/env bash
set -uo pipefail
source "$(dirname "$0")/helpers.bash"
trap cleanup_paths EXIT
setup_base

CHECK_HELPERS=$(cat <<'EOF'
OUT=$FAKE_FZF_LOG/checks
: > "$OUT"
fails=0
check() {
    local name=$1 want=$2 got=$3
    if [[ $want == "$got" ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name expected=[$want] actual=[$got]" >> "$OUT"
        fails=$((fails + 1))
    fi
}
contains() {
    local name=$1 needle=$2 hay=$3
    if [[ $hay == *"$needle"* ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name missing=[$needle]" >> "$OUT"
        fails=$((fails + 1))
    fi
}
not_contains() {
    local name=$1 needle=$2 hay=$3
    if [[ $hay != *"$needle"* ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name unexpected=[$needle]" >> "$OUT"
        fails=$((fails + 1))
    fi
}
EOF
)

echo "== hooks: reload, picks, info, preview =="
cat > "$HOME/core.sh" <<EOF
#!/usr/bin/env bash
set -uo pipefail
$CHECK_HELPERS
T=\$FCB_SESSION_DIR
FCB=\$TEST_FCB
WORK=\$TEST_WORK
EOF
cat >> "$HOME/core.sh" <<'EOF'
out=$(FZF_POS=1 FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=3 "$FCB" __info)
contains "info counts" " 1/2 (3)" "$out"
not_contains "info no picked" "picked" "$out"

"$FCB" __pick toggle 1
out=$(FZF_POS=1 FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=3 "$FCB" __info)
contains "info picked 1" " · picked 1 · " "$out"
"$FCB" __pick toggle 1
check "pick toggle removes" "0" "$(wc -l < "$T/picked" | tr -d ' ')"
"$FCB" __pick toggle 1
"$FCB" __pick all 2 3
"$FCB" __pick all 2
check "pick all dedupe" "3" "$(wc -l < "$T/picked" | tr -d ' ')"
out=$(FZF_POS=1 FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=3 "$FCB" __info)
contains "info picked 3" " · picked 3 · " "$out"
check "picked format" "1" "$(awk -F'\t' 'NF == 2 && $1 ~ /^[0-9]+$/ { n++ } END { print (n == 3 ? 1 : 0) }' "$T/picked")"
"$FCB" __pick clear
check "pick clear" "0" "$(wc -l < "$T/picked" | tr -d ' ')"

echo 1 > "$T/selset"
out=$(FZF_POS=1 FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=2 "$FCB" __info)
contains "info sel size" " · sel 2 · " "$out"
: > "$T/selall"
out=$(FZF_POS=1 FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=3 FZF_SELECT_COUNT=2 "$FCB" __info)
contains "info sel all unknown" " · sel 2 · ?" "$out"
rm -f "$T/selset" "$T/selall"

rows=$("$FCB" __reload kind)
expected=$(awk -F'\t' '$3 == "d"' "$T/entries" | wc -l | tr -d ' ')
check "kind dirs count" "$expected" "$(printf '%s\n' "$rows" | grep -c . || true)"
check "kind dirs names" "1" "$(printf '%s\n' "$rows" | awk -F'\t' 'NF == 0 { next } $3 !~ /\/$/ { bad = 1 } END { print bad ? 0 : 1 }')"
rows=$("$FCB" __reload kind)
expected=$(awk -F'\t' '$3 != "d"' "$T/entries" | wc -l | tr -d ' ')
check "kind files count" "$expected" "$(printf '%s\n' "$rows" | grep -c . || true)"
rows=$("$FCB" __reload kind)
expected=$(wc -l < "$T/entries" | tr -d ' ')
check "kind all count" "$expected" "$(printf '%s\n' "$rows" | grep -c . || true)"

out=$("$FCB" __reload toggle-size inplace)
check "toggle size inplace empty" "" "$out"
contains "toggle size state on" '"show_size":true' "$(cat "$T/state.json")"
out=$("$FCB" __reload toggle-size inplace)
contains "toggle size state off" '"show_size":false' "$(cat "$T/state.json")"
out=$("$FCB" __reload toggle-size)
check "toggle size render rows" "1" "$([[ -n $out ]] && echo 1 || echo 0)"
contains "toggle size state on2" '"show_size":true' "$(cat "$T/state.json")"
"$FCB" __reload toggle-size inplace >/dev/null

rows=$("$FCB" __reload toggle-hidden)
not_contains "toggle hidden off row" ".hidden" "$rows"
contains "toggle hidden off state" '"hidden":false' "$(cat "$T/state.json")"
rows=$("$FCB" __reload toggle-hidden)
contains "toggle hidden on row" ".hidden" "$rows"

rows=$("$FCB" __reload toggle-subdirs)
contains "toggle subdirs on content" "c.txt" "$rows"
contains "toggle subdirs state" '"scan":true' "$(cat "$T/state.json")"
rows=$("$FCB" __reload toggle-subdirs)
not_contains "toggle subdirs off content" "c.txt" "$rows"

# navigation and descend/ascend
sub_idx=$(awk -F'\t' -v p="$WORK/sub" '$4 == p { print $5 }' "$T/entries")
printf '%s' "$sub_idx" > "$T/sel"
out=$("$FCB" __reload descend)
contains "descend reload action" "__reload list)+clear-query+first" "$out"
"$FCB" __reload list >/dev/null
check "descend shows sub child" "1" "$(grep -Fq "$WORK/sub/c.txt" "$T/entries" && echo 1 || echo 0)"
out=$("$FCB" __reload ascend)
contains "ascend reload action" "__reload list)+clear-query+first" "$out"
"$FCB" __reload list >/dev/null
check "ascend shows parent child" "1" "$(grep -Fq "$WORK/a.txt" "$T/entries" && echo 1 || echo 0)"
"$FCB" __reload toggle-nav >/dev/null
printf '%s' "$sub_idx" > "$T/sel"
out=$("$FCB" __reload descend)
check "descend nav off ignores" "ignore" "$out"
"$FCB" __reload toggle-nav >/dev/null
contains "toggle nav back" '"nav":true' "$(cat "$T/state.json")"
a_idx=$(awk -F'\t' -v p="$WORK/a.txt" '$4 == p { print $5 }' "$T/entries")
printf '%s' "$a_idx" > "$T/sel"
out=$("$FCB" __reload descend)
contains "descend file still reloads" "__reload list)+clear-query+first" "$out"
"$FCB" __reload list >/dev/null
check "descend file keeps root" "$WORK" "$(awk -F'\t' -v p="$WORK/a.txt" '$4 == p { print p; exit }' "$T/entries" | sed 's|/a.txt$||')"

# default previews
idx_a=$(awk -F'\t' -v p="$WORK/a.txt" '$4 == p { print $5 }' "$T/entries")
idx_sub=$(awk -F'\t' -v p="$WORK/sub" '$4 == p { print $5 }' "$T/entries")
idx_bin=$(awk -F'\t' -v p="$WORK/bin.dat" '$4 == p { print $5 }' "$T/entries")
out=$("$FCB" __preview "$idx_a")
contains "preview text default" "alpha" "$out"
out=$("$FCB" __preview "$idx_sub")
contains "preview dir default" "c.txt" "$out"
out=$("$FCB" __preview "$idx_bin")
contains "preview binary default" "bin.dat" "$out"
out=$("$FCB" __preview 999)
check "preview invalid index" "" "$out"

echo 1
[[ $fails -eq 0 ]]
EOF
run_hook_session "$HOME/core.sh"

echo "== hooks: bookmarks =="
cat > "$HOME/bookmarks.sh" <<EOF
#!/usr/bin/env bash
set -uo pipefail
$CHECK_HELPERS
T=\$FCB_SESSION_DIR
FCB=\$TEST_FCB
WORK=\$TEST_WORK
BM=\$TEST_BM
EOF
cat >> "$HOME/bookmarks.sh" <<'EOF'
"$FCB" __bookmarks add
check "bookmark file exists" "1" "$([[ -f $BM ]] && echo 1 || echo 0)"
check "bookmark root added" "$WORK" "$(cat "$BM")"
contains "bookmark prompt" "bookmarked: " "$(cat "$T/prompt")"
"$FCB" __bookmarks add
contains "bookmark already prompt" "already bookmarked: " "$(cat "$T/prompt")"
check "bookmark no duplicate" "1" "$(wc -l < "$BM" | tr -d ' ')"
out=$("$FCB" __bookmarks enter 1)
check "enter files mode accept" "accept" "$out"
out=$("$FCB" __bookmarks escape)
check "escape files mode abort" "abort" "$out"
out=$("$FCB" __bookmarks toggle)
contains "toggle reload action" "__reload list)+clear-query+first" "$out"
contains "toggle mode bookmarks" '"mode":"bookmarks"' "$(cat "$T/state.json")"
"$FCB" __reload list >/dev/null
check "bookmark entries listed" "$WORK" "$(cut -f4 "$T/entries")"
check "bookmarks prompt" "bookmarks" "$(cat "$T/prompt")"
"$FCB" __pick toggle 1
check "pick ignored in bookmarks" "0" "$([[ -s $T/picked ]] && wc -l < "$T/picked" || echo 0)"
printf '%s\n' "$WORK/sub" >> "$BM"
"$FCB" __reload list >/dev/null
out=$("$FCB" __bookmarks enter 2)
contains "enter bookmark reload" "__reload list)+clear-query+first" "$out"
contains "enter bookmark mode files" '"mode":"files"' "$(cat "$T/state.json")"
"$FCB" __reload list >/dev/null
check "entered bookmark root" "1" "$(grep -Fq "$WORK/sub/c.txt" "$T/entries" && echo 1 || echo 0)"
contains "entered bookmark prompt" "sub" "$(cat "$T/prompt")"
"$FCB" __bookmarks toggle >/dev/null
"$FCB" __reload list >/dev/null
out=$("$FCB" __bookmarks escape)
contains "escape bookmarks reload" "__reload list)+clear-query+first" "$out"
contains "escape bookmarks mode files" '"mode":"files"' "$(cat "$T/state.json")"
"$FCB" __bookmarks toggle >/dev/null
"$FCB" __reload list >/dev/null
out=$("$FCB" __bookmarks remove 2)
contains "remove bookmark action" "__reload list)+clear-query+first" "$out"
contains "remove bookmark prompt" "removed: " "$(cat "$T/prompt")"
check "bookmark file after remove" "$WORK" "$(cat "$BM")"
"$FCB" __reload list >/dev/null
check "entries after remove" "1" "$(grep -c . "$T/entries" | tr -d ' ')"
out=$("$FCB" __bookmarks remove 1)
contains "remove last action" "__reload list)+clear-query+first" "$out"
check "bookmark file empty" "" "$(cat "$BM")"
"$FCB" __reload list >/dev/null
check "entries empty after remove" "0" "$(grep -c . "$T/entries" || true)"
"$FCB" __bookmarks escape >/dev/null
"$FCB" __reload ascend >/dev/null
"$FCB" __reload list >/dev/null
out=$("$FCB" __bookmarks remove)
contains "remove not bookmarked action" "reload(" "$out"
contains "remove not bookmarked prompt" "not bookmarked: " "$(cat "$T/prompt")"
"$FCB" __bookmarks add >/dev/null
out=$("$FCB" __bookmarks remove)
contains "files remove action" "__reload render" "$out"
contains "files remove prompt" "removed: " "$(cat "$T/prompt")"
check "files remove empty" "" "$(cat "$BM")"
echo 1
[[ $fails -eq 0 ]]
EOF
run_hook_session "$HOME/bookmarks.sh" "FCB_BOOKMARKS=$WORK/bookmarks" "TEST_BM=$WORK/bookmarks"

echo "== hooks: filter sets =="
cat > "$HOME/filters.sh" <<EOF
#!/usr/bin/env bash
set -uo pipefail
$CHECK_HELPERS
T=\$FCB_SESSION_DIR
FCB=\$TEST_FCB
EOF
cat >> "$HOME/filters.sh" <<'EOF'
rows=$("$FCB" __reload list)
contains "initial rows include nm" "web/node_modules/" "$rows"
contains "initial rows include pyc" "x.pyc" "$rows"
rows=$("$FCB" __reload toggle-sets)
not_contains "set a prunes nm" "node_modules" "$rows"
not_contains "set a prunes min" "a.min.js" "$rows"
contains "set a keeps app" "app.js" "$rows"
contains "set a keeps pyc" "x.pyc" "$rows"
rows=$("$FCB" __reload toggle-sets)
not_contains "set ab prunes pyc" "x.pyc" "$rows"
contains "set ab keeps app" "app.js" "$rows"
rows=$("$FCB" __reload toggle-sets)
contains "cleared sets restore nm" "web/node_modules/" "$rows"
contains "cleared sets restore min" "a.min.js" "$rows"
contains "cleared sets restore pyc" "x.pyc" "$rows"
echo 1
[[ $fails -eq 0 ]]
EOF
run_hook_session "$HOME/filters.sh" \
    FCB_IGNORE_JUNK=0 FCB_GITIGNORE=0 \
    FCB_SCAN_SUBDIRS=1 FCB_SUBDIRS_DEPTH=2 \
    "FCB_FILTER_SET_a_web=node_modules, *.min.js" \
    "FCB_FILTER_SET_b_py=*.pyc"

echo "== hooks: custom previews =="
cat > "$HOME/previews.sh" <<EOF
#!/usr/bin/env bash
set -uo pipefail
$CHECK_HELPERS
T=\$FCB_SESSION_DIR
FCB=\$TEST_FCB
WORK=\$TEST_WORK
EOF
cat >> "$HOME/previews.sh" <<'EOF'
idx_a=$(awk -F'\t' -v p="$WORK/a.txt" '$4 == p { print $5 }' "$T/entries")
idx_sub=$(awk -F'\t' -v p="$WORK/sub" '$4 == p { print $5 }' "$T/entries")
idx_bin=$(awk -F'\t' -v p="$WORK/bin.dat" '$4 == p { print $5 }' "$T/entries")
out=$("$FCB" __preview "$idx_a")
contains "custom file preview both placeholders" "TXT:$WORK/a.txt:$WORK/a.txt" "$out"
out=$("$FCB" __preview "$idx_sub")
contains "custom dir preview" "DIR:$WORK/sub" "$out"
out=$("$FCB" __preview "$idx_bin")
contains "custom binary preview" "BIN:$WORK/bin.dat" "$out"
echo 1
[[ $fails -eq 0 ]]
EOF
run_hook_session "$HOME/previews.sh" \
    'FCB_PREVIEW_FILE=echo TXT:$1:{}' \
    'FCB_PREVIEW_DIR=echo DIR:$1' \
    'FCB_PREVIEW_BINARY=echo BIN:$1'

finish
