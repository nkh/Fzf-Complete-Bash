#!/usr/bin/env bash
# Config is sourced Bash; environment set before load wins; hooks are exported to scripts.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

FCB_CTL="$ROOT/scripts/fcb-ctl"

conf=$HOME/test-config
cat > "$conf" <<'CFG'
FCB_HEIGHT='--height=40'
FCB_PATH_MARGIN=$((10 + 5))
FCB_JUNK='.svn foo'
FCB_BIND_TOGGLE_SIZE=alt-x
CFG

echo "== config is sourced bash =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG=$conf bash -c 'source "$1"; printf "%s|%s|%s|%s" "$FCB_HEIGHT" "$FCB_PATH_MARGIN" "$FCB_JUNK" "$FCB_BIND_TOGGLE_SIZE"' _ "$SCRIPT")
assert_eq "config overrides defaults" "--height=40|15|.svn foo|alt-x" "$out"

echo "== pre-set environment wins =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG=$conf FCB_HEIGHT=77 bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "env beats config" "77" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG=$conf FCB_HEIGHT=77 bash -c 'source "$1"; printf "%s" "$FCB_BIND_TOGGLE_SIZE"' _ "$SCRIPT")
assert_eq "other config keys still apply" "alt-x" "$out"

out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$conf" bash -c '
FCB_HEIGHT=88
source "$1"
a=$FCB_HEIGHT
_fcb_load_config
printf "%s|%s" "$a" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "non-exported pre-set wins before and after reload" "88|88" "$out"

out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$conf" bash -c '
source "$1"
export FCB_HEIGHT=91
_fcb_sync_env_overrides
_fcb_load_config
printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "environment exported after source is read on next load" "91" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" bash -c '
source "$1"
_fcb_apply_line_overrides "FCB_COLOR=0 FCB_PALETTE=high-contrast vim "
_fcb_load_config
printf "%s|%s|%s" "$FCB_COLOR" "$FCB_PALETTE" "$FCB_STATUS_COLOR_DELETED"' _ "$SCRIPT")
assert_contains "command-line color and palette apply" "0|high-contrast" "$out"
assert_contains "command-line palette selects status colors" $'\033[1;91m' "$out"

echo "== defaults and hooks =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" bash -c 'source "$1"; printf "%s|%s|%s" "$FCB_HEIGHT" "$FCB_FZF_OPTS" "$FCB_BIND_HELP"' _ "$SCRIPT")
assert_eq "template defaults" "--height=50%|--ansi --no-sort|alt-?" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" bash -c 'source "$1"; printf "%s|%s|%s|%s|%s|%s" "$FCB_SOURCE" "$FCB_FILTER" "$FCB_RESULT" "$FCB_BINDINGS" "$FCB_PREVIEW_COMMAND" "$FCB_INFO_COMMAND"' _ "$SCRIPT")
assert_contains "default source hook" "plugins/fs/fcb-source-fs" "$out"
assert_contains "default filter hook" "plugins/fs/fcb-filter-fs" "$out"
assert_contains "default result hook" "plugins/fs/fcb-result-fs" "$out"
assert_contains "default bindings hook" "plugins/fs/fcb-bindings-fs" "$out"
assert_contains "default preview hook" "plugins/fs/fcb-preview {1} {2} {3}" "$out"
assert_contains "default info hook" "plugins/fs/fcb-info" "$out"

echo "== empty hook disables =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_SOURCE= bash -c 'source "$1"; printf "[%s]" "$FCB_SOURCE"' _ "$SCRIPT")
assert_eq "empty source hook stays empty" "[]" "$out"

echo "== config checks live in fcb-ctl =="
legacy=$HOME/legacy-config
cat > "$legacy" <<'CFG'
FCB_HEIGHT=12                 # old unquoted number is fine
FCB_TMUX_OPTS=-p 80%,60%      # old unquoted popup flags
CFG
out=$(bash "$FCB_CTL" check-config "$legacy" 2>&1) || true
assert_contains "legacy config fails" "$legacy:2" "$out"
assert_contains "error asks to quote" "quote it" "$out"
bad=$HOME/bad-config
printf 'FCB_HEIGHT=(\n' > "$bad"
out=$(bash "$FCB_CTL" check-config "$bad" 2>&1) || true
assert_contains "syntax error message" "invalid Bash syntax" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" bash "$FCB_CTL" check-config)
assert_contains "config template has no errors" "config ok" "$out"
assert_contains "config template checked" "fcb-complete.conf" "$out"

