#!/usr/bin/env bash
# fcb-ctl: presets when sourced; config CLI when executed.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

FCB="$ROOT/scripts/fcb-ctl"
export FZF_COMPLETE_CONFIG="$HOME/fcb-test-config"

echo "== sourced presets =="
# shellcheck source=/dev/null
S=0 source "$FCB"
assert_eq "S=0 height" "12" "$FZF_COMPLETE_HEIGHT"
assert_eq "S=0 size" "0" "$FZF_COMPLETE_SHOW_SIZE"
# shellcheck source=/dev/null
S=1 source "$FCB"
assert_eq "S=1 size" "1" "$FZF_COMPLETE_SHOW_SIZE"
assert_eq "S=1 dirs" "1" "$FZF_COMPLETE_DIRS_FIRST"
# shellcheck source=/dev/null
S=all source "$FCB"
assert_eq "S=all preview" "1" "$FZF_COMPLETE_PREVIEW"
assert_eq "S=all nav" "1" "$FZF_COMPLETE_NAVIGATION"
# shellcheck source=/dev/null
S=0 source "$FCB"
assert_eq "S=0 resets preview" "1" "$FZF_COMPLETE_PREVIEW"
for p in 4 5 6 7 8 9 10 11; do
    # shellcheck source=/dev/null
    S=$p source "$FCB" > /dev/null
    case $p in
        4) assert_contains "S=4 git source" "git-source.bash" "$FZF_COMPLETE_SOURCE" ;;
        5) assert_contains "S=5 exclude junk" "node_modules" "$FZF_COMPLETE_EXCLUDE" ;;
        6) assert_eq "S=6 hidden off" "0" "$FZF_COMPLETE_SHOW_HIDDEN" ;;
        7) assert_eq "S=7 files only" "f" "$FZF_COMPLETE_FIND_TYPE" ;;
        8) assert_eq "S=8 dirs only" "d" "$FZF_COMPLETE_FIND_TYPE" ;;
        9) assert_eq "S=9 depth 3" "3" "$FZF_COMPLETE_MAXDEPTH" ;;
        10) assert_eq "S=10 subdirs" "1" "$FZF_COMPLETE_SCAN_SUBDIRS" ;;
        11) assert_eq "S=11 height 100%" "100%" "$FZF_COMPLETE_HEIGHT" ;;
    esac
done
# shellcheck source=/dev/null
S=0 source "$FCB" > /dev/null
assert_eq "S=0 resets height" "12" "$FZF_COMPLETE_HEIGHT"
assert_eq "S=0 resets dirs first" "1" "$FZF_COMPLETE_DIRS_FIRST"
assert_eq "S=0 resets nav" "1" "$FZF_COMPLETE_NAVIGATION"
assert_eq "S=0 resets height bind" "alt-h" "$FZF_COMPLETE_BIND_TOGGLE_HEIGHT"
assert_eq "S=0 resets source" "" "$FZF_COMPLETE_SOURCE"
assert_eq "S=? lists presets" "1" "$(S='?' source "$FCB" | grep -c 'S=all')"
unset "${!FZF_COMPLETE_@}"
export FZF_COMPLETE_CONFIG="$HOME/fcb-test-config"

echo "== executed CLI =="
out=$(bash "$FCB" --help)
assert_contains "help usage" "Usage: fcb-ctl" "$out"
assert_contains "help config" "config" "$out"
assert_contains "help bindings" "bindings" "$out"
assert_contains "help mdbook" "mdbook" "$out"
assert_eq "no args = help" "$out" "$(bash "$FCB")"
out=$(bash "$FCB" bogus 2>&1) || true
assert_contains "unknown subcommand" "unknown subcommand" "$out"
out=$(bash "$FCB" version)
assert_contains "version name" "fzf-complete" "$out"

echo "== get / set =="
rm -f "$FZF_COMPLETE_CONFIG"
assert_eq "default kind" "all" "$(bash "$FCB" get FZF_COMPLETE_KIND_FILTER)"
assert_eq "numeric default" "5" "$(bash "$FCB" get FZF_COMPLETE_SUBDIRS_DEPTH)"
bash "$FCB" set FZF_COMPLETE_KIND_FILTER dirs >/dev/null
assert_eq "config value after set" "dirs" "$(bash "$FCB" get FZF_COMPLETE_KIND_FILTER)"
assert_eq "env beats config" "files" "$(FZF_COMPLETE_KIND_FILTER=files bash "$FCB" get FZF_COMPLETE_KIND_FILTER)"
out=$(bash "$FCB" get)
assert_contains "table lists keys" "FZF_COMPLETE_HEIGHT" "$out"
cat > "$FZF_COMPLETE_CONFIG" <<'CFG'
# a comment
FZF_COMPLETE_HEIGHT=20
FZF_COMPLETE_COLOR=0
CFG
bash "$FCB" set FZF_COMPLETE_HEIGHT 30 >/dev/null
bash "$FCB" set FZF_COMPLETE_LAYOUT default >/dev/null
conf=$(cat "$FZF_COMPLETE_CONFIG")
assert_contains "existing key replaced" "FZF_COMPLETE_HEIGHT=30" "$conf"
assert_contains "comment preserved" "# a comment" "$conf"
assert_contains "other key kept" "FZF_COMPLETE_COLOR=0" "$conf"
assert_contains "new key appended" "FZF_COMPLETE_LAYOUT=default" "$conf"
bash "$FCB" set FZF_COMPLETE_COLOR 1 >/dev/null
assert_not_contains "no duplicate" "FZF_COMPLETE_COLOR=0" "$(cat "$FZF_COMPLETE_CONFIG")"
out=$(bash "$FCB" set PATH /evil 2>&1) || true
assert_contains "key prefix enforced" "must start with FZF_COMPLETE_" "$out"

echo "== bindings / completion / install =="
out=$(FZF_COMPLETE_BIND_TOGGLE_SIZE=alt-x bash "$FCB" bindings)
assert_contains "rebound key shown" "alt-x" "$out"
out=$(bash "$FCB" bindings)
assert_contains "default size key shown" "alt-z" "$out"
out=$(bash "$FCB" completion bash)
assert_contains "completion registers fcb-ctl" "complete -F _fcb_ctl_completions fcb-ctl" "$out"
assert_contains "completion lists mdbook" "mdbook" "$out"
bash -n <(printf '%s' "$out")
out=$(bash "$FCB" install --print)
assert_contains "install source line" "source" "$out"
assert_contains "install bind line" "bind -x" "$out"
out=$(bash "$FCB" install 2>&1) || true
assert_contains "install needs --print" "usage" "$out"

echo "$PASS $FAIL"
