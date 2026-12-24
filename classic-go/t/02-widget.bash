#!/usr/bin/env bash
set -uo pipefail
source "$(dirname "$0")/helpers.bash"
trap cleanup_paths EXIT
setup_base

echo "== widget insert =="
out=$(env READLINE_LINE='cat a' READLINE_POINT=5 "$FCB" __widget 2>"$LOG/werr")
assert_contains "widget has line assignment" "READLINE_LINE=" "$out"
assert_contains "widget has point assignment" "READLINE_POINT=10" "$out"
READLINE_LINE= READLINE_POINT=0
eval "$out"
assert_eq "widget file line" "cat a.txt " "$READLINE_LINE"
assert_eq "widget file point" 10 "$READLINE_POINT"

out=$(env READLINE_LINE='cd su' READLINE_POINT=5 "$FCB" __widget 2>"$LOG/werr")
READLINE_LINE= READLINE_POINT=0
eval "$out"
assert_eq "widget dir line" "cd sub/" "$READLINE_LINE"
assert_eq "widget dir point" 7 "$READLINE_POINT"

out=$(env READLINE_LINE='cat my' READLINE_POINT=6 "$FCB" __widget 2>"$LOG/werr")
READLINE_LINE= READLINE_POINT=0
eval "$out"
assert_eq "widget space line" 'cat my\ file ' "$READLINE_LINE"
assert_eq "widget space point" 13 "$READLINE_POINT"

out=$(env READLINE_LINE='cat a' READLINE_POINT=5 FCB_INSERT_FULL_PATH=1 "$FCB" __widget 2>"$LOG/werr")
READLINE_LINE= READLINE_POINT=0
eval "$out"
assert_eq "widget full path line" "cat $WORK/a.txt " "$READLINE_LINE"

out=$(env READLINE_LINE='cat a tail' READLINE_POINT=5 "$FCB" __widget 2>"$LOG/werr")
READLINE_LINE= READLINE_POINT=0
eval "$out"
assert_eq "widget keeps suffix" "cat a.txt  tail" "$READLINE_LINE"

cat > "$LOG/cancel-widget.sh" <<'EOF'
exit 130
EOF
out=$(env READLINE_LINE='cat a' READLINE_POINT=5 FAKE_FZF_MODE=cancel "$FCB" __widget 2>"$LOG/werr")
assert_eq "widget cancel no output" "" "$out"

echo "== widget picks =="
cat > "$LOG/pick-widget.sh" <<'EOF'
set -euo pipefail
T=$FCB_SESSION_DIR
idx_a=$(awk -F'\t' -v p="$TEST_WORK/a.txt" '$4 == p { print $5 }' "$T/entries")
idx_b=$(awk -F'\t' -v p="$TEST_WORK/b.txt" '$4 == p { print $5 }' "$T/entries")
"$FCB_BIN" __pick toggle "$idx_b"
"$FCB_BIN" __pick toggle "$idx_a"
printf '%s' "$idx_a"
EOF
out=$(env READLINE_LINE='cat ' READLINE_POINT=4 FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/pick-widget.sh" "$FCB" __widget 2>"$LOG/werr")
READLINE_LINE= READLINE_POINT=0
eval "$out"
assert_eq "widget picked line" "cat b.txt a.txt " "$READLINE_LINE"
assert_eq "widget picked point" 16 "$READLINE_POINT"

echo "== widget config errors =="
badconf="$HOME/bad-config"
printf 'FCB_TMUX_OPTS=-p 80%%,60%%\n' > "$badconf"
out=$(env FCB_CONFIG="$badconf" READLINE_LINE='cat a' READLINE_POINT=5 "$FCB" __widget 2>"$LOG/werr"); rc=$?
assert_eq "widget bad config rc" 0 "$rc"
assert_eq "widget bad config no output" "" "$out"
assert_contains "widget bad config message" "quote it" "$(cat "$LOG/werr")"

echo "== shell init =="
init=$("$FCB" --shell-init)
assert_contains "init widget function" "fzf_complete_path()" "$init"
assert_contains "init toggle size" "fzf_complete_toggle_size()" "$init"
assert_contains "init bind" "fzf_complete_path" "$init"
set +u
eval "$init"
set -u
export FAKE_FZF_MODE=first FCB_CONFIG=/dev/null
unset FCB_SHOW_SIZE 2>/dev/null || true
READLINE_LINE='cat a'
READLINE_POINT=5
fzf_complete_path
assert_eq "init function inserts" "cat a.txt " "$READLINE_LINE"
assert_eq "init function point" 10 "$READLINE_POINT"

FCB_SHOW_SIZE=1
READLINE_LINE='cat a'
READLINE_POINT=5
fzf_complete_path
if grep -Fxq -- '--with-nth=1,2,3' "$LOG/args"; then
    ok "init forwards non-exported variable"
else
    bad "init forwards non-exported variable" "args: $(cat "$LOG/args")"
fi
unset FCB_SHOW_SIZE

fzf_complete_toggle_size > "$LOG/toggle-msg"
assert_contains "toggle size on message" "size ON" "$(cat "$LOG/toggle-msg")"
assert_eq "toggle size exported" 1 "${FCB_SHOW_SIZE:-}"
fzf_complete_toggle_size > "$LOG/toggle-msg"
assert_contains "toggle size off message" "size OFF" "$(cat "$LOG/toggle-msg")"
assert_eq "toggle size exported off" 0 "${FCB_SHOW_SIZE:-}"
fzf_complete_toggle_subdirs > "$LOG/toggle-msg"
assert_contains "toggle subdirs on" "subdirs ON" "$(cat "$LOG/toggle-msg")"
fzf_complete_toggle_nav > "$LOG/toggle-msg"
assert_contains "toggle nav on" "nav ON" "$(cat "$LOG/toggle-msg")"

finish
