#!/usr/bin/env bash
# Config is sourced Bash; environment set before load wins.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

conf=$HOME/test-config
cat > "$conf" <<'CFG'
FZF_COMPLETE_HEIGHT=40
FZF_COMPLETE_PATH_MARGIN=$((10 + 5))
FZF_COMPLETE_JUNK='.svn foo'
FZF_COMPLETE_BIND_TOGGLE_SIZE=alt-x
CFG

echo "== config is sourced bash =="
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG=$conf bash -c 'source "$1"; printf "%s|%s|%s|%s" "$FZF_COMPLETE_HEIGHT" "$FZF_COMPLETE_PATH_MARGIN" "$FZF_COMPLETE_JUNK" "$FZF_COMPLETE_BIND_TOGGLE_SIZE"' _ "$SCRIPT")
assert_eq "config overrides defaults" "40|15|.svn foo|alt-x" "$out"

echo "== pre-set environment wins =="
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG=$conf FZF_COMPLETE_HEIGHT=77 bash -c 'source "$1"; printf "%s" "$FZF_COMPLETE_HEIGHT"' _ "$SCRIPT")
assert_eq "env beats config" "77" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG=$conf FZF_COMPLETE_HEIGHT=77 bash -c 'source "$1"; printf "%s" "$FZF_COMPLETE_BIND_TOGGLE_SIZE"' _ "$SCRIPT")
assert_eq "other config keys still apply" "alt-x" "$out"

echo "== non-exported pre-set shell variables win too =="
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$conf" bash -c '
FZF_COMPLETE_HEIGHT=88
source "$1"
a=$FZF_COMPLETE_HEIGHT
_fc_load_config
printf "%s|%s" "$a" "$FZF_COMPLETE_HEIGHT"' _ "$SCRIPT")
assert_eq "non-exported pre-set wins before and after reload" "88|88" "$out"

echo "== defaults when no config =="
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG=/nonexistent bash -c 'source "$1"; printf "%s|%s|%s" "$FZF_COMPLETE_HEIGHT" "$FZF_COMPLETE_MAXDEPTH" "$FZF_COMPLETE_FIND_TYPE"' _ "$SCRIPT")
assert_eq "built-in defaults" "12|1|fdl" "$out"

echo "== legacy unquoted config lines fail with an error =="
legacy=$HOME/legacy-config
cat > "$legacy" <<'CFG'
FZF_COMPLETE_HEIGHT=12                 # old unquoted number is fine
FZF_COMPLETE_TMUX_OPTS=-p 80%,60%      # old unquoted popup flags
FZF_COMPLETE_FILTER_SET_web=node_modules, dist, *.min.js
FZF_COMPLETE_FILTER_SET_python=__pycache__, *.pyc
FZF_COMPLETE_FILTER_SET_build=build, target, *.o
CFG
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$legacy" bash -c 'source "$1" 2>"$2"; echo rc=$?' _ "$SCRIPT" "$HOME/legacy-err")
err=$(cat "$HOME/legacy-err")
assert_contains "legacy config fails" "rc=1" "$out"
assert_contains "error names the file and line" "$legacy:2" "$err"
assert_contains "error asks to quote" "quote it" "$err"
assert_not_contains "no shell command errors" "command not found" "$err"

# Invalid Bash syntax fails before sourcing anything.
bad=$HOME/bad-config
printf 'FZF_COMPLETE_HEIGHT=(\n' > "$bad"
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$bad" bash -c 'source "$1" 2>"$2"; echo rc=$?' _ "$SCRIPT" "$HOME/bad-err")
assert_contains "syntax error fails" "rc=1" "$out"
assert_contains "syntax error message" "invalid Bash syntax" "$(cat "$HOME/bad-err")"

# The shipped config template must source without errors too.
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$ROOT/fzf-complete.conf" bash -c 'source "$1" 2>"$2"; printf "%s" "$FZF_COMPLETE_TMUX_OPTS"' _ "$SCRIPT" "$HOME/tpl-err")
assert_eq "config template has no errors" "" "$(cat "$HOME/tpl-err")"
assert_eq "config template popup flags" "-p 80%,60%" "$out"

