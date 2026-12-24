#!/usr/bin/env bash
# rg plugin: entry config, source, filter, result, preview, info, bindings, jump.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p "$WORKDIR/src"
printf 'line one\nneedle here\nline three\nline four\nline five\n' > "$WORKDIR/src/main.c"
printf 'nothing\n' > "$WORKDIR/src/my:file \"x\".txt"

fake_rg=$WORKDIR/fake-rg
cat > "$fake_rg" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${FAKE_RG_LOG:-/dev/null}"
printf '%s' "$FAKE_RG_PATH"
printf '\0'
printf '%s\n' "42:17:return needle;	value"
printf '%s' "$FAKE_RG_PATH"
printf '\0'
printf '%s\n' "50:1:needle second"
printf '%s' "${FAKE_RG_PATH2-$FAKE_RG_PATH}"
printf '\0'
printf '%s\n' "7:3:needle again"
EOF
chmod +x "$fake_rg"
tmp=$(mktemp -d)
export FAKE_RG_PATH="$WORKDIR/src/main.c"
export FAKE_RG_PATH2="$WORKDIR/src/my:file \"x\".txt"
export FAKE_RG_LOG=$WORKDIR/rg.log

run_source() {
    env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
        FCB_RG_BIN="$fake_rg" FCB_RG_PATTERN='needle' FCB_RG_PATH="$WORKDIR/src" \
        FCB_RG_COLOR=0 "$@" bash "$ROOT/plugins/rg/fcb-rg-source"
}

echo "== entry config =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg \
      bash -c 'source "$1"; printf "%s|%s|%s|%s|%s|%s|%s|%s|%s" "$FCB_RG_DIR" "$FCB_SOURCE" "$FCB_RESULT" "$FCB_BINDINGS" "$FCB_PREVIEW_COMMAND" "$FCB_INFO_COMMAND" "$FCB_HELP" "$FCB_PREVIEW" "$FCB_FZF_OPTS_EXTRA"' _ "$SCRIPT")
assert_contains "rg entry sets dir" "plugins/rg" "$out"
assert_contains "rg entry sets source" "plugins/rg/fcb-rg-source" "$out"
assert_contains "rg entry sets result" "plugins/rg/fcb-rg-result" "$out"
assert_contains "rg entry sets bindings" "plugins/rg/fcb-rg-bindings" "$out"
assert_contains "rg entry sets preview" "fcb-rg-preview {2} {3}" "$out"
assert_contains "rg entry sets info" "fcb-rg-info" "$out"
assert_contains "rg entry sets help" "plugins/rg/fcb-help" "$out"
assert_contains "rg preview window is horizontal under picker" "--preview-window=down:50%:wrap" "$out"
assert_contains "rg matches text field only" "--nth=2" "$out"
assert_contains "rg template keeps path out of matching" "--with-nth '{1}" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg \
      FCB_RG_PREVIEW_WINDOW=up:30%:wrap \
      bash -c 'source "$1"; printf "%s" "$FCB_PREVIEW"' _ "$SCRIPT")
assert_eq "rg preview window option can be overridden" "--preview-window=up:30%:wrap" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg \
      FCB_RG_INFO=0 FCB_RG_PREVIEW=0 \
      bash -c 'source "$1"; printf "%s|%s" "$FCB_PREVIEW_COMMAND" "$FCB_INFO_COMMAND"' _ "$SCRIPT")
assert_eq "rg can disable preview and info" "|" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg \
      bash -c 'source "$1"; printf "%s" "${FCB_FZF_OPTS_EXTRA-}"' _ "$SCRIPT")
assert_contains "rg default matches text field only" "--nth=2" "$out"
assert_not_contains "rg default keeps fzf fuzzy matching" "--disabled" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg \
      FCB_RG_LIVE=1 bash -c 'source "$1"; printf "%s" "$FCB_FZF_OPTS_EXTRA"' _ "$SCRIPT")
assert_contains "rg live mode adds disabled" "--disabled" "$out"
assert_contains "rg live mode keeps text field match" "--nth=2" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg \
      FCB_RG_LIVE=1 FCB_RG_PATTERN=needle bash -c 'source "$1"; printf "%s" "$FCB_FZF_OPTS_EXTRA"' _ "$SCRIPT")
