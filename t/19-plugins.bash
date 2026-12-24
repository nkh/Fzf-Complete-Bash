#!/usr/bin/env bash
# In-session plugin switching: helper, bindings, core restart, fcb-ctl resolution.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

export FCB_BIN="$ROOT/scripts"
PLUGINS="$ROOT/scripts/fcb-plugins"

tmp=$(mktemp -d)
echo "== fcb-plugins helper =="
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git fd' \
    FCB_PLUGIN=fs bash "$PLUGINS" cycle
assert_eq "cycle from fs selects git" "git" "$(cat "$tmp/plugin")"
printf 'git\n' > "$tmp/plugin-current"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git fd' \
    bash "$PLUGINS" cycle
assert_eq "cycle continues to fd" "fd" "$(cat "$tmp/plugin")"
rm -f "$tmp/plugin"
printf 'fd\n' > "$tmp/plugin-current"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs rg git fd' \
    bash "$PLUGINS" cycle >/dev/null
assert_eq "cycle wraps from last plugin back to fs" "fs" "$(cat "$tmp/plugin")"
rm -f "$tmp/plugin"
printf 'rg\n' > "$tmp/plugin-current"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='rg' \
    bash "$PLUGINS" cycle)
assert_eq "single non-default plugin cycle selects fs" "fs" "$(cat "$tmp/plugin")"
assert_eq "single non-default plugin cycle aborts" "abort" "$out"
rm -f "$tmp/plugin"
printf 'fs\n' > "$tmp/plugin-current"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='rg' \
    bash "$PLUGINS" cycle >/dev/null
assert_eq "single non-default plugin cycle returns to rg" "rg" "$(cat "$tmp/plugin")"
rm -f "$tmp/plugin"
printf 'fs\n' > "$tmp/plugin-current"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs' \
    bash "$PLUGINS" cycle)
assert_eq "single default plugin cycle ignores key" "ignore" "$out"
[[ ! -f $tmp/plugin ]] && { echo "  PASS  single default plugin cycle writes no switch"; PASS=$((PASS+1)); } || { echo "  FAIL  single default plugin cycle wrote switch"; FAIL=$((FAIL+1)); }
rm -f "$tmp/plugin"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" \
    bash "$PLUGINS" cycle)
assert_eq "empty plugin list cycle ignores key" "ignore" "$out"
[[ ! -f $tmp/plugin ]] && { echo "  PASS  empty plugin list cycle writes no switch"; PASS=$((PASS+1)); } || { echo "  FAIL  empty plugin list cycle wrote switch"; FAIL=$((FAIL+1)); }
rm -f "$tmp/plugin" "$tmp/plugin-current"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$PLUGINS" check)
assert_eq "check without switch ignores" "ignore" "$out"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git' \
    bash "$PLUGINS" select git
assert_eq "select writes plugin" "git" "$(cat "$tmp/plugin")"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$PLUGINS" check)
assert_eq "check after switch aborts" "abort" "$out"
rm -f "$tmp/plugin"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git' \
    bash "$PLUGINS" select rg
assert_eq "select bundled plugin outside FCB_PLUGINS" "rg" "$(cat "$tmp/plugin")"
rm -f "$tmp/plugin"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git' \
    bash "$PLUGINS" select nope
[[ ! -f $tmp/plugin ]] && { echo "  PASS  select rejects unknown plugin"; PASS=$((PASS+1)); } || { echo "  FAIL  select accepted unknown plugin"; FAIL=$((FAIL+1)); }

echo "== fcb-plugins picker =="
fake_bin=$HOME/fakebin; mkdir -p "$fake_bin"
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > /dev/null
[[ ${FAKE_FZF_RC:-0} == 0 ]] && printf '%s\n' "$FAKE_PICK"
exit "${FAKE_FZF_RC:-0}"
FZF
chmod +x "$fake_bin/fzf"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git' \
    PATH="$fake_bin:$PATH" FAKE_PICK=git bash "$PLUGINS" picker