unsetconf=$HOME/unset-config
{
    printf 'source "%s/fcb-complete.conf"\n' "$ROOT"
    printf 'unset FCB_SOURCE\n'
} > "$unsetconf"
out=$(FCB_CONFIG="$unsetconf" bash "$FCB_CTL" check-config 2>&1) || true
assert_contains "unset hook fails check" "FCB_SOURCE is not set" "$out"
emptyconf=$HOME/empty-config
{
    printf 'source "%s/fcb-complete.conf"\n' "$ROOT"
    printf 'FCB_HEIGHT=\n'
} > "$emptyconf"
out=$(FCB_CONFIG="$emptyconf" bash "$FCB_CTL" check-config 2>&1) || true
assert_contains "empty height fails check" "FCB_HEIGHT is empty" "$out"

# helpers check required context once and fail with an error
rc=0
out=$(env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/plugins/fs/fcb-source-fs" 2>&1 >/dev/null) || rc=$?
assert_eq "helper missing context exits 1" "1" "$rc"
assert_contains "helper error names variable" "is not set" "$out"

# core mentions no plugin option used by the defaults files
for sym in $(grep -ho 'FCB_[A-Za-z0-9_]*=' "$ROOT/plugins/fs/fcb-fs-defaults.bash" | tr -d '='); do
    case $sym in FCB_TMUX|FCB_PREVIEW|FCB_BIND_HELP|FCB_FORCE_COLOR) continue ;; esac
    assert_not_contains "core does not use $sym" "$sym" "$(cat "$SCRIPT")"
done

echo "== config edits apply on next load =="
rconf=$HOME/reload-config
printf "FCB_HEIGHT='--height=30'\n" > "$rconf"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$rconf" bash -c '
source "$1"
a=$FCB_HEIGHT
printf "FCB_HEIGHT=\x27--height=55\x27\n" > "$2"
_fcb_load_config
b=$FCB_HEIGHT
printf "FCB_LABEL=x\nFCB_HEIGHT=\x27--height=66\x27\n" > "$2"
_fcb_load_config
c=$FCB_HEIGHT
printf "%s|%s|%s" "$a" "$b" "$c"' _ "$SCRIPT" "$rconf")
assert_eq "reload picks edits and resets removed keys" "--height=30|--height=55|--height=66" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$rconf" FCB_HEIGHT=77 bash -c '
source "$1"
printf "FCB_HEIGHT=\x27--height=55\x27\n" > "$2"
_fcb_load_config
printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT" "$rconf")
assert_eq "env still wins after reload" "77" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$rconf" bash -c 'source "$1"; printenv FCB_HEIGHT' _ "$SCRIPT" || true)
assert_eq "config values stay out of the shell environment" "" "$out"

echo "== widget reloads config and passes it to helpers =="
fake=$HOME/fakebin; mkdir -p "$fake"
printf '#!/usr/bin/env bash\nprintf "%%s|%%s|%%s|%%s" "$FCB_PREVIEW_FILE" "$FCB_SESSION_DIR" "$FCB_HEIGHT" "$FCB_FZF_OPTS" > %q\nexit 1\n' "$HOME/fzf-seen" > "$fake/fzf"
chmod +x "$fake/fzf"
{
    printf 'source "%s/fcb-complete.conf"\n' "$ROOT"
    printf "FCB_HEIGHT='--height=30'\nFCB_PREVIEW_FILE=old\n"
} > "$rconf"
(env -i PATH="$fake:$PATH" HOME="$HOME" FCB_CONFIG="$rconf" bash -c '
source "$1"
{
    printf "source \"%s/fcb-complete.conf\"\n" "$3"
    printf "FCB_HEIGHT=\x27--height=44\x27\nFCB_PREVIEW_FILE=my-preview-cmd\n"
} > "$2"
READLINE_LINE=""; READLINE_POINT=0
fzf_complete_path' _ "$SCRIPT" "$rconf" "$ROOT")
seen=$(cat "$HOME/fzf-seen")
assert_contains "widget reload got new config" "my-preview-cmd|" "$seen"
assert_contains "helper got height" "|--height=44|" "$seen"
assert_contains "helper got fzf opts" "|--ansi --no-sort" "$seen"
tmpseen=$(printf '%s' "$seen" | cut -d'|' -f2)
assert_contains "helper got FCB_SESSION_DIR" "fzf-complete" "$tmpseen"
[[ -d $tmpseen ]] && { echo "  FAIL  temp dir cleaned"; FAIL=$((FAIL+1)); } || { echo "  PASS  temp dir cleaned"; PASS=$((PASS+1)); }

echo "$PASS $FAIL"