assert_contains "rg live mode sets initial query" "--query 'needle'" "$out"

echo "== source records =="
out=$(run_source)
assert_eq "source records have 4 fields" "4" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_eq "default shows one match per file" "2" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_not_contains "default drops extra match in same file" $'\t50 1\t' "$out"
out=$(run_source FCB_RG_ONE_PER_FILE=0)
assert_eq "one per file off shows all matches" "3" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_contains "one per file off keeps extra match" $'\t50 1\t' "$out"
printf '0\n' > "$tmp/rg/one-per-file"
out=$(run_source)
assert_eq "state file turns one per file off" "3" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
rm -f "$tmp/rg/one-per-file"
assert_eq "source display starts at CWD" "src/main.c:42:17:" "$(printf '%s\n' "$out" | head -1 | cut -f1)"
assert_eq "source field 4 is match text" "return needle; value" "$(printf '%s\n' "$out" | head -1 | cut -f4)"
assert_contains "source field 2 still full path" "$WORKDIR/src/main.c" "$(printf '%s\n' "$out" | cut -f2)"
out=$(run_source FCB_CWD="$WORKDIR/src")
assert_contains "source display relative to CWD root" "main.c:42:17:" "$(printf '%s\n' "$out" | head -1 | cut -f1)"
mkdir -p "$WORKDIR/elsewhere"
out=$(run_source FCB_CWD="$WORKDIR/elsewhere")
assert_contains "source display outside CWD stays relative" "../src/main.c:42:17:" "$(printf '%s\n' "$out" | head -1 | cut -f1)"
assert_not_contains "source display has no full path" "$WORKDIR/src/main.c:42" "$out"

# A directory word on the command line selects the rg search root.
: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_PATH='' FCB_WORD="$WORKDIR/src")
assert_contains "absolute directory word sets rg root" "-- needle $WORKDIR/src" "$(cat "$FAKE_RG_LOG")"
: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_PATH='' FCB_WORD='src/' FCB_CWD="$WORKDIR")
assert_contains "relative directory word with slash sets rg root" "-- needle $WORKDIR/src" "$(cat "$FAKE_RG_LOG")"
assert_contains "relative directory word display starts at CWD" "src/main.c:42:17:" "$out"
: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_PATH='' FCB_WORD='src' FCB_RG_PATH="$WORKDIR/elsewhere")
assert_contains "directory word wins over rg path" "-- needle $WORKDIR/src" "$(cat "$FAKE_RG_LOG")"
: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_PATH='' FCB_WORD='src/main.c')
assert_contains "file word keeps CWD root" "-- needle $WORKDIR" "$(cat "$FAKE_RG_LOG")"
: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_PATH='' FCB_WORD='no-such-dir/')
assert_contains "missing directory word keeps CWD root" "-- needle $WORKDIR" "$(cat "$FAKE_RG_LOG")"
assert_contains "source field 2 is absolute" "$WORKDIR/src/main.c" "$(printf '%s\n' "$out" | cut -f2)"
assert_contains "source field 3 is line and column" "42 17" "$(printf '%s\n' "$out" | cut -f3)"
assert_contains "colon space quote path survives" "my:file \"x\".txt" "$out"
assert_contains "tab in line becomes space" "needle; value" "$out"
color_rg=$WORKDIR/fake-rg-color
cat > "$color_rg" <<'EOF'
#!/usr/bin/env bash
printf '\033[0m\033[35m%s\033[0m\0' "$FAKE_RG_PATH"
printf '\033[0m\033[32m42\033[0m:\033[0m17\033[0m:return \033[1m\033[31mneedle\033[0m;\n'
EOF
chmod +x "$color_rg"
out=$(run_source FCB_RG_BIN="$color_rg" FCB_RG_PATH="$WORKDIR" FCB_RG_COLOR=0)
assert_contains "color off display starts relative" "src/main.c:42:17:" "$out"
assert_not_contains "source strips ansi when colour off" $'\033[' "$out"
assert_eq "color off keeps clean absolute path" "$WORKDIR/src/main.c" "$(printf '%s\n' "$out" | head -1 | cut -f2)"
assert_eq "color off keeps clean line and column" "42 17" "$(printf '%s\n' "$out" | head -1 | cut -f3)"
assert_eq "color off keeps clean match text" "return needle;" "$(printf '%s\n' "$out" | head -1 | cut -f4)"
out=$(run_source FCB_RG_BIN="$color_rg" FCB_RG_PATH="$WORKDIR" \
    FCB_RG_COLOR=1 NO_COLOR=0)