assert_eq "picker writes plugin" "git" "$(cat "$tmp/plugin")"
rm -f "$tmp/plugin"
env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_PLUGINS='fs git' \
    PATH="$fake_bin:$PATH" FAKE_FZF_RC=130 FAKE_PICK=git bash "$PLUGINS" picker
[[ ! -f $tmp/plugin ]] && { echo "  PASS  cancelled picker writes nothing"; PASS=$((PASS+1)); } || { echo "  FAIL  cancelled picker wrote plugin"; FAIL=$((FAIL+1)); }

echo "== core config exposes switch options =="
out=$(env FCB_CONFIG="$ROOT/fcb-complete.conf" bash "$ROOT/scripts/fcb-ctl" get FCB_PLUGINS)
assert_eq "FCB_PLUGINS present" "" "$out"
out=$(env FCB_CONFIG="$ROOT/fcb-complete.conf" bash "$ROOT/scripts/fcb-ctl" get FCB_BIND_PLUGIN_PICKER)
assert_eq "plugin picker key default" "alt-P" "$out"
out=$(env FCB_CONFIG="$ROOT/fcb-complete.conf" bash "$ROOT/scripts/fcb-ctl" get FCB_MATCH_COLOR)
assert_eq "match color default" "#FE9F14" "$out"
out=$(env FCB_CONFIG="$ROOT/fcb-complete.conf" bash "$ROOT/scripts/fcb-ctl" check-config)
assert_contains "check-config accepts new core options" "config ok" "$out"

echo "== core switches plugin and keeps picks =="
repo=$WORKDIR/repo; mkdir -p "$repo"
cd "$repo"
git init -q
printf 'tracked\n' > tracked.txt
printf 'extra\n' > extra.txt
git add tracked.txt
git -c user.name=Test -c user.email=test@example.com commit -qm init
cd "$WORKDIR"

fake_bin=$HOME/switchbin; mkdir -p "$fake_bin"
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > "$FAKE_STDIN_FILE"
printf '%s\n' "$FCB_PLUGIN" >> "$FAKE_PLUGIN_LOG"
if [[ ! -f $FAKE_FIRST_DONE ]]; then
    : > "$FAKE_FIRST_DONE"
    mkdir -p "$FCB_SESSION_DIR/fs"
    printf '1\t%s\n' "$FAKE_PICK_PATH" > "$FCB_SESSION_DIR/fs/picks"
    printf '%s\n' "$FAKE_PLUGIN_SWITCH" > "$FCB_SESSION_DIR/plugin"
    exit 130
fi
printf '%s\n' "$FAKE_OUT"
exit 0
FZF
chmod +x "$fake_bin/fzf"
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    FAKE_STDIN_FILE="$HOME/switch-stdin" FAKE_PLUGIN_LOG="$HOME/switch-log" \
    FAKE_FIRST_DONE="$HOME/switched" FAKE_PLUGIN_SWITCH=git \
    FAKE_PICK_PATH="$repo/extra.txt" FAKE_OUT="$repo/tracked.txt" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=fs FCB_PLUGINS='fs git' \
    FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path
        printf "%s|%s" "$READLINE_LINE" "$FCB_PLUGIN"' _ "$SCRIPT")
assert_contains "switch keeps earlier pick in result" "extra.txt" "$out"
assert_contains "result after switch inserts text" "cat extra.txt " "$out"
assert_contains "plugin restored after session" "|fs" "$out"
assert_contains "second fzf call sees git plugin" "git" "$(cat "$HOME/switch-log")"
assert_contains "git source ran after switch" "tracked.txt" "$(cat "$HOME/switch-stdin")"

echo "== rg to fs switch resets preview window =="
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > /dev/null
printf '%s|%s\n' "$FCB_PLUGIN" "$FCB_PREVIEW" >> "$FAKE_LOG"
if [[ ! -f $FAKE_SWITCHED ]]; then
    : > "$FAKE_SWITCHED"
    printf 'fs\n' > "$FCB_SESSION_DIR/plugin"
    exit 130
