#!/usr/bin/env bash
# Real fzf binary check: run the picker in fzf filter mode with the core.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

command -v fzf >/dev/null 2>&1 || { echo "  SKIP  fzf not installed"; echo "0 0"; exit 0; }
mkdir -p "$WORKDIR/real"
printf 'alpha.txt\n' > "$WORKDIR/real/alpha.txt"
printf 'beta.txt\n' > "$WORKDIR/real/beta.txt"

out=$(cd "$WORKDIR/real" && env FCB_CONFIG="$ROOT/fcb-complete.conf" \
      FCB_FZF_OPTS='--ansi --no-sort --filter=alpha' \
      bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path
        printf "%s|%s" "$READLINE_LINE" "$READLINE_POINT"' _ "$SCRIPT" 2>"$HOME/real-err")
assert_contains "real fzf inserts matching file" "cat alpha.txt " "$out"
assert_eq "real fzf has no option errors" "" "$(cat "$HOME/real-err")"

out=$(cd "$WORKDIR/real" && env FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_LAYOUT=reverse FCB_HEIGHT=10 \
      FCB_FZF_OPTS='--ansi --no-sort --filter=beta' \
      bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path
        printf "%s|%s" "$READLINE_LINE" "$READLINE_POINT"' _ "$SCRIPT" 2>"$HOME/real-err")
assert_contains "real fzf accepts legacy option values" "cat beta.txt " "$out"
assert_eq "real fzf legacy run has no option errors" "" "$(cat "$HOME/real-err")"

echo "$PASS $FAIL"