assert_not_contains "NO_COLOR=0 disables rg color" $'\033[' "$out"
out=$(run_source FCB_RG_BIN="$color_rg" FCB_RG_PATH="$WORKDIR" \
    FCB_RG_COLOR=1 FCB_FORCE_COLOR=1 NO_COLOR=0)
assert_contains "force color overrides NO_COLOR=0 for rg" $'\033[' "$out"
if command -v lscolors >/dev/null 2>&1; then
    out=$(run_source FCB_RG_BIN="$color_rg" FCB_RG_PATH="$WORKDIR" \
        FCB_RG_COLOR=1 FCB_FORCE_COLOR=1 TERM=xterm LS_COLORS='di=01;34:*.c=01;35')
    assert_contains "colored rg path keeps rg color" $'\033[' "$(printf '%s\n' "$out" | head -1 | cut -f1)"
    plain=$(printf '%s\n' "$out" | sed $'s/\033\\[[0-9;]*[A-Za-z]//g')
    assert_contains "colored rg display starts relative" "src/main.c:42:17:" "$(printf '%s\n' "$plain" | head -1 | cut -f1)"
    assert_eq "colored rg keeps clean absolute path" "$WORKDIR/src/main.c" "$(printf '%s\n' "$out" | head -1 | cut -f2)"
    assert_eq "colored rg keeps clean line and column" "42 17" "$(printf '%s\n' "$out" | head -1 | cut -f3)"
    assert_eq "colored rg keeps clean match text" "return needle;" "$(printf '%s\n' "$out" | head -1 | cut -f4)"
    assert_not_contains "colored rg path has no duplicated reset" $'\033[0m\n' "$(printf '%s\n' "$out" | head -1)"
fi

out=$(run_source FCB_RG_MAX_LINES=1)
assert_eq "max lines limits output" "1" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"

out=$(run_source FCB_RG_COLUMN=0 FCB_RG_RELATIVE=0)
assert_eq "column off omits column" "$WORKDIR/src/main.c:42:" "$(printf '%s\n' "$out" | head -1 | cut -f1)"
assert_contains "relative off shows absolute display" "$WORKDIR/src/main.c:42:" "$out"

: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_PATTERN='-needle' FCB_RG_FIXED=1 FCB_RG_WORD=1 FCB_RG_CASE=insensitive)
assert_contains "pattern starting dash passed after --" "-- -needle" "$(cat "$FAKE_RG_LOG")"
assert_contains "fixed flag passed" "-F" "$(cat "$FAKE_RG_LOG")"
assert_contains "word flag passed" "-w" "$(cat "$FAKE_RG_LOG")"
assert_contains "insensitive flag passed" "-i" "$(cat "$FAKE_RG_LOG")"
assert_contains "line buffered flag passed" "--line-buffered" "$(cat "$FAKE_RG_LOG")"

: > "$FAKE_RG_LOG"
out=$(run_source FCB_GITIGNORE=0)
assert_contains "FCB_GITIGNORE=0 adds --no-ignore" "--no-ignore" "$(cat "$FAKE_RG_LOG")"
: > "$FAKE_RG_LOG"
out=$(run_source FCB_RG_NO_IGNORE=1)
assert_contains "FCB_RG_NO_IGNORE=1 adds --no-ignore" "--no-ignore" "$(cat "$FAKE_RG_LOG")"
: > "$FAKE_RG_LOG"
out=$(run_source)
assert_not_contains "default rg honors gitignore" "--no-ignore" "$(cat "$FAKE_RG_LOG")"

echo "== missing rg and empty pattern =="
rc=0; out=$(run_source FCB_RG_BIN=no-such-rg 2>&1) || rc=$?
assert_eq "missing rg exit 1" "1" "$rc"
assert_contains "missing rg message" "install ripgrep" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
    FCB_RG_PATTERN='' FCB_RG_BIN="$fake_rg" FCB_RG_PATH="$WORKDIR/src" \
    bash "$ROOT/plugins/rg/fcb-rg-source")
