#!/usr/bin/env bash
set -uo pipefail
source "$(dirname "$0")/helpers.bash"
trap cleanup_paths EXIT
setup_base

CHECK_HELPERS=$(cat <<'EOF'
OUT=$FAKE_FZF_LOG/checks
: > "$OUT"
check() {
    local name=$1 want=$2 got=$3
    if [[ $want == "$got" ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name expected=[$want] actual=[$got]" >> "$OUT"
    fi
}
contains() {
    local name=$1 needle=$2 hay=$3
    if [[ $hay == *"$needle"* ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name missing=[$needle]" >> "$OUT"
    fi
}
not_contains() {
    local name=$1 needle=$2 hay=$3
    if [[ $hay != *"$needle"* ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name unexpected=[$needle]" >> "$OUT"
    fi
}
EOF
)

show_checks() {
    local file=$1 line
    while IFS= read -r line; do
        case $line in
            "PASS "*) PASS=$((PASS + 1)); echo "  PASS  ${line#PASS }" ;;
            "FAIL "*) FAIL=$((FAIL + 1)); echo "  FAIL  ${line#FAIL }" ;;
        esac
    done < "$file"
}

echo "== features: gitignore toggle, zoom, cursor memory =="
cat > "$WORK/.gitignore" <<'EOF'
*.log
EOF
printf 'secret\n' > "$WORK/secret.log"
cat > "$HOME/feat.sh" <<EOF
#!/usr/bin/env bash
set -uo pipefail
$CHECK_HELPERS
T=\$FCB_SESSION_DIR
FCB=\$TEST_FCB
WORK=\$TEST_WORK
EOF
cat >> "$HOME/feat.sh" <<'EOF'
contains "initial preview zoom binding" "alt-z:transform(" "$(cat "$FAKE_FZF_LOG/args")"
contains "initial cursor load binding" "load:transform(" "$(cat "$FAKE_FZF_LOG/args")"
contains "initial gitignore binding" "alt-i,alt-I:reload(" "$(cat "$FAKE_FZF_LOG/args")"
rows=$(cat "$FAKE_FZF_LOG/stdin")
not_contains "gitignore hides log" "secret.log" "$rows"
rows=$("$FCB" __reload toggle-gitignore)
contains "gitignore off shows log" "secret.log" "$rows"
rows=$("$FCB" __reload toggle-gitignore)
not_contains "gitignore back on hides log" "secret.log" "$rows"

# zoom toggle
z=$("$FCB" __zoom)
contains "zoom on" "change-preview-window(right:85%:wrap)" "$z"
z=$("$FCB" __zoom)
contains "zoom off" "change-preview-window(right:65%:wrap)" "$z"

# cursor memory: descend first visit -> first row
sub_idx=$(awk -F'\t' -v p="$WORK/sub" '$4 == p { print $5 }' "$T/entries")
printf '%s' "$sub_idx" > "$T/sel"
"$FCB" __reload descend >/dev/null
"$FCB" __reload list >/dev/null
out=$("$FCB" __cursor load)
check "first visit cursor first" "first" "$out"

# focus c.txt in sub and ascend: cursor returns to sub in parent
child_idx=$(awk -F'\t' -v p="$WORK/sub/c.txt" '$4 == p { print $5 }' "$T/entries")
printf '%s' "$child_idx" > "$T/sel"
"$FCB" __reload ascend >/dev/null
"$FCB" __reload list >/dev/null
out=$("$FCB" __cursor load)
contains "ascend cursor on child dir" "pos(" "$out"
# remembered entry in sub is c.txt: descend again returns to c.txt
sub_idx=$(awk -F'\t' -v p="$WORK/sub" '$4 == p { print $5 }' "$T/entries")
printf '%s' "$sub_idx" > "$T/sel"
"$FCB" __reload descend >/dev/null
"$FCB" __reload list >/dev/null
out=$("$FCB" __cursor load)
contains "descend cursor remembers entry" "pos(" "$out"
want="pos($(awk -F'\t' -v p="$WORK/sub/c.txt" '$4 == p { print NR }' "$T/entries"))"
check "descend cursor position value" "$want" "$out"

contains "history binding present" "alt-h:execute(" "$(cat "$FAKE_FZF_LOG/args")"
hist=$(grep -o '"dir_history":\[[^]]*\]' "$T/state.json")
check "history records repeated roots" "\"dir_history\":[\"$WORK/sub\",\"$WORK\",\"$WORK/sub\",\"$WORK\"]" "$hist"
printf '%s' "$WORK" > "$T/history-pick"
out=$("$FCB" __history check)
contains "history jump reloads" "reload(" "$out"
"$FCB" __reload list >/dev/null
check "history jump sets root" "\"root\":\"$WORK\"" "$(grep -o '"root":"[^"]*"' "$T/state.json")"
out=$("$FCB" __history check)
check "history empty ignores" "ignore" "$out"
echo 1
EOF
LOG=$(mktemp -d)
export FAKE_FZF_LOG="$LOG" FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$HOME/feat.sh"
TEST_FCB="$FCB" TEST_WORK="$WORK" "$FCB" "$WORK" >/dev/null 2>"$LOG/stderr"
rc=$?
assert_eq "features session rc" 0 "$rc"
show_checks "$LOG/checks"

echo "== features: named sources, failure fallback =="
cat > "$HOME/mysrc" <<'EOF'
#!/usr/bin/env bash
printf 'x\t%s\t100 10 f\n' "$MY_SOURCE_FILE"
EOF
chmod +x "$HOME/mysrc"
printf 'only one\n' > "$WORK/mysrc-target.txt"
cat > "$HOME/src.sh" <<EOF
#!/usr/bin/env bash
set -uo pipefail
$CHECK_HELPERS
T=\$FCB_SESSION_DIR
FCB=\$TEST_FCB
WORK=\$TEST_WORK
EOF
cat >> "$HOME/src.sh" <<'EOF'
contains "source bindings present" "alt-o:execute-silent(" "$(cat "$FAKE_FZF_LOG/args")"
contains "source cycle binding" "alt-c:execute-silent(" "$(cat "$FAKE_FZF_LOG/args")"
contains "source picker binding" "alt-C:execute(" "$(cat "$FAKE_FZF_LOG/args")"
"$FCB" __source cycle
rows=$("$FCB" __reload list)
contains "source cycle rows" "mysrc-target.txt" "$rows"
out=$(FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 "$FCB" __info)
contains "source info prefix" "mysrc>" "$out"
"$FCB" __source toggle
"$FCB" __reload list >/dev/null
out=$(FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 "$FCB" __info)
not_contains "source toggle off" "mysrc>" "$out"
echo 1
EOF
LOG=$(mktemp -d)
export FAKE_FZF_LOG="$LOG"
TEST_FCB="$FCB" TEST_WORK="$WORK" MY_SOURCE_FILE="$WORK/mysrc-target.txt" \
    FCB_SOURCES_mysrc="$HOME/mysrc" \
    FCB_SOURCE="$HOME/mysrc" \
    FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$HOME/src.sh" \
    "$FCB" "$WORK" >/dev/null 2>"$LOG/stderr"
show_checks "$LOG/checks"

# failing named source falls back to the default file listing with status text
cat > "$HOME/bad-src" <<'EOF'
#!/usr/bin/env bash
exit 3
EOF
chmod +x "$HOME/bad-src"
cat > "$HOME/fail.sh" <<'EOF'
set -uo pipefail
T=$FCB_SESSION_DIR; F=$TEST_FCB
"$F" __source cycle
rows=$("$F" __reload list)
out=$(FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 "$F" __info)
echo "$rows" > "$FAKE_FZF_LOG/badrows"
echo "$out" > "$FAKE_FZF_LOG/badinfo"
echo 1
EOF
LOG=$(mktemp -d)
export FAKE_FZF_LOG="$LOG"
TEST_FCB="$FCB" TEST_WORK="$WORK" FCB_SOURCES_bad="$HOME/bad-src" \
    FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$HOME/fail.sh" \
    "$FCB" "$WORK" >/dev/null 2>"$LOG/stderr"
assert_contains "failed source default rows" "a.txt" "$(cat "$LOG/badrows")"
assert_contains "failed source info status" "source failed: bad" "$(cat "$LOG/badinfo")"

echo "== features: leader keys =="
cat > "$HOME/keys.sh" <<'EOF'
set -uo pipefail
T=$FCB_SESSION_DIR; F=$TEST_FCB; OUT=$FAKE_FZF_LOG
if [[ -f $OUT/count ]]; then
    echo 1
    exit 0
fi
: > $OUT/count
: > "$OUT/checks"
check() { [[ $2 == "$3" ]] && echo "PASS $1" >> "$OUT/checks" || echo "FAIL $1 want=[$2] got=[$3]" >> "$OUT/checks"; }
contains() { [[ $3 == *"$2"* ]] && echo "PASS $1" >> "$OUT/checks" || echo "FAIL $1 missing=[$2] got=[$3]" >> "$OUT/checks"; }
args=$(cat "$OUT/args")
contains "leader binding present" "alt-g:execute-silent(" "$args"
contains "leader change binding" "change:transform(" "$args"
contains "leader enter binding" "enter:transform(" "$args"
contains "leader esc binding" "esc:transform(" "$args"
"$F" __keys start hello
out=$("$F" __keys change t)
check "leader prefix waits" "ignore" "$out"
out=$("$F" __keys change top)
contains "leader top action" "first" "$out"
contains "leader restores search" "enable-search" "$out"
contains "leader restores query" "change-query(hello)" "$out"
"$F" __keys start q
out=$("$F" __keys escape)
contains "leader escape restores" "enable-search" "$out"
contains "leader escape ignores" "ignore" "$out"
out=$("$F" __keys start z >/dev/null; "$F" __keys change zz)
contains "leader unknown restores" "ignore" "$out"
"$F" __keys start s >/dev/null
out=$("$F" __keys change src)
contains "leader source action" "__reload list" "$out"
contains "leader source clear query" "clear-query" "$out"
"$F" __keys start p >/dev/null
out=$("$F" __keys change plug)
contains "leader plugin action abort" "abort" "$out"
contains "leader plugin select git" "__plugin select git" "$out"
echo 1
EOF
LOG=$(mktemp -d)
export FAKE_FZF_LOG="$LOG"
TEST_FCB="$FCB" TEST_WORK="$WORK" FCB_LEADER=alt-g \
    FCB_LEADER_BINDINGS='top=top; to=bottom; plug=plugin git; src=source mysrc' \
    FCB_SOURCES_mysrc="$HOME/mysrc" MY_SOURCE_FILE="$WORK/mysrc-target.txt" \
    FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$HOME/keys.sh" \
    "$FCB" "$WORK" >/dev/null 2>"$LOG/stderr"
show_checks "$LOG/checks"

echo "== features: shell recipes =="
init=$("$FCB" --shell-init)
assert_contains "shell init defines use plugin" "fcb_use_plugin()" "$init"
assert_contains "shell init defines git recipe" "fcb_git()" "$init"
out=$(bash -c "eval \"\$(\"$FCB\" --shell-init)\"; fcb_git >/dev/null; printf '%s' \"\$FCB_PLUGIN\"")
assert_eq "fcb_git sets plugin" git "$out"

finish
