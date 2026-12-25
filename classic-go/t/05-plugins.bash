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
        FAILS=$((FAILS + 1))
    fi
}
contains() {
    local name=$1 needle=$2 hay=$3
    if [[ $hay == *"$needle"* ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name missing=[$needle]" >> "$OUT"
        FAILS=$((FAILS + 1))
    fi
}
not_contains() {
    local name=$1 needle=$2 hay=$3
    if [[ $hay != *"$needle"* ]]; then
        echo "PASS $name" >> "$OUT"
    else
        echo "FAIL $name unexpected=[$needle]" >> "$OUT"
        FAILS=$((FAILS + 1))
    fi
}
EOF
)

fresh_log() {
    LOG=$(mktemp -d)
    export FAKE_FZF_LOG="$LOG"
}

show_checks() {
    local file=$1 line
    while IFS= read -r line; do
        case $line in
            "PASS "*) PASS=$((PASS + 1)); echo "  PASS  ${line#PASS }" ;;
            "FAIL "*) FAIL=$((FAIL + 1)); echo "  FAIL  ${line#FAIL }" ;;
        esac
    done < "$file"
}

echo "== git plugin =="
GITW="$WORK/gitrepo"
mkdir -p "$GITW/sub"
cd "$GITW" || exit 1
git init -q
git config user.email test@example.com
git config user.name Test
printf 'hello needle\nsecond line\nthird needle line\n' > a.txt
printf 'deep needle\n' > sub/c.txt
printf '*.log\n' > .gitignore
git add a.txt sub/c.txt .gitignore
git commit -qm init
printf 'changed\n' >> a.txt
printf 'new\n' > untracked.txt
printf 'ignored\n' > secret.log
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" "$FCB" --plugin git "$GITW" > "$HOME/git.out"
rc=$?
assert_eq "git rc" 0 "$rc"
assert_contains "git selected first row path" "$GITW/sub" "$(cat "$HOME/git.out")"
rows=$(cat "$LOG/stdin")
assert_contains "git shows sub dir" "sub/" "$rows"
assert_contains "git shows modified status" " M a.txt" "$rows"
assert_contains "git shows untracked status" "?? untracked.txt" "$rows"
assert_not_contains "git hides ignored" "secret.log" "$rows"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_GIT_SHOW_STATUS=0 "$FCB" --plugin git "$GITW" >/dev/null
rows=$(cat "$LOG/stdin")
assert_not_contains "git no status header" " M a.txt" "$rows"
assert_contains "git clean name without status" "a.txt" "$rows"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_GIT_UNTRACKED=0 "$FCB" --plugin git "$GITW" >/dev/null
rows=$(cat "$LOG/stdin")
assert_not_contains "git untracked off hides untracked" "untracked.txt" "$rows"
assert_contains "git untracked off keeps tracked" "a.txt" "$rows"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_GITIGNORE=0 "$FCB" --plugin git "$GITW" >/dev/null
rows=$(cat "$LOG/stdin")
assert_contains "git gitignore off shows ignored" "secret.log" "$rows"
fresh_log
mkdir -p "$WORK/notgit"
out=$(FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" "$FCB" --plugin git "$WORK/notgit")
assert_eq "git outside repo empty" "" "$out"

echo "== rg plugin =="
export FCB_RG_EXTRA_ARGS="--sort=path"
fresh_log
out=$(cd "$GITW" && FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle "$FCB" --plugin rg .)
rc=$?
assert_eq "rg rc" 0 "$rc"
rows=$(cat "$LOG/stdin")
assert_contains "rg row location" "a.txt:1:7" "$rows"
assert_contains "rg row text" "hello needle" "$rows"
assert_contains "rg row deep" "sub/c.txt:1:6" "$rows"
assert_not_contains "rg skips nonmatching" "second line" "$rows"
assert_not_contains "rg default one match per file" "third needle" "$rows"
assert_eq "rg default result path" "$GITW/a.txt" "$out"
fresh_log
out=$(cd "$GITW" && FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle FCB_RG_ONE_PER_FILE=0 "$FCB" --plugin rg .)
rows=$(cat "$LOG/stdin")
assert_contains "rg one per file off shows second match" "third needle" "$rows"
assert_contains "rg one per file binding" "alt-o:execute-silent(" "$(cat "$LOG/args")"
assert_contains "rg preview flip binding" "alt-x:change-preview-window(down:50%:wrap|right:50%:wrap)" "$(cat "$LOG/args")"
fresh_log
out=$(cd "$GITW" && FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle FCB_RG_RESULT_FORMAT=path-line "$FCB" --plugin rg .)
assert_eq "rg result path-line" "$GITW/a.txt:1" "$out"
args=$(cat "$LOG/args")
assert_contains "rg accept index field" "--accept-nth=3" "$args"
assert_contains "rg with-nth fields" "--with-nth=1,2" "$args"
assert_contains "rg match color" "--color=hl:#FE9F14" "$args"
out=$(cd "$GITW" && FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle FCB_RG_RESULT_FORMAT=path-line-column "$FCB" --plugin rg .)
assert_eq "rg result path-line-column" "$GITW/a.txt:1:7" "$out"
printf 'hidden needle\n' > "$GITW/.hidden.txt"
fresh_log
out=$(cd "$GITW" && FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=NEEDLE "$FCB" --plugin rg .)
assert_eq "rg smart case uppercase no match" "" "$out"
fresh_log
out=$(cd "$GITW" && FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=NEEDLE FCB_RG_CASE=insensitive "$FCB" --plugin rg .)
assert_eq "rg case insensitive matches" "$GITW/a.txt" "$out"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle FCB_RG_WORD=1 "$FCB" --plugin rg "$GITW" >/dev/null
rows=$(cat "$LOG/stdin")
assert_contains "rg word matches boundary" "hello needle" "$rows"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle FCB_RG_HIDDEN=1 "$FCB" --plugin rg "$GITW" >/dev/null
rows=$(cat "$LOG/stdin")
assert_contains "rg hidden includes hidden file" ".hidden.txt" "$rows"
assert_contains "rg info command" "--info-command" "$(cat "$LOG/args")"
# rg preview and info through a scripted session
fresh_log
cat > "$LOG/rg.sh" <<'EOF'
set -uo pipefail
T=$FCB_SESSION_DIR; F=$TEST_FCB
"$F" __preview 1 > "$FAKE_FZF_LOG/preview"
out=$(FZF_POS=1 FZF_MATCH_COUNT=1 FZF_TOTAL_COUNT=1 "$F" __info)
echo "PASS rg info" >> "$FAKE_FZF_LOG/checks"
[[ $out == *"rg: needle"* ]] && echo "PASS rg info prompt" >> "$FAKE_FZF_LOG/checks" || echo "FAIL rg info prompt [$out]" >> "$FAKE_FZF_LOG/checks"
grep -q "hello needle" "$FAKE_FZF_LOG/preview" && echo "PASS rg preview match" >> "$FAKE_FZF_LOG/checks" || echo "FAIL rg preview match" >> "$FAKE_FZF_LOG/checks"
grep -q "^> " "$FAKE_FZF_LOG/preview" && echo "PASS rg preview marker" >> "$FAKE_FZF_LOG/checks" || echo "FAIL rg preview marker" >> "$FAKE_FZF_LOG/checks"
echo 1
EOF
: > "$LOG/checks"
(cd "$GITW" && TEST_FCB="$FCB" FCB_RG_PATTERN=needle FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/rg.sh" FAKE_FZF_LOG="$LOG" "$FCB" --plugin rg . >/dev/null)
show_checks "$LOG/checks"

unset FCB_RG_EXTRA_ARGS

echo "== removed plugins and plugin switching =="
err=$("$FCB" --plugin template "$WORK" 2>&1 >/dev/null); rc=$?
assert_eq "template removed rc" 2 "$rc"
err=$("$FCB" --plugin fd "$WORK" 2>&1 >/dev/null); rc=$?
assert_eq "fd removed rc" 2 "$rc"
plugins=$("$FCB" --control plugins)
assert_not_contains "plugins list no fd" "fd" "$plugins"
assert_not_contains "plugins list no template" "template" "$plugins"
fresh_log
out=$(FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_PLUGINS='fs git' "$FCB" "$WORK" 2>/dev/null || true)
args=$(cat "$LOG/args")
assert_contains "plugin cycle binding present" "alt-p:execute-silent(" "$args"
assert_contains "plugin picker binding present" "alt-P:execute(" "$args"
assert_contains "fs preview flip binding" "alt-x:change-preview-window(right:65%:wrap|down:65%:wrap)" "$args"

# FCB_PLUGINS without FCB_PLUGIN starts the first listed plugin.
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_PLUGINS='rg git' FCB_RG_PATTERN=needle "$FCB" "$GITW" >/dev/null
assert_contains "plugin list starts first plugin" "--accept-nth=3" "$(cat "$LOG/args")"
assert_contains "rg plugin cycle binding present" "alt-p:execute-silent(" "$(cat "$LOG/args")"
assert_contains "rg plugin picker binding present" "alt-P:execute(" "$(cat "$LOG/args")"
# A single non-fs plugin toggles with fs.
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_PLUGINS='git' "$FCB" "$GITW" >/dev/null
assert_contains "single plugin cycles with fs" "alt-p:execute-silent(" "$(cat "$LOG/args")"
# An empty or fs-only list leaves alt-p unbound.
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_PLUGINS='fs' "$FCB" "$WORK" >/dev/null
assert_not_contains "fs-only list leaves cycle unbound" "alt-p:execute" "$(cat "$LOG/args")"
# Cycle from rg goes to the next listed plugin.
fresh_log
cat > "$LOG/cycle.sh" <<'EOF'
set -uo pipefail
F=$TEST_FCB; OUT=$FAKE_FZF_LOG
bind=$(grep -m1 '^alt-p:' "$OUT/args" || true)
if [[ -z $bind ]]; then
    echo "FAIL rg cycle binding missing" >> "$OUT/checks"
    exit 130
fi
if [[ ! -f $OUT/count ]]; then
    : > $OUT/count
    cmd=${bind#alt-p:execute-silent(}
    cmd=${cmd%%)+abort}
    cmd=${cmd//\{q\}/}
    bash -c "$cmd"
    exit 130
fi
if grep -Fxq -- "--accept-nth=4" "$OUT/args"; then
    echo "PASS rg cycle went to fs" >> "$OUT/checks"
else
    echo "FAIL rg cycle did not go to fs" >> "$OUT/checks"
fi
echo 1
EOF
: > "$LOG/checks"
(cd "$GITW" && TEST_FCB="$FCB" FCB_PLUGINS='rg fs' FCB_RG_PATTERN=needle FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/cycle.sh" FAKE_FZF_LOG="$LOG" "$FCB" "$GITW" >/dev/null)
show_checks "$LOG/checks"

# plugin switch restarts the picker in the same session
fresh_log
cat > "$LOG/switch.sh" <<'EOF'
set -uo pipefail
T=$FCB_SESSION_DIR; F=$TEST_FCB; OUT=$FAKE_FZF_LOG
if [[ ! -f $OUT/count ]]; then
    : > $OUT/count
    "$F" __plugin select git
    exit 130
fi
rows=$(cat "$OUT/stdin")
[[ $rows == *"sub/"* ]] && echo "PASS switch to git rows" >> "$OUT/checks" || echo "FAIL switch to git rows [$rows]" >> "$OUT/checks"
grep -q 'alt-u:' "$OUT/args" && echo "PASS switch to git bindings" >> "$OUT/checks" || echo "FAIL switch to git bindings" >> "$OUT/checks"
echo 1
EOF
: > "$LOG/checks"
(cd "$GITW" && TEST_FCB="$FCB" FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/switch.sh" FAKE_FZF_LOG="$LOG" "$FCB" --plugin fs . >/dev/null)
show_checks "$LOG/checks"

echo "== multiple roots ==="
mkdir -p "$WORK/extra/sub"
printf 'extra needle\n' > "$WORK/extra/e.txt"
fresh_log
out=$(FAKE_FZF_MODE=first FAKE_FZF_FIELD=3 FAKE_FZF_LOG="$LOG" FCB_RG_PATTERN=needle "$FCB" --plugin rg "$GITW" "$WORK/extra")
rows=$(cat "$LOG/stdin")
assert_contains "rg multi root first root" "a.txt:1:7" "$rows"
assert_contains "rg multi root second root" "e.txt:1:7" "$rows"
assert_contains "rg multi root result from second root" "$WORK/extra/e.txt" "$out"
fresh_log
out=$(FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" "$FCB" "$GITW" "$WORK/extra")
rows=$(cat "$LOG/stdin")
assert_contains "fs multi root lists first root" "a.txt" "$rows"
assert_contains "fs multi root lists second root" "e.txt" "$rows"
display=$(cut -f3 "$LOG/stdin")
assert_not_contains "fs multi root display is relative" "$GITW" "$display"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" "$FCB" "$GITW" "$GITW" >/dev/null
assert_eq "duplicate roots keep one entry" 1 "$(cut -f3 "$LOG/stdin" | grep -cx "a.txt" || true)"

echo "== nested gitignore =="
mkdir -p "$WORK/gi/sub"
printf '*.log\n!keep.log\n' > "$WORK/gi/.gitignore"
printf '*.tmp\n' > "$WORK/gi/sub/.gitignore"
printf 'x\n' > "$WORK/gi/root.log"
printf 'x\n' > "$WORK/gi/keep.log"
printf 'x\n' > "$WORK/gi/sub/drop.tmp"
printf 'x\n' > "$WORK/gi/sub/keep.txt"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_SHOW_HIDDEN=0 FCB_SCAN_SUBDIRS=1 FCB_SUBDIRS_DEPTH=2 "$FCB" "$WORK/gi" >/dev/null
rows=$(cat "$LOG/stdin")
assert_not_contains "gitignore root pattern pruned" "root.log" "$rows"
assert_contains "gitignore negation kept" "keep.log" "$rows"
assert_not_contains "nested gitignore pruned" "drop.tmp" "$rows"
assert_contains "nested gitignore keeps other" "keep.txt" "$rows"

echo "== rg syntax highlighted preview =="
cat > "$HOME/bat" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$BAT_LOG"
printf '\033[36mhello\033[0m \033[33mneedle\033[0m\n'
EOF
chmod +x "$HOME/bat"
cat > "$LOG/bat.sh" <<'EOF'
set -uo pipefail
T=$FCB_SESSION_DIR; F=$TEST_FCB; OUT=$FAKE_FZF_LOG
"$F" __preview 1 > "$OUT/preview"
grep -q $'\033\[36mhello' "$OUT/preview" && echo "PASS rg preview bat colour" >> "$OUT/checks" || echo "FAIL rg preview bat colour" >> "$OUT/checks"
grep -q -- '--highlight-line' "$BAT_LOG" && echo "PASS rg preview bat highlight" >> "$OUT/checks" || echo "FAIL rg preview bat highlight" >> "$OUT/checks"
grep -q -- '--line-range' "$BAT_LOG" && echo "PASS rg preview bat range" >> "$OUT/checks" || echo "FAIL rg preview bat range" >> "$OUT/checks"
echo 1
EOF
: > "$LOG/checks"
(cd "$GITW" && TEST_FCB="$FCB" BAT_LOG="$LOG/bat.args" PATH="$HOME:$PATH" FCB_COLOR=1 FCB_RG_COLOR=1 FCB_RG_PATTERN=needle FAKE_FZF_MODE=script FAKE_FZF_SCRIPT="$LOG/bat.sh" FAKE_FZF_LOG="$LOG" "$FCB" --plugin rg . >/dev/null)
show_checks "$LOG/checks"

echo "== project config =="
printf 'FCB_SHOW_SIZE=1\n' > "$WORK/.fcb.conf"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" "$FCB" "$WORK" >/dev/null
assert_contains "project config size column" "--with-nth=1,2,3" "$(cat "$LOG/args")"
fresh_log
FAKE_FZF_MODE=first FAKE_FZF_LOG="$LOG" FCB_PROJECT_CONFIG=0 "$FCB" "$WORK" >/dev/null
assert_contains "project config disabled" "--with-nth=1,3" "$(cat "$LOG/args")"
rm -f "$WORK/.fcb.conf"

finish