assert_contains "empty pattern lists all lines" "main.c:42:17:" "$out"

echo "== filter =="
records=$(printf 'short\t/a\t1 1\n%s\t/b\t2 2\n' "$(printf 'x%.0s' {1..300})")
out=$(printf '%s\n' "$records" | env FCB_BIN="$ROOT/scripts" FCB_RG_MAX_COLS=20 \
    FCB_RG_COLOR=0 bash "$ROOT/plugins/rg/fcb-rg-filter")
assert_eq "filter keeps 3 fields" "3" "$(printf '%s\n' "$out" | sed -n '2p' | awk -F'\t' '{print NF}')"
assert_eq "filter truncates display" "20" "$(printf '%s\n' "$out" | sed -n '2p' | cut -f1 | wc -c | awk '{print $1-1}')"
assert_contains "filter adds ellipsis" "..." "$out"
out=$(printf 'a\033[31mred\033[0m\t/p\t1 1\n' | env FCB_BIN="$ROOT/scripts" \
    FCB_RG_COLOR=0 bash "$ROOT/plugins/rg/fcb-rg-filter")
assert_not_contains "filter strips ansi when colour off" $'\033[' "$out"
out=$(printf 'd\t/a\t1 1\ttext only\n' | env FCB_BIN="$ROOT/scripts" \
    FCB_RG_COLOR=0 bash "$ROOT/plugins/rg/fcb-rg-filter")
assert_eq "filter keeps 4th match text field" "text only" "$(printf '%s\n' "$out" | cut -f4)"
out=$(printf 'a\033[31mred\033[0m\t/p\t1 1\n' | env FCB_BIN="$ROOT/scripts" \
    FCB_RG_COLOR=1 FCB_FORCE_COLOR=1 TERM=xterm \
    bash "$ROOT/plugins/rg/fcb-rg-filter")
assert_contains "filter keeps ansi when colour on" $'\033[' "$out"
echo "== fzf query matching =="
if command -v fzf >/dev/null 2>&1; then
    zw=$'\u200b'
    recs=$(printf 'src/main.c:42:17:\t%s\t42 17\treturn needle;\nother.c:1:1:\t%s\t1 1\tother\n' "$WORKDIR/src/main.c" "$WORKDIR/other.c")
    out=$(printf '%s\n' "$recs" | fzf --filter=needle --delimiter "\t|$zw" \
        --with-nth "{1}${zw}{4}" --nth=2 --accept-nth=2)
    assert_contains "fzf query matches source text" "$WORKDIR/src/main.c" "$out"
    rc=0
    out=$(printf '%s\n' "$recs" | fzf --filter=src/main --delimiter "\t|$zw" \
        --with-nth "{1}${zw}{4}" --nth=2 --accept-nth=2) || rc=$?
    assert_eq "fzf query ignores path" "1" "$rc"
fi

echo "== result formats =="
records=$(printf 'd\t/abs/a.txt\t42 17\nd\t/abs/a.txt\t42 17\nd\t/abs/b.txt\t7 1\n')
out=$(printf '%s\n' "$records" | env FCB_BIN="$ROOT/scripts" \
    bash "$ROOT/plugins/rg/fcb-rg-result")
assert_eq "default result format is path only" "$(printf '/abs/a.txt\n/abs/b.txt')" "$out"
out=$(printf '%s\n' "$records" | env FCB_BIN="$ROOT/scripts" FCB_RG_RESULT_FORMAT=path-line \
    bash "$ROOT/plugins/rg/fcb-rg-result")
assert_eq "path-line result deduped" "$(printf '/abs/a.txt:42\n/abs/b.txt:7')" "$out"
out=$(printf '%s\n' "$records" | env FCB_BIN="$ROOT/scripts" FCB_RG_RESULT_FORMAT=path-line-column \
    FCB_RG_DEDUPE=0 bash "$ROOT/plugins/rg/fcb-rg-result")
assert_contains "column format" "/abs/a.txt:42:17" "$out"
assert_eq "dedupe off keeps duplicates" "3" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
out=$(printf '%s\n' "$records" | env FCB_BIN="$ROOT/scripts" FCB_RG_RESULT_FORMAT=path \
    bash "$ROOT/plugins/rg/fcb-rg-result")
