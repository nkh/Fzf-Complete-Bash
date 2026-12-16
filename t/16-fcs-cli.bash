#!/usr/bin/env bash
# fcs standalone mode: the same file works sourced (presets, unchanged) and
# executed (subcommands operating on the persistent config file).
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

FCS="$ROOT/scripts/fcs"
export FZF_COMPLETE_CONFIG="$HOME/fcs-test-config"

echo "== sourced mode unchanged =="
S=0 source "$FCS"
assert_eq "S=0 resets height" "12" "$FZF_COMPLETE_HEIGHT"
assert_eq "S=0 kind filter default" "all" "$FZF_COMPLETE_KIND_FILTER"
S=0 source "$FCS"
assert_eq "S=0 fullscreen bind alt-s" "alt-s" "$FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN"
assert_eq "S=0 help bind alt-h" "alt-h" "$FZF_COMPLETE_BIND_HELP"
# Sourced mode exports everything into this shell; drop it so the executed
# fcs below sees config/defaults instead of this test shell's environment.
unset "${!FZF_COMPLETE_@}"
export FZF_COMPLETE_CONFIG="$HOME/fcs-test-config"

echo "== executed: --help lists subcommands =="
out=$(bash "$FCS" --help)
assert_contains "help lists config" "config" "$out"
assert_contains "help lists bindings" "bindings" "$out"
assert_contains "help lists doc" "doc" "$out"
assert_contains "help lists completion" "completion" "$out"
assert_not_contains "no sourced banner when executed" "must be sourced" "$out"

echo "== executed: no args = help =="
out=$(bash "$FCS")
assert_contains "no-args help" "Usage: fcs" "$out"

echo "== executed: unknown subcommand = error =="
out=$(bash "$FCS" bogus 2>&1) || true
assert_contains "unknown subcommand error" "unknown subcommand" "$out"

echo "== get: default / config / env priority =="
rm -f "$FZF_COMPLETE_CONFIG"
assert_eq "default when nothing set" "all" "$(bash "$FCS" get FZF_COMPLETE_KIND_FILTER)"
assert_eq "numeric default" "10000" "$(bash "$FCS" get FZF_COMPLETE_MAX_ENTRIES)"
bash "$FCS" set FZF_COMPLETE_KIND_FILTER dirs >/dev/null
assert_eq "config value after set" "dirs" "$(bash "$FCS" get FZF_COMPLETE_KIND_FILTER)"
out=$(FZF_COMPLETE_KIND_FILTER=files bash "$FCS" get FZF_COMPLETE_KIND_FILTER)
assert_eq "env beats config" "files" "$out"

echo "== get: all keys table =="
out=$(bash "$FCS" get)
assert_contains "table shows MAX_ENTRIES" "FZF_COMPLETE_MAX_ENTRIES" "$out"
assert_contains "table tags sources" "(config)" "$out"

echo "== set: writes and replaces, keeps other lines =="
cat > "$FZF_COMPLETE_CONFIG" <<'CFG'
# a comment
FZF_COMPLETE_HEIGHT=20
FZF_COMPLETE_COLOR=0
CFG
bash "$FCS" set FZF_COMPLETE_HEIGHT 30 >/dev/null
bash "$FCS" set FZF_COMPLETE_LAYOUT default >/dev/null
conf=$(cat "$FZF_COMPLETE_CONFIG")
assert_contains "existing key replaced" "FZF_COMPLETE_HEIGHT=30" "$conf"
assert_contains "comment preserved" "# a comment" "$conf"
assert_contains "untouched key kept" "FZF_COMPLETE_COLOR=0" "$conf"
assert_contains "new key appended" "FZF_COMPLETE_LAYOUT=default" "$conf"
bash "$FCS" set FZF_COMPLETE_COLOR 1 >/dev/null
assert_not_contains "replaced once, no duplicate" "FZF_COMPLETE_COLOR=0" "$(cat "$FZF_COMPLETE_CONFIG")"

echo "== set: rejects non-FZF keys =="
out=$(bash "$FCS" set PATH /evil 2>&1) || true
assert_contains "key prefix enforced" "must start with FZF_COMPLETE_" "$out"

echo "== bindings: effective (rebound) values =="
out=$(FZF_COMPLETE_BIND_TOGGLE_SIZE=alt-x bash "$FCS" bindings)
assert_contains "rebound key shown" "alt-x" "$out"
assert_not_contains "default hidden when rebound" "  alt-z " "$out"
out=$(bash "$FCS" bindings)
assert_contains "default size key" "alt-z" "$out"

echo "== sets: env + config listing =="
export FZF_COMPLETE_FILTER_SET_web='node_modules, dist'
bash "$FCS" set FZF_COMPLETE_FILTER_SET_python '__pycache__, *.pyc' >/dev/null
out=$(bash "$FCS" sets)
assert_contains "env set listed" "web" "$out"
assert_contains "config set listed" "python" "$out"
assert_contains "startup line" "FZF_COMPLETE_FILTER_SETS_ACTIVE" "$out"

echo "== completion: script is valid and complete-able =="
out=$(bash "$FCS" completion bash)
assert_contains "completes fcs" "complete -F _fcs_completions fcs" "$out"
bash -n <(printf '%s' "$out") && echo "  PASS  completion syntax"

echo "== install --print =="
out=$(bash "$FCS" install --print)
assert_contains "install prints source line" "source" "$out"
assert_contains "install prints bind line" "bind -x" "$out"
out=$(bash "$FCS" install 2>&1) || true
assert_contains "install needs --print" "usage" "$out"

echo "== version =="
out=$(bash "$FCS" version)
assert_contains "version mentions fzf-complete" "fzf-complete" "$out"

echo "$PASS $FAIL"
