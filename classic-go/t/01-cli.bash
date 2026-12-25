#!/usr/bin/env bash
set -uo pipefail
source "$(dirname "$0")/helpers.bash"
trap cleanup_paths EXIT
setup_base

has_arg() {
    local name=$1 want=$2
    if grep -Fxq -- "$want" "$LOG/args"; then ok "$name"; else bad "$name" "arg missing: $want"; fi
}
no_arg() {
    local name=$1 want=$2
    if grep -Fxq -- "$want" "$LOG/args"; then bad "$name" "arg unexpected: $want"; else ok "$name"; fi
}
has_arg_contains() {
    local name=$1 needle=$2
    if grep -Fq -- "$needle" "$LOG/args"; then ok "$name"; else bad "$name" "args missing: $needle"; fi
}

echo "== cli selection =="
out=$("$FCB" "$WORK"); rc=$?
assert_eq "cli first rc" 0 "$rc"
row=$(head -n 1 "$LOG/stdin")
name=$(printf '%s' "$row" | cut -f3)
expected="$WORK/${name%/}"
assert_eq "cli first path" "$expected" "$out"

has_arg "arg multi" "--multi"
has_arg "arg delimiter tab" $'--delimiter=\t'
has_arg "arg accept-nth" "--accept-nth=4"
has_arg "arg prompt" "--prompt"
has_arg "arg prompt text" "> "
has_arg "arg separator" "--separator="
has_arg "arg info" "--info=inline-right"
has_arg "arg with-nth" "--with-nth=1,3"
has_arg "arg preview" "--preview"
has_arg_contains "arg preview command" "__preview {4}"
has_arg "arg info-command" "--info-command"
has_arg_contains "arg info command" "__info"
has_arg "arg preview window" "--preview-window"
has_arg "arg preview window value" "right:65%:wrap"
has_arg "arg layout" "--layout=reverse"
has_arg "arg height" "--height=50%"
no_arg "no ansi when color off" "--ansi"
has_arg_contains "bind hidden" "alt-.:reload("
has_arg_contains "bind toggle-size" "change-with-nth(1,2,3|1,3)"
has_arg_contains "bind toggle-height" "alt-f:execute-silent("
has_arg_contains "bind mark" "tab:toggle+execute-silent("
has_arg_contains "bind select all" "alt-a:select-all+execute-silent("
has_arg_contains "bind bookmarks" "alt-l,alt-':transform("
has_arg_contains "bind help" 'alt-?:change-header("'
assert_eq "stdin has rows" "1" "$([[ $(wc -l < "$LOG/stdin") -gt 1 ]] && echo 1 || echo 0)"
assert_not_contains "hidden default prunes .git" ".git" "$(cat "$LOG/stdin")"
assert_not_contains "junk prunes node_modules" "node_modules" "$(cat "$LOG/stdin")"

export FAKE_FZF_MODE=last
out=$("$FCB" "$WORK"); rc=$?
assert_eq "cli last rc" 0 "$rc"
row=$(tail -n 1 "$LOG/stdin")
name=$(printf '%s' "$row" | cut -f3)
expected="$WORK/${name%/}"
assert_eq "cli last path" "$expected" "$out"

export FAKE_FZF_MODE=cancel
out=$("$FCB" "$WORK"); rc=$?
assert_eq "cli cancel rc" 130 "$rc"
assert_eq "cli cancel output" "" "$out"

export FAKE_FZF_MODE=none
out=$("$FCB" "$WORK"); rc=$?
assert_eq "cli none rc" 0 "$rc"
assert_eq "cli none output" "" "$out"
export FAKE_FZF_MODE=first

echo "== cli usage =="
err=$("$FCB" --bogus 2>&1 >/dev/null); rc=$?
assert_eq "usage rc" 2 "$rc"
assert_contains "usage message" "fcb: usage: fcb [OPTIONS] [DIR...]" "$err"
err=$("$FCB" "$WORK/missing" 2>&1 >/dev/null); rc=$?
assert_eq "not-directory rc" 2 "$rc"
assert_contains "not-directory message" "fcb: not a directory: $WORK/missing" "$err"