assert_eq "path format dedupes paths" "$(printf '/abs/a.txt\n/abs/b.txt')" "$out"
out=$(printf '/abs/c.txt\n' | env FCB_BIN="$ROOT/scripts" FCB_RG_RESULT_FORMAT=path-line \
    bash "$ROOT/plugins/rg/fcb-rg-result")
assert_eq "bare path defaults to line 1" "/abs/c.txt:1" "$out"
printf 'd\t/abs/a.txt\t42 17\nd\t/abs/a.txt\t50 3\nd\t/abs/b.txt\t7 1\n' > "$tmp/list"
out=$(printf '/abs/a.txt\n/abs/a.txt\n/abs/b.txt\n' | env FCB_BIN="$ROOT/scripts" \
    FCB_SESSION_DIR="$tmp" FCB_RG_RESULT_FORMAT=path-line-column \
    bash "$ROOT/plugins/rg/fcb-rg-result")
assert_contains "bare path recovers line and column" "/abs/a.txt:42:17" "$out"
assert_contains "repeated path uses next match" "/abs/a.txt:50:3" "$out"
assert_contains "other bare path recovers line" "/abs/b.txt:7:1" "$out"
rm -f "$tmp/list"

echo "== preview =="
out=$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PREVIEW_CONTEXT=1 \
    FCB_RG_PREVIEW_HIGHLIGHT=sed FCB_RG_COLOR=0 \
    bash "$ROOT/plugins/rg/fcb-rg-preview" "$WORKDIR/src/main.c" "2 1")
assert_contains "preview shows matching line" "needle here" "$out"
assert_not_contains "preview limits context" "line four" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_RG_PREVIEW_CONTEXT=1 FCB_RG_PREVIEW_HIGHLIGHT=sed \
    NO_COLOR=1 bash "$ROOT/plugins/rg/fcb-rg-preview" "$WORKDIR/src/main.c" "2 1")
assert_not_contains "preview colorless with NO_COLOR" $'\033[' "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FZF_PREVIEW_LINES=5 \
    FCB_RG_PREVIEW_HIGHLIGHT=sed FCB_RG_COLOR=0 \
    bash "$ROOT/plugins/rg/fcb-rg-preview" "$WORKDIR/src/main.c" "2 1")
assert_eq "preview centers match with top pad" $'\nline one\nneedle here\nline three\nline four' "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PREVIEW_CONTEXT=1 \
    FCB_RG_PREVIEW_HIGHLIGHT=sed FCB_FORCE_COLOR=1 FCB_RG_COLOR=1 \
    bash "$ROOT/plugins/rg/fcb-rg-preview" "$WORKDIR/src/main.c" "2 1")
assert_contains "preview highlights match line" $'\033[7mneedle here\033[0m' "$out"
batbin=$WORKDIR/batbin; mkdir -p "$batbin"
cat > "$batbin/bat" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$FAKE_BAT_LOG"
printf 'BAT PREVIEW\n'
EOF
chmod +x "$batbin/bat"
out=$(env PATH="$batbin:$PATH" FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" \
    FAKE_BAT_LOG="$WORKDIR/bat.log" FCB_RG_PREVIEW_HIGHLIGHT=bat \
    FCB_RG_PREVIEW_CONTEXT=1 FCB_RG_COLOR=0 \
    bash "$ROOT/plugins/rg/fcb-rg-preview" "$WORKDIR/src/main.c" "2 1")
assert_contains "preview uses bat output" "BAT PREVIEW" "$out"
assert_contains "preview bat disables paging" "--paging=never" "$(cat "$WORKDIR/bat.log")"
cat > "$batbin/bat" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$batbin/bat"
out=$(env PATH="$batbin:$PATH" FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" \
    FCB_RG_PREVIEW_HIGHLIGHT=bat FCB_RG_PREVIEW_CONTEXT=1 FCB_RG_COLOR=0 \
    bash "$ROOT/plugins/rg/fcb-rg-preview" "$WORKDIR/src/main.c" "2 1")
assert_contains "preview falls back when bat is empty" "needle here" "$out"

echo "== info =="
out=$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PATTERN='' \
    FZF_MATCH_COUNT=0 bash "$ROOT/plugins/rg/fcb-rg-info")
assert_contains "info empty pattern means all lines" "rg: *" "$out"
assert_eq "source writes file count" "2" "$(cat "$tmp/rg/files")"
printf 'd\t/abs/a.txt\t42 17\nd\t/abs/a.txt\t50 1\n' > "$tmp/list"
rm -f "$tmp/rg/files"
out=$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PATTERN=needle \
    FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=2 FZF_POS=1 \
    bash "$ROOT/plugins/rg/fcb-rg-info")