fi
exit 130
FZF
chmod +x "$fake_bin/fzf"
rm -f "$HOME/rgfs-log" "$HOME/rgfs-switched"
(cd "$repo" && env -u FCB_PREVIEW PATH="$fake_bin:$PATH" FAKE_LOG="$HOME/rgfs-log" \
    FAKE_SWITCHED="$HOME/rgfs-switched" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=rg FCB_PLUGINS='rg fs' \
    FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path' _ "$SCRIPT" >/dev/null 2>&1)
rgfs_log=$(cat "$HOME/rgfs-log")
assert_contains "rg starts with bottom preview" "rg|--preview-window=down:50%:wrap" "$rgfs_log"
assert_contains "fs after switch uses side preview" "fs|--preview-window=right:65%:wrap" "$rgfs_log"

echo "== per-plugin preview windows survive dynamic switches =="
cat > "$HOME/preview-windows.conf" <<EOF
source "$ROOT/fcb-complete.conf"
FCB_FS_PREVIEW_WINDOW='left:40%:wrap'
FCB_FD_PREVIEW_WINDOW='right:30%:wrap'
FCB_GIT_PREVIEW_WINDOW='up:30%:wrap'
FCB_RG_PREVIEW_WINDOW='down:60%:wrap'
EOF
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
cat > /dev/null
printf '%s|%s\n' "$FCB_PLUGIN" "$FCB_PREVIEW" >> "$FAKE_LOG"
count=0
[[ -f $FAKE_COUNT ]] && read -r count < "$FAKE_COUNT"
count=$((count + 1))
printf '%s\n' "$count" > "$FAKE_COUNT"
case $count in
    1) printf 'rg\n' > "$FCB_SESSION_DIR/plugin"; exit 130 ;;
    2) printf 'git\n' > "$FCB_SESSION_DIR/plugin"; exit 130 ;;