echo "== config and env precedence =="
conf="$HOME/test-config"
cat > "$conf" <<'EOF'
FCB_SHOW_SIZE=1
FCB_HELP='Pick a path'
FCB_BORDER=1
FCB_COLOR=1
EOF
out=$(env -u FCB_COLOR FCB_CONFIG="$conf" "$FCB" "$WORK"); rc=$?
assert_eq "config run rc" 0 "$rc"
has_arg "config with-nth size" "--with-nth=1,2,3"
has_arg "config header" "--header"
has_arg "config header text" "Pick a path"
has_arg "config border" "--border"
has_arg "config ansi" "--ansi"

out=$(FCB_CONFIG="$conf" FCB_SHOW_SIZE=0 "$FCB" "$WORK"); rc=$?
assert_eq "env override run rc" 0 "$rc"
has_arg "env wins with-nth" "--with-nth=1,3"
has_arg "env header empty" "--header"

out=$(FCB_CONFIG="$conf" FCB_PREVIEW=0 "$FCB" "$WORK"); rc=$?
assert_eq "preview off rc" 0 "$rc"
has_arg "preview hidden" "right:65%:wrap:hidden"

badconf="$HOME/bad-config"
printf 'FCB_TMUX_OPTS=-p 80%%,60%%\n' > "$badconf"
err=$(FCB_CONFIG="$badconf" "$FCB" "$WORK" 2>&1 >/dev/null); rc=$?
assert_eq "bad config rc" 1 "$rc"
assert_contains "bad config message" "quote it" "$err"
err=$(FCB_CONFIG="$badconf" "$FCB" "$WORK/missing" 2>&1 >/dev/null); rc=$?
assert_eq "target check before config" 2 "$rc"

echo "== tmux popup args =="
out=$(TMUX=/tmp/fake-tmux FCB_TMUX=1 "$FCB" "$WORK"); rc=$?
assert_eq "tmux run rc" 0 "$rc"
has_arg "tmux popup option" "--tmux=80%,60%"
no_arg "tmux no layout" "--layout=reverse"
no_arg "tmux no height" "--height=50%"
out=$(TMUX=/tmp/fake-tmux FCB_TMUX=1 FCB_TMUX_OPTS='--tmux=90%,50%' "$FCB" "$WORK")
has_arg "tmux native opts" "--tmux=90%,50%"

echo "== picks override accepted output =="
cat > "$LOG/pick.sh" <<'EOF'
set -euo pipefail
T=$FCB_SESSION_DIR
for i in 1 2 3; do
    awk -F'\t' -v i="$i" '$5 == i { print $4 }' "$T/entries"
done > "$FAKE_FZF_LOG/expected-picked"
"$FCB_BIN" __pick toggle 1
"$FCB_BIN" __pick all 2 3
"$FCB_BIN" __pick all 2
[[ $(wc -l < "$T/picked") -eq 3 ]]
printf '%s\n' "$(cat "$T/picked")" > "$FAKE_FZF_LOG/picked-lines"
echo 1
EOF
out=$(env FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/pick.sh" "$FCB" "$WORK"); rc=$?
assert_eq "picked cli rc" 0 "$rc"
assert_eq "picked cli paths" "$(cat "$LOG/expected-picked")" "$out"
assert_eq "picked lines have 3" "3" "$(wc -l < "$LOG/picked-lines" | tr -d ' ')"
assert_eq "picked has tab" "3" "$(awk -F'\t' 'NF == 2' "$LOG/picked-lines" | wc -l | tr -d ' ')"

echo "== height toggle =="
cat > "$LOG/height.sh" <<'EOF'
set -euo pipefail
if [[ ! -f $FAKE_FZF_LOG/height-count ]]; then
    : > "$FAKE_FZF_LOG/height-count"
    cp "$FAKE_FZF_LOG/args" "$FAKE_FZF_LOG/height-first.args"
    bind=$(grep -m1 '^alt-f:' "$FAKE_FZF_LOG/args" || true)
    [[ -n $bind ]]
    cmd=${bind#alt-f:execute-silent(}
    cmd=${cmd%%)+abort}
    cmd=${cmd//\{q\}/hello}
    bash -c "$cmd"
    exit 130
fi
awk -F'\t' 'NR == 1 { print $4 }' "$FAKE_FZF_LOG/stdin"
EOF
out=$(env FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/height.sh" "$FCB" "$WORK"); rc=$?
assert_eq "height run rc" 0 "$rc"
assert_contains "first height" "--height=50%" "$(cat "$LOG/height-first.args" 2>/dev/null || true)"
assert_contains "second height" "--height=100%" "$(cat "$LOG/args")"
assert_contains "saved query" "--query=hello" "$(cat "$LOG/args")"

finish