echo "== config edits apply on next load (Ctrl-F reload) =="
rconf=$HOME/reload-config
printf 'FZF_COMPLETE_HEIGHT=30\n' > "$rconf"
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$rconf" bash -c '
source "$1"
a=$FZF_COMPLETE_HEIGHT
printf "FZF_COMPLETE_HEIGHT=55\n" > "$2"
_fc_load_config
b=$FZF_COMPLETE_HEIGHT
printf "FZF_COMPLETE_SHOW_SIZE=1\n" > "$2"
_fc_load_config
c=$FZF_COMPLETE_HEIGHT
d=$FZF_COMPLETE_SHOW_SIZE
printf "%s|%s|%s|%s" "$a" "$b" "$c" "$d"' _ "$SCRIPT" "$rconf")
assert_eq "reload picks edit and resets removed key" "30|55|12|1" "$out"

out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$rconf" FZF_COMPLETE_HEIGHT=77 bash -c '
source "$1"
printf "FZF_COMPLETE_HEIGHT=55\nFZF_COMPLETE_SHOW_SIZE=1\n" > "$2"
_fc_load_config
printf "%s|%s" "$FZF_COMPLETE_HEIGHT" "$FZF_COMPLETE_SHOW_SIZE"' _ "$SCRIPT" "$rconf")
assert_eq "env still wins after reload" "77|1" "$out"

out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$rconf" bash -c 'source "$1"; printenv FZF_COMPLETE_HEIGHT || echo unset' _ "$SCRIPT")
assert_eq "config values are not exported" "unset" "$out"

out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$rconf" bash -c '
source "$1"
printf "FZF_COMPLETE_HEIGHT=66\n" > "$2"
bash "$3/scripts/fcb-ctl" get FZF_COMPLETE_HEIGHT' _ "$SCRIPT" "$rconf" "$ROOT")
assert_eq "fcb-ctl get sees edited config" "66" "$out"

echo "== widget reloads config and passes it to helpers =="
fake=$HOME/fakebin; mkdir -p "$fake"
printf '#!/usr/bin/env bash\nprintf "%%s|%%s|%%s" "$FZF_COMPLETE_PREVIEW_FILE" "$FZF_COMPLETE_TMP" "$FZF_COMPLETE_HEIGHT" > %q\nexit 1\n' "$HOME/fzf-seen" > "$fake/fzf"
chmod +x "$fake/fzf"
printf 'FZF_COMPLETE_HEIGHT=30\n' > "$rconf"
(env -i PATH="$fake:$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$rconf" bash -c '
source "$1"
printf "FZF_COMPLETE_HEIGHT=44\nFZF_COMPLETE_PREVIEW_FILE=my-preview-cmd\n" > "$2"
READLINE_LINE=""; READLINE_POINT=0
fzf_complete_path' _ "$SCRIPT" "$rconf")
seen=$(cat "$HOME/fzf-seen")
assert_contains "widget reload got new config" "|44" "$seen"
assert_contains "helper got preview config" "my-preview-cmd|/" "$seen"
tmpseen=$(printf '%s' "$seen" | cut -d'|' -f2)
assert_contains "helper got tmp dir" "tmp." "$tmpseen"

# The shipped config template must source without errors too.
out=$(env -i PATH="$PATH" HOME="$HOME" FZF_COMPLETE_CONFIG="$ROOT/fzf-complete.conf" bash -c 'source "$1" 2>"$2"; printf "%s" "$FZF_COMPLETE_TMUX_OPTS"' _ "$SCRIPT" "$HOME/tpl-err")
assert_eq "config template has no errors" "" "$(cat "$HOME/tpl-err")"
assert_eq "config template popup flags" "-p 80%,60%" "$out"

echo "$PASS $FAIL"