assert_contains "info shows pattern and counts" "2 matches in 1 files" "$out"
assert_contains "info shows current line" "line 42" "$out"
printf '7' > "$tmp/rg/files"
out=$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PATTERN=needle \
    FZF_MATCH_COUNT=2 FZF_TOTAL_COUNT=2 FZF_POS=1 \
    bash "$ROOT/plugins/rg/fcb-rg-info")
assert_contains "info uses saved file count" "7 files" "$out"
rm -f "$tmp/rg/files"

echo "== bindings =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_contains "bindings reload key" "ctrl-r" "$out"
assert_contains "bindings reload pipeline" "fcb-rg-source" "$out"
assert_contains "bindings prompt key" "alt-/" "$out"
assert_contains "bindings prompt helper" "fcb-rg-pattern" "$out"
assert_contains "bindings preview change" "change-preview-window" "$out"
assert_contains "bindings context key" "alt-c" "$out"
assert_contains "bindings one per file key" "alt-o" "$out"
assert_contains "bindings one per file toggle helper" "toggle-one-per-file" "$out"
assert_contains "bindings live change reload" "change" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_RG_LIVE=1 bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_contains "bindings live uses query helper" "fcb-rg-query' {q}" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_RG_BIND_PROMPT='' FCB_RG_BIND_PREVIEW='' \
    bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_not_contains "empty prompt binding disabled" "fcb-rg-pattern" "$out"
assert_not_contains "empty preview binding disabled" "change-preview-window" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_RG_LIVE=0 bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_not_contains "live off drops change binding" "fcb-rg-query" "$out"
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/rg/fcb-rg-bindings")
assert_not_contains "default drops live change binding" "fcb-rg-query" "$out"

echo "== live query =="
rm -f "$tmp/rg/pattern"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" \
    FCB_RG_BIN="$fake_rg" FCB_RG_PATH="$WORKDIR/src" FCB_RG_COLOR=0 \
    bash "$ROOT/plugins/rg/fcb-rg-query" 'needle')
assert_contains "live query runs rg" "main.c:42:17:" "$out"
assert_eq "live query saves pattern" "needle" "$(cat "$tmp/rg/pattern")"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" \
    FCB_RG_BIN="$fake_rg" FCB_RG_PATH="$WORKDIR/src" FCB_RG_COLOR=0 \
    bash "$ROOT/plugins/rg/fcb-rg-query" '')
assert_contains "empty live query lists all lines" "main.c:42:17:" "$out"
assert_eq "empty live query saves empty pattern" "" "$(cat "$tmp/rg/pattern")"

echo "== state and pattern prompt =="
env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" \
    bash "$ROOT/plugins/rg/fcb-rg-state" set pattern 'abc' >/dev/null
assert_eq "state set and get" "abc" "$(env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" bash "$ROOT/plugins/rg/fcb-rg-state" get pattern)"
env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" \
    bash "$ROOT/plugins/rg/fcb-rg-state" cycle-context
assert_eq "state cycles context" "30" "$(cat "$tmp/rg/preview-context")"
env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" \
    bash "$ROOT/plugins/rg/fcb-rg-state" toggle-one-per-file
assert_eq "state toggles one per file off" "0" "$(cat "$tmp/rg/one-per-file")"
env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" \
    bash "$ROOT/plugins/rg/fcb-rg-state" toggle-one-per-file
assert_eq "state toggles one per file on" "1" "$(cat "$tmp/rg/one-per-file")"
rm -f "$tmp/rg/one-per-file"
printf 'newpat\n' | env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PATTERN='' \
    bash "$ROOT/plugins/rg/fcb-rg-pattern" >/dev/null 2>&1
assert_eq "pattern prompt saves pattern" "newpat" "$(cat "$tmp/rg/pattern")"
printf ':clear\n' | env FCB_BIN="$ROOT/scripts" FCB_SESSION_DIR="$tmp" FCB_RG_PATTERN='' \
    bash "$ROOT/plugins/rg/fcb-rg-pattern" >/dev/null 2>&1
