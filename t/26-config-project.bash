#!/usr/bin/env bash
# Config lists and project config: load order, env wins, root walk, syntax warning.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo "== colon-separated FCB_CONFIG =="
a=$HOME/a.conf; b=$HOME/b.conf
printf 'FCB_HEIGHT=--height=11\n' > "$a"
printf 'FCB_HEIGHT=--height=22\nFCB_PROJECT_CONFIG=0\n' > "$b"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$a:$b" bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "later config wins" "--height=22" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$a:$b" FCB_HEIGHT=44 bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "environment wins over config list" "44" "$out"

echo "== project config =="
proj=$WORKDIR/proj; mkdir -p "$proj/sub"
userconf=$HOME/user.conf
printf 'source "%s/fcb-complete.conf"\nFCB_HEIGHT=--height=33\nFCB_JUNK=.git\n' "$ROOT" > "$userconf"
printf 'FCB_HEIGHT=--height=44\nFCB_JUNK=".git build"\n' > "$proj/.fcb.conf"
cd "$proj"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" bash -c 'source "$1"; printf "%s|%s" "$FCB_HEIGHT" "$FCB_JUNK"' _ "$SCRIPT")
assert_eq "project overrides user config" "--height=44|.git build" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" FCB_HEIGHT=--height=55 bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "environment wins over project" "--height=55" "$out"

cd "$proj/sub"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "project lookup default stays in cwd" "--height=33" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" FCB_PROJECT_CONFIG_ROOT=1 bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "project lookup walks parents when enabled" "--height=44" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" FCB_PROJECT_CONFIG=0 bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "project config can be disabled" "--height=33" "$out"

echo "== project removal and syntax error =="
cd "$proj"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"; rm -- "$2"; _fcb_load_config; printf "|%s" "$FCB_HEIGHT"' _ "$SCRIPT" "$proj/.fcb.conf")
assert_eq "removing project file restores user value" "--height=44|--height=33" "$out"
printf 'FCB_HEIGHT=(\n' > "$proj/.fcb.conf"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$userconf" bash -c 'source "$1"; printf "%s" "$FCB_HEIGHT"' _ "$SCRIPT" 2>"$HOME/err")
assert_eq "syntax error keeps user setting" "--height=33" "$out"
assert_contains "syntax error warning includes file" "project config ignored" "$(cat "$HOME/err")"
assert_contains "syntax error warning includes project path" "$proj/.fcb.conf" "$(cat "$HOME/err")"
rm -f "$proj/.fcb.conf"

echo "== fcb CLI config list and project target =="
fake=$HOME/fakebin; mkdir -p "$fake"
cat > "$fake/fzf" <<'EOF'
#!/usr/bin/env bash
cat > "$FAKE_STDIN"
exit 0
EOF
chmod +x "$fake/fzf"
printf 'source "%s/fcb-complete.conf"\nFCB_SOURCE=%s\n' "$ROOT" "$HOME/src-a" > "$a"
srcb=$HOME/src-b
printf '#!/usr/bin/env bash\nprintf "\\t/tmp/b\\t1 1 f\\n"\n' > "$srcb"
chmod +x "$srcb"
printf 'FCB_SOURCE=%s\nFCB_FILTER=\n' "$srcb" > "$b"
out=$(env -i PATH="$fake:$PATH" HOME="$HOME" FAKE_STDIN="$HOME/stdin-list" bash "$ROOT/scripts/fcb" -c "$a" -c "$b" "$proj")
assert_eq "fcb accepts repeated config files" "0" "$?"
assert_contains "last config file wins in fcb" "/tmp/b" "$(cat "$HOME/stdin-list")"
rc=0; out=$(bash "$ROOT/scripts/fcb" -c "$a" -c "$HOME/no-such" "$proj" 2>&1) || rc=$?
assert_eq "fcb rejects missing config in list" "2" "$rc"
assert_contains "fcb names missing config" "config not found" "$out"

