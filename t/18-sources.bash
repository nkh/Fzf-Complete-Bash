#!/usr/bin/env bash
# Named filesystem sources: toggle, cycle, picker, failure fallback, info label.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

DEF="$ROOT/plugins/fs"
export FCB_BIN="$ROOT/scripts"
export FCB_SOURCE="$DEF/fcb-source-fs" FCB_FILTER="$DEF/fcb-filter-fs"

mkdir -p sub
touch alpha.txt sub/nested.txt

fake_source=$WORKDIR/fake-source
cat > "$fake_source" <<'SRC'
#!/usr/bin/env bash
printf '\t%s\t0 0 f\n' "$1"
SRC
chmod +x "$fake_source"
source_alt="$fake_source $WORKDIR/alpha.txt"
source_beta="$fake_source $WORKDIR/sub/nested.txt"

tmp=$(mktemp -d)
envs=(FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_MODE=widget
    FCB_BIN="$ROOT/scripts" FCB_SOURCE="$DEF/fcb-source-fs" FCB_FILTER="$DEF/fcb-filter-fs"
    FCB_SOURCES_alt="$source_alt" FCB_SOURCES_beta="$source_beta"
    FCB_SOURCE_TOGGLE=alt)

env "${envs[@]}" bash "$DEF/fcb-list" >/dev/null
assert_contains "state defaults source empty" "source=''" "$(cat "$tmp/fs/state")"

echo "== set-source =="
env "${envs[@]}" bash "$DEF/fcb-fs-state" set-source alt
assert_contains "state source set" "source=alt" "$(cat "$tmp/fs/state")"
out=$(env "${envs[@]}" bash "$DEF/fcb-source-fs")
assert_contains "named source replaces find" "$WORKDIR/alpha.txt" "$out"
assert_not_contains "named source output only" "sub/nested.txt" "$out"
out=$(env "${envs[@]}" bash "$DEF/fcb-filter-fs" <<< "$out")
assert_contains "named source works with filter" "alpha.txt" "$out"
out=$(env "${envs[@]}" bash "$DEF/fcb-info")
assert_contains "info shows active source label" "alt>" "$out"

echo "== missing source keeps old source =="
env "${envs[@]}" bash "$DEF/fcb-fs-state" set-source nope
assert_contains "unknown source keeps state" "source=alt" "$(cat "$tmp/fs/state")"
assert_contains "unknown source status" "source not defined: nope" "$(cat "$tmp/fs/status")"

echo "== toggle =="
env "${envs[@]}" bash "$DEF/fcb-fs-state" set-source '' >/dev/null
env "${envs[@]}" bash "$DEF/fcb-fs-state" toggle-source
assert_contains "toggle turns source on" "source=alt" "$(cat "$tmp/fs/state")"
env "${envs[@]}" bash "$DEF/fcb-fs-state" toggle-source
assert_contains "toggle turns source off" "source=''" "$(cat "$tmp/fs/state")"

echo "== cycle =="
env "${envs[@]}" bash "$DEF/fcb-fs-state" set-source '' >/dev/null
env "${envs[@]}" bash "$DEF/fcb-fs-state" cycle-source
assert_contains "cycle first" "source=alt" "$(cat "$tmp/fs/state")"
env "${envs[@]}" bash "$DEF/fcb-fs-state" cycle-source
assert_contains "cycle second" "source=beta" "$(cat "$tmp/fs/state")"
env "${envs[@]}" bash "$DEF/fcb-fs-state" cycle-source
assert_contains "cycle wraps to default" "source=''" "$(cat "$tmp/fs/state")"

echo "== failing source reverts and shows status =="
bad_source=$WORKDIR/bad-source
printf '#!/usr/bin/env bash\nexit 1\n' > "$bad_source"
chmod +x "$bad_source"
env "${envs[@]}" FCB_SOURCES_bad="$bad_source" bash "$DEF/fcb-fs-state" set-source alt >/dev/null
env "${envs[@]}" FCB_SOURCES_bad="$bad_source" bash "$DEF/fcb-fs-state" set-source bad >/dev/null
assert_contains "bad source stored before reload" "source=bad" "$(cat "$tmp/fs/state")"
out=$(env "${envs[@]}" FCB_SOURCES_bad="$bad_source" bash "$DEF/fcb-source-fs")
assert_contains "failed source falls back to previous" "alpha.txt" "$out"
assert_not_contains "failed source does not keep sub file" "nested.txt" "$out"
assert_contains "failure returns to previous source" "source=alt" "$(cat "$tmp/fs/state")"
assert_contains "failure status written" "source failed: bad" "$(cat "$tmp/fs/status")"

echo "== picker with fake fzf =="
fake_bin=$HOME/fakebin; mkdir -p "$fake_bin"
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > /dev/null
[[ ${FAKE_FZF_RC:-0} == 0 ]] && printf '%s\n' "$FAKE_PICK"
exit "${FAKE_FZF_RC:-0}"
FZF
chmod +x "$fake_bin/fzf"
env "${envs[@]}" bash "$DEF/fcb-fs-state" set-source '' >/dev/null
PATH="$fake_bin:$PATH" FAKE_PICK=beta env "${envs[@]}" PATH="$fake_bin:$PATH" \
    bash "$DEF/fcb-source-picker" pick
assert_eq "picker writes choice" "beta" "$(cat "$tmp/fs/source-pick")"
out=$(env "${envs[@]}" bash "$DEF/fcb-source-picker" check)
assert_contains "picker check reloads list" "reload(" "$out"
assert_contains "picker applies source" "source=beta" "$(cat "$tmp/fs/state")"
out=$(env "${envs[@]}" bash "$DEF/fcb-source-picker" check)
assert_eq "picker check without pick ignores" "ignore" "$out"

env "${envs[@]}" bash "$DEF/fcb-fs-state" set-source alt >/dev/null
env "${envs[@]}" PATH="$fake_bin:$PATH" FAKE_FZF_RC=130 FAKE_PICK=beta \
    bash "$DEF/fcb-source-picker" pick
[[ ! -f $tmp/fs/source-pick ]] && { echo "  PASS  cancelled picker writes nothing"; PASS=$((PASS+1)); } || { echo "  FAIL  cancelled picker wrote a pick"; FAIL=$((FAIL+1)); }
out=$(env "${envs[@]}" bash "$DEF/fcb-source-picker" check)
assert_eq "cancelled picker keeps source" "ignore" "$out"
assert_contains "cancelled picker source unchanged" "source=alt" "$(cat "$tmp/fs/state")"

echo "== bindings =="
out=$(env "${envs[@]}" bash "$DEF/fcb-bindings-fs")
assert_contains "source toggle binding present" "toggle-source" "$out"
assert_contains "source cycle binding present" "cycle-source" "$out"
assert_contains "source picker binding present" "fcb-source-picker" "$out"
assert_contains "source action clears query" "clear-query+first" "$out"
out=$(env FCB_BIN="$ROOT/scripts" bash "$DEF/fcb-bindings-fs")
assert_not_contains "no source bindings without named sources" "toggle-source" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