assert_eq "pattern prompt clears pattern" "" "$(cat "$tmp/rg/pattern")"
rm -f "$tmp/rg/pattern" "$tmp/rg/preview-context"

echo "== jump helper =="
fakebin=$WORKDIR/bin; mkdir -p "$fakebin"
cat > "$fakebin/fzf" <<'EOF'
#!/usr/bin/env bash
cat >/dev/null
printf '%s\n' "$FAKE_FZF_OUT"
EOF
chmod +x "$fakebin/fzf"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
    FCB_RG_BIN="$fake_rg" FCB_RG_PATTERN=needle FCB_RG_PATH="$WORKDIR/src" FCB_RG_COLOR=0 \
    PATH="$fakebin:$PATH" FAKE_FZF_OUT="$WORKDIR/src/main.c" \
    bash "$ROOT/plugins/rg/fcb-rg-jump" pick >/dev/null
assert_eq "jump pick saves target" "$WORKDIR/src/main.c" "$(cat "$tmp/rg/jump-target")"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
    FCB_FS_DIR="$ROOT/plugins/fs" bash "$ROOT/plugins/rg/fcb-rg-jump" --reload)
assert_contains "jump reload prints reload" "reload(" "$out"
assert_contains "jump reload clears query" "clear-query" "$out"
assert_contains "jump reload sets fs root" "root=$WORKDIR/src" "$(cat "$tmp/fs/state")"
assert_eq "jump reload writes cursor target" "$WORKDIR/src/main.c" "$(cat "$tmp/fs/cursor-target")"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
    FCB_FS_DIR="$ROOT/plugins/fs" bash "$ROOT/plugins/rg/fcb-rg-jump" --reload)
assert_eq "jump reload with no target" "clear-query" "$out"

echo "== filesystem jump binding and modes =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_contains "fs emits rg switch binding" "alt-/" "$out"
assert_contains "fs rg switch uses fcb-plugins" "fcb-plugins" "$out"
assert_contains "fs rg switch selects rg" "select rg" "$out"
assert_contains "fs rg switch aborts to reload" "+abort" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_RG_JUMP_BIND='' \
    bash "$ROOT/plugins/fs/fcb-bindings-fs")
assert_not_contains "empty switch binding disabled" "select rg" "$out"

# Jump reload keeps the filesystem mode: directory only, files only/no nav,
# or subdirectories with navigation on.
for mode in 'subdirs=0 depth=1 kind=all nav=1' \
            'subdirs=0 depth=1 kind=files nav=0' \
            'subdirs=1 depth=5 kind=all nav=1'; do
    mkdir -p "$tmp/fs" "$tmp/rg"
    printf 'root=%q\nprefix=%q\nhidden=1\nsubdirs=0\ndepth=1\nsets=%q\nkind=all\nsize=0\nnav=1\nsource=%q\nsource_prev=%q\n' \
        "$WORKDIR" '' '' '' '' > "$tmp/fs/state"
    for pair in $mode; do
        key=${pair%%=*}
        value=${pair#*=}
        sed -i "/^$key=/c\\$key=$value" "$tmp/fs/state"
    done
    printf '%s' "$WORKDIR/src/main.c" > "$tmp/rg/jump-target"
    out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" \
        FCB_WORD='' FCB_FS_DIR="$ROOT/plugins/fs" \
        bash "$ROOT/plugins/rg/fcb-rg-jump" --reload)
    assert_contains "jump reload in mode $mode" "reload(" "$out"
    assert_contains "jump sets root in mode $mode" "root=$WORKDIR/src" "$(cat "$tmp/fs/state")"
    assert_eq "jump cursor target in mode $mode" "$WORKDIR/src/main.c" "$(cat "$tmp/fs/cursor-target")"
    for pair in $mode; do
        assert_contains "jump keeps $pair" "$pair" "$(cat "$tmp/fs/state")"
    done
done

echo "== cli =="
out=$(env FCB_BIN="$ROOT/scripts" bash "$ROOT/plugins/rg/fcb-rg" --help)
assert_contains "cli help shows pattern option" "--pattern" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