echo "== fcb-ctl config list, project get and check =="
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$a" -f "$userconf" get FCB_HEIGHT 2>&1)
assert_eq "fcb-ctl -f list reads configs" "--height=33" "$out"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$a" -f "$userconf" -v FCB_HEIGHT=--height=77 get FCB_HEIGHT 2>&1)
assert_eq "fcb-ctl -v overrides config list" "--height=77" "$out"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" --config-file "$userconf" --var=FCB_PLUGIN=git --var FCB_GIT_SHOW_STATUS=1 get FCB_GIT_SHOW_STATUS 2>&1)
assert_eq "fcb-ctl repeated --var overrides plugin config" "1" "$out"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$userconf" -v FCB_PLUGIN=git get FCB_SOURCE 2>&1)
assert_contains "fcb-ctl --var selects plugin" "plugins/git/fcb-git-source" "$out"
rc=0; out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" --var FCB_HEIGHT 2>&1) || rc=$?
assert_eq "fcb-ctl --var needs KEY=VALUE" "2" "$rc"
assert_contains "fcb-ctl --var error names spec" "--var needs KEY=VALUE" "$out"
rc=0; out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -v PATH=1 get FCB_HEIGHT 2>&1) || rc=$?
assert_eq "fcb-ctl --var rejects non-FCB key" "2" "$rc"
assert_contains "fcb-ctl --var key error" "key must start with FCB_" "$out"
rc=0; out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -v FCB_CWD=/tmp get FCB_HEIGHT 2>&1) || rc=$?
assert_eq "fcb-ctl --var rejects context variable" "2" "$rc"
assert_contains "fcb-ctl --var context error" "cannot set context variable" "$out"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$userconf" -v FCB_BIND_TOGGLE_SIZE=alt-x bindings 2>&1)
assert_contains "fcb-ctl --var changes bindings" "alt-x" "$out"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$userconf" -v FCB_PLUGIN=git check-config 2>&1)
assert_contains "fcb-ctl check-config accepts --var" "config ok" "$out"
clean_vars=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" bash -c 'source "$1"
    COMP_WORDS=(fcb-ctl --var FCB_); COMP_CWORD=2
    _fcb_ctl_completions
    printf "%s\n" "${COMPREPLY[@]}"' _ "$SCRIPT")
assert_contains "fcb-ctl completion lists vars for --var" "FCB_PLUGIN" "$clean_vars"
printf 'FCB_HEIGHT=--height=66\n' > "$proj/.fcb.conf"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$userconf" get FCB_HEIGHT 2>&1)
assert_eq "fcb-ctl get includes project" "--height=66" "$out"
out=$(cd "$proj" && env -i PATH="$PATH" HOME="$HOME" bash "$ROOT/scripts/fcb-ctl" -f "$userconf" check-config 2>&1)
assert_contains "check-config prints project file" "project config: $proj/.fcb.conf" "$out"
assert_contains "check-config project ok" "config ok: $proj/.fcb.conf" "$out"
rm -f "$proj/.fcb.conf"

echo "== config without plugin selection loads shipped defaults =="
empty=$HOME/empty.conf
: > "$empty"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$empty" bash -c 'source "$1"; printf "%s|%s" "$FCB_PLUGIN" "$FCB_HEIGHT"' _ "$SCRIPT")
assert_eq "empty config loads defaults" "fs|--height=50%" "$out"
printf 'FCB_PLUGIN=git\n' > "$HOME/plugin-only.conf"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$HOME/plugin-only.conf" bash -c 'source "$1"; printf "%s|%s" "$FCB_PLUGIN" "$FCB_SOURCE"' _ "$SCRIPT")
assert_contains "plugin-only config loads plugin" "plugins/git/fcb-git-source" "$out"

rm -f "$proj/.fcb.conf"

echo "$PASS $FAIL"
