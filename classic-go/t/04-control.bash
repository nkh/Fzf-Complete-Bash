#!/usr/bin/env bash
set -uo pipefail
source "$(dirname "$0")/helpers.bash"
trap cleanup_paths EXIT
setup_base
unset FCB_CONFIG
export FCB_COLOR=0
unset FCB_SHOW_SIZE FCB_EXCLUDE FCB_PLUGIN FCB_HEIGHT

echo "== bare --control prints help =="
out=$("$FCB" --control); rc=$?
assert_eq "bare --control rc" 0 "$rc"
assert_contains "bare --control help" "Usage: fcb --control" "$out"

echo "== self-created config and control get/set =="
conf="$HOME/.config/fzf-complete/config"
rm -f "$conf"
out=$("$FCB" --control get FCB_HEIGHT); rc=$?
assert_eq "get default rc" 0 "$rc"
assert_eq "get default height" "--height=50%" "$out"
assert_eq "config created on control" 1 "$([[ -f $conf ]] && echo 1 || echo 0)"
err=$("$FCB" --control set BAD_KEY 1 2>&1 >/dev/null); rc=$?
assert_eq "set bad key rc" 1 "$rc"
assert_contains "set bad key message" "key must start with FCB_" "$err"
"$FCB" --control set FCB_SHOW_SIZE 1
out=$("$FCB" --control get FCB_SHOW_SIZE)
assert_eq "set then get" 1 "$out"
"$FCB" --control set FCB_EXCLUDE "build dist"
out=$("$FCB" --control get FCB_EXCLUDE)
assert_eq "set quoted value" "build dist" "$out"
line=$(grep -c '^FCB_EXCLUDE=' "$conf")
assert_eq "set replaces one line" 1 "$line"
"$FCB" --control set FCB_EXCLUDE "one two"
line=$(grep -c '^FCB_EXCLUDE=' "$conf")
assert_eq "set replaces existing line" 1 "$line"
out=$("$FCB" --control get FCB_EXCLUDE)
assert_eq "set replaces value" "one two" "$out"

echo "== control bindings, presets, plugin, check-config =="
bindings=$("$FCB" --control bindings)
assert_contains "bindings has gitignore" "TOGGLE_GITIGNORE" "$bindings"
assert_contains "bindings has zoom" "TOGGLE_PREVIEW_ZOOM" "$bindings"
assert_contains "bindings has git untracked" "GIT_UNTRACKED" "$bindings"
assert_contains "bindings has rg jump" "RG_JUMP" "$bindings"
presets=$("$FCB" --control presets)
assert_contains "presets text" "S=1" "$presets"
out=$("$FCB" --control preset 1)
assert_contains "preset export size" "export FCB_SHOW_SIZE='1'" "$out"
assert_contains "preset export dirs" "export FCB_DIRS_FIRST='1'" "$out"
out=$(eval "$("$FCB" --control preset 11)"; "$FCB" --control get FCB_HEIGHT)
assert_eq "preset eval applies env" "--height=100%" "$out"
out=$("$FCB" --control preset 5)
assert_contains "preset 5 exclude" "export FCB_EXCLUDE='.git node_modules build dist target __pycache__'" "$out"
"$FCB" --control preset 5 --write >/dev/null
out=$("$FCB" --control get FCB_EXCLUDE)
assert_contains "preset write saved" "build dist" "$out"
err=$("$FCB" --control preset nope 2>&1 >/dev/null); rc=$?
assert_eq "unknown preset rc" 1 "$rc"
"$FCB" --control plugin git
out=$("$FCB" --control get FCB_PLUGIN)
assert_eq "control plugin set" git "$out"
out=$("$FCB" --control get FCB_PLUGINS)
assert_eq "control single plugin list" git "$out"
"$FCB" --control plugin rg fs
out=$("$FCB" --control get FCB_PLUGIN)
assert_eq "control multi plugin starts first" rg "$out"
out=$("$FCB" --control get FCB_PLUGINS)
assert_eq "control multi plugin list order" "rg fs" "$out"
assert_eq "control rg default result path" path "$("$FCB" --control get FCB_RG_RESULT_FORMAT)"
assert_eq "control rg one per file default" 1 "$("$FCB" --control get FCB_RG_ONE_PER_FILE)"
assert_eq "control rg one per file binding" alt-o "$("$FCB" --control get FCB_RG_BIND_ONE_PER_FILE)"
out=$("$FCB" --control plugins)
assert_contains "control plugins list" rg "$out"
err=$("$FCB" --control plugin bogus 2>&1 >/dev/null); rc=$?
assert_eq "unknown plugin rc" 1 "$rc"
out=$("$FCB" --control check-config)
assert_eq "check-config ok" ok "$out"
out=$(FCB_SOURCES_mysrc="$HOME/mysrc" "$FCB" --control get)
assert_contains "get all has plugin" "FCB_PLUGIN" "$out"
assert_contains "get all has rg" "FCB_RG_PATTERN" "$out"
assert_contains "get all has sources" "FCB_SOURCES_mysrc" "$out"

echo "== completion =="
comp=$("$FCB" --completion bash)
assert_contains "completion defines function" "_fcb_completions()" "$comp"
assert_contains "completion registers" "complete -F _fcb_completions fcb" "$comp"
out=$(source <("$FCB" --completion bash); COMP_WORDS=(fcb --co); COMP_CWORD=1; _fcb_completions; printf '%s\n' "${COMPREPLY[@]}")
assert_contains "completion options has control" "--control" "$out"
assert_contains "completion options has completion" "--completion" "$out"
out=$(source <("$FCB" --completion bash); COMP_WORDS=(fcb --control ge); COMP_CWORD=2; _fcb_completions; printf '%s\n' "${COMPREPLY[@]}")
assert_contains "completion control commands" "get" "$out"
out=$(source <("$FCB" --completion bash); COMP_WORDS=(fcb --plugin g); COMP_CWORD=2; _fcb_completions; printf '%s\n' "${COMPREPLY[@]}")
assert_contains "completion plugins" "git" "$out"
err=$("$FCB" --completion zsh 2>&1 >/dev/null); rc=$?
assert_eq "completion other shell rc" 1 "$rc"
out=$("$FCB" --control completion bash)
assert_contains "control completion prints script" "_fcb_completions()" "$out"

echo "== install, mdbook, version, help =="
out=$("$FCB" --control install --print)
assert_contains "install shell-init" "--shell-init" "$out"
assert_contains "install completion" "--completion bash" "$out"
export XDG_CACHE_HOME="$HOME/.cache"
"$FCB" --control mdbook >/dev/null
assert_eq "embedded book written" 1 "$([[ -s $XDG_CACHE_HOME/fzf-complete/book/index.html ]] && echo 1 || echo 0)"
assert_contains "embedded book content" "Comparison of implementations" "$(cat "$XDG_CACHE_HOME/fzf-complete/book/index.html")"
out=$("$FCB" --version)
assert_contains "version output" "fcb" "$out"
out=$("$FCB" --help)
assert_contains "help completion" "--completion bash" "$out"
assert_contains "help control" "--control COMMAND" "$out"

echo "== config auto-created on normal run =="
export XDG_CONFIG_HOME="$HOME/.config2"
rm -rf "$XDG_CONFIG_HOME"
export FCB_CONFIG="$XDG_CONFIG_HOME/fzf-complete/config"
"$FCB" "$WORK" >/dev/null
assert_eq "run creates config file" 1 "$([[ -f $FCB_CONFIG ]] && echo 1 || echo 0)"
assert_contains "created config has template" "FCB_RG_PATTERN" "$(cat "$FCB_CONFIG")"

finish