esac
exit 130
FZF
chmod +x "$fake_bin/fzf"
rm -f "$HOME/pw-log" "$HOME/pw-count"
out=$(cd "$repo" && env -u FCB_PREVIEW PATH="$fake_bin:$PATH" FAKE_LOG="$HOME/pw-log" \
    FAKE_COUNT="$HOME/pw-count" FCB_CONFIG="$HOME/preview-windows.conf" \
    FCB_PLUGIN=fs FCB_PLUGINS='fs rg git' FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path
        printf "%s|%s" "$FCB_PLUGIN" "$FCB_PREVIEW"' _ "$SCRIPT" 2>/dev/null)
assert_eq "fs starts with its configured preview" "fs|--preview-window=left:40%:wrap" "$(sed -n 1p "$HOME/pw-log")"
assert_eq "rg switch resets preview to its own" "rg|--preview-window=down:60%:wrap" "$(sed -n 2p "$HOME/pw-log")"
assert_eq "git switch resets preview to its own" "git|--preview-window=up:30%:wrap" "$(sed -n 3p "$HOME/pw-log")"
assert_eq "preview returns to fs after session" "fs|--preview-window=left:40%:wrap" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$HOME/preview-windows.conf" \
    FCB_PLUGIN=fd FCB_BIN="$ROOT/scripts" bash -c 'source "$1"; printf "%s" "$FCB_PREVIEW"' _ "$SCRIPT")
assert_eq "fd uses its own preview window" "--preview-window=right:30%:wrap" "$out"

echo "== core emits plugin switch bindings =="
out=$(cat "$HOME/switch-stdin")
# Re-run with a stub that records the fzf arguments.
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$FAKE_ARGS_FILE"
cat > /dev/null
printf '%s\n' "$FAKE_OUT"
exit 0
FZF
rm -f "$HOME/switched"
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    FAKE_ARGS_FILE="$HOME/fzf-args" FAKE_OUT="$repo/tracked.txt" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=fs FCB_PLUGINS='fs git' \
    FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path' _ "$SCRIPT")
args=$(cat "$HOME/fzf-args")
assert_contains "match color option emitted" "--color=hl:#FE9F14" "$args"
assert_contains "current line match color option emitted" "hl+:#FE9F14" "$args"
assert_contains "cycle binding emitted" "alt-p:execute-silent(" "$args"
assert_contains "cycle helper called" "fcb-plugins" "$args"
assert_contains "cycle aborts after helper" "cycle)+abort" "$args"
assert_not_contains "cycle does not use transform" "alt-p:transform(" "$args"
assert_contains "picker binding emitted" "alt-P:execute(" "$args"
assert_contains "picker check transform emitted" "transform(" "$args"

echo "== plugin switch bindings skip the active-only list =="
for case_spec in 'fs:fs' 'fs:' 'fs:fs fs'; do
    active=${case_spec%%:*}
    list=${case_spec#*:}
    rm -f "$HOME/fzf-args"
    out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
        FAKE_ARGS_FILE="$HOME/fzf-args" FAKE_OUT="$repo/tracked.txt" \
        FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN="$active" FCB_PLUGINS="$list" \
        FCB_BIN="$ROOT/scripts" bash -c '
            source "$1"
            READLINE_LINE="cat "
            READLINE_POINT=4
            fzf_complete_path' _ "$SCRIPT")
    args=$(cat "$HOME/fzf-args")
    assert_not_contains "no cycle binding for list '$list' in '$active'" "alt-p:" "$args"
    assert_not_contains "no picker binding for list '$list' in '$active'" "alt-P:" "$args"
done
rm -f "$HOME/fzf-args"
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    FAKE_ARGS_FILE="$HOME/fzf-args" FAKE_OUT="$repo/tracked.txt" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=fs FCB_PLUGINS='git' \
    FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path' _ "$SCRIPT")
args=$(cat "$HOME/fzf-args")
assert_contains "cycle binding for a single other plugin" "alt-p:execute-silent(" "$args"
rm -f "$HOME/fzf-args"
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    FAKE_ARGS_FILE="$HOME/fzf-args" FAKE_OUT="$repo/tracked.txt" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=git FCB_PLUGINS='git' \
    FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="cat "
        READLINE_POINT=4
        fzf_complete_path' _ "$SCRIPT")
args=$(cat "$HOME/fzf-args")
assert_contains "single other plugin active still binds cycle" "alt-p:execute-silent(" "$args"

echo "== FCB_PLUGINS order picks the first plugin =="
cat > "$HOME/list-first.conf" <<EOF
source "$ROOT/fcb-complete.conf"
FCB_PLUGIN=rg
FCB_PLUGINS='fs rg '
EOF
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$HOME/list-first.conf" FCB_BIN="$ROOT/scripts" \
    bash -c 'source "$1"; printf "%s|%s" "$FCB_PLUGIN" "${FCB_SOURCE##*/}"' _ "$SCRIPT")
assert_eq "first list entry beats config plugin" "fs|fcb-source-fs" "$out"
cat > "$HOME/list-template.conf" <<EOF
FCB_PLUGIN=rg
FCB_PLUGINS='fs rg '
source "$ROOT/fcb-complete.conf"
EOF
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$HOME/list-template.conf" FCB_BIN="$ROOT/scripts" \
    bash -c 'source "$1"; printf "%s|%s" "$FCB_PLUGIN" "${FCB_SOURCE##*/}"' _ "$SCRIPT")
assert_eq "first list entry beats literal config plugin" "fs|fcb-source-fs" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" \
    FCB_PLUGIN=rg FCB_PLUGINS='fs rg ' \
    bash -c 'source "$1"; printf "%s|%s" "$FCB_PLUGIN" "${FCB_SOURCE##*/}"' _ "$SCRIPT")
assert_eq "environment plugin override wins over list" "rg|fcb-rg-source" "$out"

# A config can start at the second entry when FCB_PLUGIN is set from the
# environment, but a normal session load still returns to the first entry.
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$HOME/list-first.conf" FCB_BIN="$ROOT/scripts" \
    bash -c 'source "$1"; FCB_PLUGIN=rg; _fcb_sync_env_overrides; _fcb_load_config; printf "%s" "$FCB_PLUGIN"' _ "$SCRIPT")
assert_eq "environment change in shell selects rg" "rg" "$out"

# Switching from rg back to fs must restore the fs preview window.
cat > "$HOME/list-preview.conf" <<EOF
FCB_PLUGIN=rg
FCB_PLUGINS='fs rg '
EOF
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$HOME/list-preview.conf" FCB_BIN="$ROOT/scripts" \
    bash -c 'source "$1"; printf "%s" "$FCB_PREVIEW"' _ "$SCRIPT")
assert_eq "list switch resets preview window" "--preview-window=right:65%:wrap" "$out"

echo "== command-line FCB_PLUGIN override =="
cat > "$fake_bin/fzf" <<'FZF'
#!/usr/bin/env bash
printf '%s\n' "$FCB_PLUGIN" > "$LOG_PLUGIN"
cat > "$LOG_STDIN"
exit 130
FZF
chmod +x "$fake_bin/fzf"
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    LOG_PLUGIN="$HOME/ov-plugin" LOG_STDIN="$HOME/ov-stdin" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="FCB_PLUGIN=git vim "
        READLINE_POINT=${#READLINE_LINE}
        fzf_complete_path
        printf "%s" "$FCB_PLUGIN"' _ "$SCRIPT")
assert_eq "line override restores plugin" "fs" "$out"
assert_eq "line override uses git plugin" "git" "$(cat "$HOME/ov-plugin")"
assert_contains "line override lists git files" "tracked.txt" "$(cat "$HOME/ov-stdin")"

# A leading non-FCB assignment does not stop the FCB assignment scan.
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    LOG_PLUGIN="$HOME/ov-plugin2" LOG_STDIN="$HOME/ov-stdin2" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="LANG=C FCB_PLUGIN=git vim "
        READLINE_POINT=${#READLINE_LINE}
        fzf_complete_path' _ "$SCRIPT")
assert_eq "lead assignment still applies plugin" "git" "$(cat "$HOME/ov-plugin2")"

# Quoted values are accepted and stripped.
out=$(cd "$repo" && env PATH="$fake_bin:$PATH" \
    LOG_PLUGIN="$HOME/ov-plugin3" LOG_STDIN="$HOME/ov-stdin3" Q="'" \
    FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_BIN="$ROOT/scripts" bash -c '
        source "$1"
        READLINE_LINE="FCB_PLUGIN=${Q}git${Q} vim "
        READLINE_POINT=${#READLINE_LINE}
        fzf_complete_path' _ "$SCRIPT")
assert_eq "quoted line assignment applies plugin" "git" "$(cat "$HOME/ov-plugin3")"

echo "== installed fcb-ctl finds plugins =="
prefix=$WORKDIR/prefix
mkdir -p "$prefix/bin" "$prefix/share/fzf-complete/scripts" "$prefix/share/fzf-complete/plugins"
cp "$ROOT/scripts/fcb-ctl" "$prefix/bin/fcb-ctl"
cp "$ROOT/fcb-complete.bash" "$ROOT/fcb-complete.conf" "$prefix/share/fzf-complete/"
cp -R "$ROOT/plugins/fs" "$ROOT/plugins/git" "$ROOT/plugins/fd" "$prefix/share/fzf-complete/plugins/"
cp -R "$ROOT/scripts/lib" "$prefix/share/fzf-complete/scripts/"
conf=$WORKDIR/installed-config
out=$(env FCB_CONFIG="$conf" XDG_CONFIG_HOME="$WORKDIR/xdg" \
    bash "$prefix/bin/fcb-ctl" plugin git 2>&1)
assert_eq "installed plugin succeeds silently" "" "$out"
assert_contains "installed plugin writes config" "FCB_PLUGIN=git" "$(cat "$conf")"
out=$(env FCB_CONFIG="$conf" XDG_CONFIG_HOME="$WORKDIR/xdg" \
    bash "$prefix/bin/fcb-ctl" check-config 2>&1)
assert_contains "installed check-config ok" "config ok" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
