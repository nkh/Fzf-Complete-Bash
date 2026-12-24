#!/usr/bin/env bash
# Hooks: custom source/result, bind merge, empty hooks, height restart, fzf options.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

fake=$HOME/fakebin; mkdir -p "$fake"
# Fake fzf: save args and stdin, print $FAKE_OUT, exit $FAKE_RC.
cat > "$fake/fzf" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_ARGS"
cat > "$FAKE_STDIN"
[[ -n ${FAKE_HOOK:-} ]] && eval "$FAKE_HOOK"
printf '%s\n' "${FAKE_OUT:-}"
exit "${FAKE_RC:-0}"
EOF
chmod +x "$fake/fzf"

run_widget() {
  local line=$1 point=$2
  shift 2
  env PATH="$fake:$PATH" FAKE_ARGS="$HOME/args" FAKE_STDIN="$HOME/stdin" \
      FCB_CONFIG="${TEST_CONFIG:-$ROOT/fcb-complete.conf}" "$@" bash -c '
    source "$1"
    READLINE_LINE=$2
    READLINE_POINT=$3
    fzf_complete_path
    printf "%s|%s" "$READLINE_LINE" "$READLINE_POINT"' _ "$SCRIPT" "$line" "$point"
}

echo "== core fzf options =="
out=$(FAKE_OUT="$WORKDIR/x.txt" FAKE_PICK="$WORKDIR/x.txt" run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_contains "ansi default" "--ansi" "$args"
assert_contains "no-sort default" "--no-sort" "$args"
assert_contains "multi" "--multi" "$args"
assert_contains "delimiter tab" $'--delimiter=\t' "$args"
assert_contains "with-nth 1" "--with-nth=1" "$args"
assert_contains "nth 1" "--nth=1" "$args"
assert_contains "accept-nth 2" "--accept-nth=2" "$args"
assert_contains "preview command passed" "fcb-preview {1} {2} {3}" "$args"
assert_contains "preview flip binding" "alt-X:change-preview-window(right:65%:wrap|down:65%:wrap)" "$args"
assert_contains "info command passed" "fcb-info" "$args"
assert_contains "height" "--height=50%" "$args"
assert_eq "widget inserted field 2 text" "cmd x.txt |10" "$out"

echo "== legacy bare fzf option values =="
out=$(FAKE_OUT="$WORKDIR/x.txt" FCB_LAYOUT=reverse FCB_HEIGHT=10 FCB_BORDER=1 FCB_PREVIEW=0 \
      FCB_PREVIEW_COMMAND="$ROOT/plugins/fs/fcb-preview {1} {2} {3}" \
      FCB_INFO_COMMAND="$ROOT/plugins/fs/fcb-info" run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_contains "legacy layout normalized" "--layout=reverse" "$args"
assert_contains "legacy height normalized" "--height=10" "$args"
assert_contains "legacy border normalized" "--border" "$args"
assert_contains "legacy preview hidden normalized" "--preview-window=right:65%:wrap:hidden" "$args"
assert_contains "legacy preview command normalized" "--preview" "$args"
assert_contains "legacy info command normalized" "--info-command" "$args"

echo "== configurable fzf options and preview hidden =="
out=$(FAKE_OUT="$WORKDIR/x.txt" FCB_FZF_OPTS='--no-sort' FCB_PREVIEW='--preview-window=right:50%:wrap:hidden' run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_contains "fzf opts override keeps no-sort" "--no-sort" "$args"
assert_not_contains "ansi removed by override" "--ansi" "$args"
assert_contains "preview hidden" "right:50%:wrap:hidden" "$args"
assert_contains "preview flip keeps hidden" "alt-X:change-preview-window(right:50%:wrap:hidden|down:50%:wrap:hidden)" "$args"

out=$(FAKE_OUT="$WORKDIR/x.txt" FCB_BIND_FLIP_PREVIEW='' run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_not_contains "preview flip disabled" "change-preview-window" "$args"

echo "== custom source without filter =="
src_custom=$HOME/src-custom.sh
printf "#!/usr/bin/env bash\nprintf '\\\\t%%s\\\\t1 2 f\\\\n' '$HOME/custom'\n" > "$src_custom"
chmod +x "$src_custom"
out=$(FAKE_OUT="$HOME/custom" FCB_SOURCE="$src_custom" \
      FCB_FILTER='' run_widget "cat " 4)
stdin=$(cat "$HOME/stdin")
assert_contains "custom source record reaches fzf" "custom" "$stdin"
assert_contains "no filter still line intact" $'\t' "$stdin"
assert_eq "custom result inserted as absolute path outside cwd" "cat $HOME/custom |$((4 + ${#HOME} + 7 + 1))" "$out"

echo "== custom result hook controls insertion =="
res=$HOME/result.sh
cat > "$res" <<'EOF'
#!/usr/bin/env bash
cat > "$RESULT_SEEN"
printf 'REPLACED'
EOF
chmod +x "$res"
out=$(FAKE_OUT="$HOME/custom" FCB_RESULT="$res" RESULT_SEEN="$HOME/result-in" run_widget "cat fi" 6)
assert_eq "result hook replaces word span" "cat REPLACED|12" "$out"
assert_eq "result hook got field 2 on stdin" "$HOME/custom" "$(cat "$HOME/result-in")"
# empty result output leaves the line unchanged
res_empty=$HOME/result-empty.sh
printf '#!/usr/bin/env bash\ncat >/dev/null\n' > "$res_empty"
chmod +x "$res_empty"
out=$(FAKE_OUT="$HOME/custom" FCB_RESULT="$res_empty" run_widget "cat fi" 6)
assert_eq "empty result output keeps line" "cat fi|6" "$out"
# failing result hook leaves the line unchanged
res_fail=$HOME/result-fail.sh
printf '#!/usr/bin/env bash\ncat >/dev/null\nexit 1\n' > "$res_fail"
chmod +x "$res_fail"
out=$(FAKE_OUT="$HOME/custom" FCB_RESULT="$res_fail" run_widget "cat fi" 6)
assert_eq "failing result hook keeps line" "cat fi|6" "$out"
# multi-line result joins entries with one space
res_multi=$HOME/result-multi.sh
printf '#!/usr/bin/env bash\ncat >/dev/null\nprintf "one\\ntwo\\n"\n' > "$res_multi"
chmod +x "$res_multi"
out=$(FAKE_OUT="$HOME/custom" FCB_RESULT="$res_multi" run_widget "cat fi" 6)
assert_eq "multi-line result joins with one space" "cat one two|11" "$out"
# empty result hook leaves the line unchanged
out=$(FAKE_OUT="$HOME/custom" FCB_RESULT='' run_widget "cat fi" 6)
assert_eq "empty result hook keeps line" "cat fi|6" "$out"
# abort keeps the line unchanged
out=$(FAKE_RC=130 FAKE_OUT="" run_widget "cat fi" 6)
assert_eq "abort keeps line" "cat fi|6" "$out"
# empty accepted output keeps the line unchanged
out=$(FAKE_OUT="" FAKE_RC=0 run_widget "cat fi" 6)
assert_eq "no accepted value keeps line" "cat fi|6" "$out"

echo "== word span =="
out=$(FAKE_OUT="$HOME/custom" run_widget "echo pre cat>out tail" 15)
assert_eq "word breaks and trailing text kept" "echo pre cat>$HOME/custom  tail|$((21 + ${#HOME}))" "$out"
out=$(FAKE_OUT="$HOME/custom" run_widget "echo a=b" 6)
assert_eq "break at = replaced" "echo $HOME/custom =b|$((13 + ${#HOME}))" "$out"

echo "== bindings merge =="
binds=$HOME/binds.sh
cat > "$binds" <<'B'
#!/usr/bin/env bash
printf 'alt-x\taction1\tlabel1\n'
printf 'alt-x\taction2\tlabel2\n'
printf 'enter\tspecial-enter\tok\n'
printf 'alt-h\tignore\theight-override\n'
printf 'bad-line-no-tabs\n'
printf 'alt-y\taction3\tlabel3\textra\n'
printf 'alt-z\taction4\tlabel-z\n'
B
chmod +x "$binds"
out=$(FAKE_OUT="" FCB_BINDINGS="$binds" run_widget "cmd " 4 2> "$HOME/bind-err")
args=$(cat "$HOME/args")
assert_contains "plugin binding passed first" "alt-x:action1" "$args"
assert_contains "plugin binding passed last" "alt-x:action2" "$args"
assert_not_contains "plugin bindings are not joined" "alt-x:action1+action2" "$args"
assert_contains "core enter passed before plugin override" "enter:accept" "$args"
assert_contains "plugin enter overrides core" "enter:special-enter" "$args"
assert_contains "core height passed before plugin override" "query\")+abort" "$args"
assert_contains "plugin height overrides core" "alt-h:ignore" "$args"
assert_contains "new binding added" "alt-z:action4" "$args"
assert_contains "extra field line accepted" "alt-y:action3" "$args"
assert_eq "no malformed binding warning" "" "$(cat "$HOME/bind-err")"
assert_contains "help bind opens pager" "alt-?:execute(less --" "$args"
assert_contains "help bind uses help file" "fcb-help" "$args"
assert_not_contains "help not shown inline by default" "Alt-H:" "$args"

echo "== inline help header is optional =="
out=$(FAKE_OUT="" FCB_HELP_INLINE=1 run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_contains "inline help header shown when enabled" "Alt-H:" "$args"
assert_contains "inline help still binds pager" "alt-?:execute(less --" "$args"

echo "== empty bindings hook =="
out=$(FAKE_OUT="" FCB_BINDINGS='' run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_contains "core default enter" "enter:accept" "$args"
assert_contains "core default esc" "esc:abort" "$args"
assert_contains "core default help" "alt-?:execute(less --" "$args"
assert_contains "core default height" "alt-h:execute-silent" "$args"

echo "== height toggle restarts fzf without rescanning =="
counter=$HOME/source-count
src=$HOME/src.sh
cat > "$src" <<EOF
#!/usr/bin/env bash
echo x >> "$counter"
printf '\\t%s\\t1 1 f\\n' "$HOME/custom"
EOF
chmod +x "$src"
out=$(FAKE_OUT="$HOME/custom" FCB_SOURCE="$src" FCB_FILTER='' FCB_HEIGHT=10 \
      FAKE_HOOK='if [[ ! -f "$HOME/restarted" ]]; then : > "$HOME/restarted"; printf "foo" > "$FCB_SESSION_DIR/query"; exit 130; fi' \
      run_widget "cmd " 4)
args=$(cat "$HOME/args")
assert_eq "widget inserted after restart" "cmd $HOME/custom |$((12 + ${#HOME}))" "$out"
assert_contains "restart uses full height" "--height=100%" "$args"
assert_contains "restart restores query" "foo" "$args"
assert_eq "source ran once" "1" "$(wc -l < "$counter" | tr -d ' ')"

echo "== malformed bindings are skipped =="
out=$(FAKE_OUT="" FCB_BINDINGS="$binds" run_widget "cmd " 4 2>/dev/null)
assert_eq "widget survives bad binding lines" "cmd |4" "$out"

echo "$PASS $FAIL"
