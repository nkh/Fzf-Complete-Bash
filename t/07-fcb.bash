#!/usr/bin/env bash
# fcb-ctl: config, plugin, preset, and completion CLI.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

FCB="$ROOT/scripts/fcb-ctl"
for v in ${!FCB_@}; do unset "$v"; done
export FCB_CONFIG="$HOME/fcb-test-config"

echo "== executed CLI =="
out=$(bash "$FCB" --help)
assert_contains "help usage" "Usage: fcb-ctl" "$out"
assert_contains "help plugin" "plugin NAME|DIR..." "$out"
assert_contains "help bindings" "bindings" "$out"
assert_contains "help preset" "preset [NAME]" "$out"
assert_contains "help config file option" "--config-file" "$out"
assert_eq "no args = help" "$out" "$(bash "$FCB")"
sha=$(git -C "$ROOT" rev-parse HEAD)
out=$(bash "$FCB" version)
assert_eq "version 3.0" "fcb-ctl 3.0 ($sha)" "$out"
out=$(bash "$FCB" bogus 2>&1) || true
assert_contains "unknown subcommand" "unknown subcommand" "$out"
out=$(bash "$FCB" -f 2>&1) || true
assert_contains "config option needs a file" "needs a config file" "$out"

echo "== presets =="
pconf=$HOME/preset-config
rm -f "$pconf"
out=$(FCB_CONFIG="$pconf" bash "$FCB" preset size-and-dirs)
assert_contains "preset size-and-dirs message" "preset size-and-dirs enabled" "$out"
assert_contains "preset pointer written" "FCB_PRESET_FILE=" "$(cat "$pconf")"
assert_eq "preset size-and-dirs size" "1" "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_SHOW_SIZE)"
assert_eq "preset size-and-dirs dirs" "1" "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_DIRS_FIRST)"
assert_eq "preset pointer value" "size-and-dirs" "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_PRESET_FILE)"
FCB_CONFIG="$pconf" bash "$FCB" preset git >/dev/null
assert_eq "preset git plugin" "git" "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_PLUGIN)"
assert_contains "preset git source" "plugins/git/fcb-git-source" \
    "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_SOURCE)"
FCB_CONFIG="$pconf" bash "$FCB" preset all >/dev/null
assert_eq "preset all preview" "--preview-window=right:65%:wrap" \
    "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_PREVIEW)"
assert_eq "preset all nav" "1" "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_NAVIGATION)"
assert_eq "preset current printed" "all" "$(FCB_CONFIG="$pconf" bash "$FCB" preset)"
for p in exclude-junk hide-hidden files-only dirs-only depth-3 subdirs full-height; do
    FCB_CONFIG="$pconf" bash "$FCB" preset "$p" >/dev/null
    case $p in
        exclude-junk) assert_contains "preset exclude-junk exclude junk" "node_modules" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_EXCLUDE)" ;;
        hide-hidden) assert_eq "preset hide-hidden hidden off" "0" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_SHOW_HIDDEN)" ;;
        files-only) assert_eq "preset files-only" "f" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_FIND_TYPE)" ;;
        dirs-only) assert_eq "preset dirs-only" "d" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_FIND_TYPE)" ;;
        depth-3) assert_eq "preset depth-3" "3" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_MAXDEPTH)" ;;
        subdirs) assert_eq "preset subdirs" "1" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_SCAN_SUBDIRS)" ;;
        full-height) assert_eq "preset full-height" "--height=100%" \
            "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_HEIGHT)" ;;
    esac
done
FCB_CONFIG="$pconf" bash "$FCB" preset reset >/dev/null
assert_eq "preset reset resets height" "--height=50%" \
    "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_HEIGHT)"
assert_eq "preset reset resets plugin" "fs" \
    "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_PLUGIN)"
FCB_CONFIG="$pconf" bash "$FCB" preset default >/dev/null
assert_eq "preset default pointer" "default" \
    "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_PRESET_FILE)"
assert_eq "preset default size off" "0" \
    "$(FCB_CONFIG="$pconf" bash "$FCB" get FCB_SHOW_SIZE)"
out=$(FCB_CONFIG="$pconf" bash "$FCB" presets)
assert_contains "presets lists size-and-dirs" "size-and-dirs" "$out"
assert_contains "presets lists all" "all" "$out"
assert_contains "presets lists default" "default" "$out"
out=$(FCB_CONFIG="$pconf" bash "$FCB" preset nope 2>&1) || true
assert_contains "unknown preset fails" "preset not found" "$out"
out=$(FCB_CONFIG="$pconf" bash "$FCB" preset ../x 2>&1) || true
assert_contains "bad preset name fails" "invalid preset name" "$out"

echo "== --config-file / -f =="
custom=$HOME/specific.conf
rm -f "$custom" "$FCB_CONFIG"
bash "$FCB" -f "$custom" set FCB_HEIGHT '--height=22' >/dev/null
assert_contains "explicit config set" "FCB_HEIGHT=--height=22" "$(cat "$custom")"
[[ ! -e $FCB_CONFIG ]] && { echo "  PASS  explicit file leaves default config alone"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  explicit file created default config"; FAIL=$((FAIL + 1)); }
assert_eq "explicit config get" "--height=22" \
    "$(bash "$FCB" -f "$custom" get FCB_HEIGHT)"
bash "$FCB" --config-file="$custom" set FCB_LAYOUT '--layout=default' >/dev/null
assert_contains "config-file= set" "FCB_LAYOUT=--layout=default" "$(cat "$custom")"
bash "$FCB" -f "$custom" plugin git >/dev/null
assert_contains "explicit plugin writes file" "FCB_PLUGIN=git" "$(cat "$custom")"
assert_eq "explicit plugin value" "git" "$(bash "$FCB" -f "$custom" get FCB_PLUGIN)"
out=$(EDITOR=echo bash "$FCB" -f "$custom" config)
assert_contains "explicit config opens file" "$custom" "$out"

echo "== get / set =="
rm -f "$FCB_CONFIG"
assert_eq "default height" "--height=50%" "$(bash "$FCB" get FCB_HEIGHT)"
assert_eq "default fzf opts" "--ansi --no-sort" "$(bash "$FCB" get FCB_FZF_OPTS)"
assert_contains "default source hook" "fcb-source-fs" "$(bash "$FCB" get FCB_SOURCE)"
bash "$FCB" set FCB_HEIGHT dirs >/dev/null
assert_eq "config value after set" "10" "$(bash "$FCB" set FCB_HEIGHT 10 >/dev/null; bash "$FCB" get FCB_HEIGHT)"
assert_eq "env beats config" "44" "$(FCB_HEIGHT=44 bash "$FCB" get FCB_HEIGHT)"
out=$(bash "$FCB" get)
assert_contains "table lists keys" "FCB_HEIGHT" "$out"
{
    printf 'source "%s/fcb-complete.conf"\n' "$ROOT"
    printf '# a comment\nFCB_HEIGHT=20\nFCB_LAYOUT=--layout=default\n'
} > "$FCB_CONFIG"
bash "$FCB" set FCB_HEIGHT 30 >/dev/null
conf=$(cat "$FCB_CONFIG")
assert_contains "existing key replaced" "FCB_HEIGHT=30" "$conf"
assert_contains "comment preserved" "# a comment" "$conf"
assert_contains "other key kept" "FCB_LAYOUT=--layout=default" "$conf"
bash "$FCB" set FCB_BORDER --border >/dev/null
assert_contains "new key appended" "FCB_BORDER=--border" "$(cat "$FCB_CONFIG")"
bash "$FCB" set FCB_PLUGINS 'fs git rg' >/dev/null
assert_contains "space value quoted in config" "FCB_PLUGINS='fs git rg'" "$(cat "$FCB_CONFIG")"
assert_eq "space value reads back" "fs git rg" "$(bash "$FCB" get FCB_PLUGINS 2>/dev/null)"
out=$(bash "$FCB" set PATH /evil 2>&1) || true
assert_contains "key prefix enforced" "must start with FCB_" "$out"

echo "== bindings =="
out=$(FCB_BIND_TOGGLE_SIZE=alt-x bash "$FCB" bindings)
assert_contains "rebound key shown" "alt-x" "$out"
out=$(bash "$FCB" bindings)
assert_contains "default size key shown" "alt-s" "$out"
assert_contains "default mark bind shown" "mark" "$out"

echo "== plugin =="
rm -f "$FCB_CONFIG"
out=$(bash "$FCB" plugin git)
assert_eq "plugin succeeds silently" "" "$out"
conf=$(cat "$FCB_CONFIG")
assert_contains "git plugin line" "FCB_PLUGIN=git" "$conf"
assert_contains "single plugin list only git" "FCB_PLUGINS=git" "$conf"
out=$(bash "$FCB" get FCB_SOURCE)
assert_contains "git source resolves" "plugins/git/fcb-git-source" "$out"
out=$(bash "$FCB" plugin fs)
conf=$(cat "$FCB_CONFIG")
assert_contains "fs plugin line" "FCB_PLUGIN=fs" "$conf"
assert_contains "single fs plugin list" "FCB_PLUGINS=fs" "$conf"
bash "$FCB" plugin rg fs >/dev/null
conf=$(cat "$FCB_CONFIG")
assert_contains "multi plugin starts first" "FCB_PLUGIN=rg" "$conf"
assert_contains "multi plugin list quoted in order" "FCB_PLUGINS='rg fs'" "$conf"
assert_eq "multi plugin get first" "rg" "$(bash "$FCB" get FCB_PLUGIN)"
assert_eq "multi plugin get list" "rg fs" "$(bash "$FCB" get FCB_PLUGINS)"
out=$(bash "$FCB" check-config)
assert_contains "multi plugin check-config ok" "config ok" "$out"
rc=0; out=$(bash "$FCB" plugin rg nosuch 2>&1) || rc=$?
assert_eq "unknown second plugin fails" "1" "$rc"
assert_contains "failed multi plugin keeps first" "FCB_PLUGINS='rg fs'" "$(cat "$FCB_CONFIG")"
rc=0; out=$(bash "$FCB" plugin nosuch 2>&1) || rc=$?
assert_eq "unknown plugin fails" "1" "$rc"
assert_eq "unknown plugin fails silently" "" "$out"
rc=0; out=$(bash "$FCB" plugin 2>&1) || rc=$?
assert_eq "plugin needs a name" "1" "$rc"
assert_eq "missing plugin name is silent" "" "$out"
rc=0; out=$(bash "$FCB" plugin use git 2>&1) || rc=$?
assert_eq "old use form is rejected" "1" "$rc"
assert_eq "old use form is silent" "" "$out"

echo "== plugin directory =="
custom_fs=$HOME/custom-fs
cp -R "$ROOT/plugins/fs" "$custom_fs"
out=$(bash "$FCB" plugin "$custom_fs")
assert_eq "plugin dir succeeds silently" "" "$out"
assert_contains "plugin dir saved absolute" "FCB_PLUGIN=$custom_fs" "$(cat "$FCB_CONFIG")"
out=$(bash "$FCB" get FCB_SOURCE)
assert_contains "plugin dir source resolves" "$custom_fs/fcb-source-fs" "$out"
out=$(bash "$FCB" check-config)
assert_contains "check-config path plugin ok" "config ok" "$out"
assert_contains "check-config path plugin entry checked" "$custom_fs/fcb-fs.conf" "$out"

echo "== check-config =="
goodconf=$HOME/good-check
printf 'FCB_HEIGHT=20\n' > "$goodconf"
out=$(bash "$FCB" check-config "$goodconf")
assert_contains "check-config accepts valid file" "config ok" "$out"
badconf=$HOME/bad-check
printf 'FCB_HEIGHT=(\n' > "$badconf"
rc=0; out=$(bash "$FCB" check-config "$badconf" 2>&1) || rc=$?
assert_eq "check-config rejects syntax error" "1" "$rc"
assert_contains "check-config syntax message" "invalid Bash syntax" "$out"
quoteconf=$HOME/quote-check
printf 'FCB_TMUX_OPTS=-p 80%%,60%%\n' > "$quoteconf"
rc=0; out=$(bash "$FCB" check-config "$quoteconf" 2>&1) || rc=$?
assert_eq "check-config rejects unquoted metacharacters" "1" "$rc"
assert_contains "check-config quote message" "quote it" "$out"
out=$(bash "$FCB" check-config)
assert_contains "check-config default files ok" "config ok" "$out"

echo "== fcb options and completion =="
FCB_BIN_CMD="$ROOT/scripts/fcb"
out=$(bash "$FCB_BIN_CMD" --help)
assert_contains "fcb help usage" "Usage: fcb" "$out"
assert_contains "fcb help plugin" "--plugin" "$out"
assert_contains "fcb help preset" "--preset" "$out"
assert_contains "fcb help config" "--config" "$out"
out=$(bash "$FCB_BIN_CMD" --version)
assert_eq "fcb version 3.0" "fcb 3.0 ($sha)" "$out"
rc=0; out=$(bash "$FCB_BIN_CMD" --bogus 2>&1) || rc=$?
assert_eq "fcb unknown option exit 2" "2" "$rc"
assert_contains "fcb unknown option message" "unknown option" "$out"
rc=0; out=$(bash "$FCB_BIN_CMD" -p nosuch >/dev/null 2>&1) || rc=$?
assert_eq "fcb unknown plugin exit 2" "2" "$rc"
rc=0; out=$(bash "$FCB_BIN_CMD" --preset nosuch 2>&1 >/dev/null) || rc=$?
assert_eq "fcb unknown preset exit 2" "2" "$rc"
rc=0; out=$(bash "$FCB_BIN_CMD" --config "$HOME/no-such-config" 2>&1 >/dev/null) || rc=$?
assert_eq "fcb missing config exit 2" "2" "$rc"
out=$(bash "$FCB_BIN_CMD" --help | grep -c 'end of options' || true)
assert_eq "fcb help lists --" "1" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
    bash -c 'source "$1"; declare -F _fcb_completions' _ "$SCRIPT")
assert_contains "core loads fcb completion" "_fcb_completions" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
    bash -c 'source "$1"
        COMP_WORDS=(fcb --plugin ""); COMP_CWORD=2
        _fcb_completions
        printf "%s\n" "${COMPREPLY[@]}"' _ "$SCRIPT")
assert_contains "fcb plugin completion lists git" "git" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
    bash -c 'source "$1"
        COMP_WORDS=(fcb -); COMP_CWORD=1
        _fcb_completions
        printf "%s\n" "${COMPREPLY[@]}"' _ "$SCRIPT")
assert_contains "fcb option completion lists plugin" "--plugin" "$out"

# Reuse the test config path for the remaining checks.
export FCB_CONFIG="$HOME/fcb-test-config"
echo "== completion / install =="
out=$(bash "$FCB" completion bash)
assert_contains "completion registers fcb-ctl" "complete -F _fcb_ctl_completions fcb-ctl" "$out"
assert_contains "completion registers fcb" "complete -F _fcb_completions fcb" "$out"
assert_contains "completion lists plugin" "plugin" "$out"
bash -n <(printf '%s' "$out")
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
    bash -c 'source "$1"; declare -F _fcb_ctl_completions' _ "$SCRIPT")
assert_contains "core loads fcb-ctl completion" "_fcb_ctl_completions" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
    bash -c 'source "$1"
        COMP_WORDS=(fcb-ctl set ""); COMP_CWORD=2
        _fcb_ctl_completions
        printf "%s\n" "${COMPREPLY[@]}"' _ "$SCRIPT")
assert_contains "set completion lists FCB vars" "FCB_HEIGHT" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
    bash -c 'source "$1"
        COMP_WORDS=(fcb-ctl plugin ""); COMP_CWORD=2
        _fcb_ctl_completions
        printf "%s\n" "${COMPREPLY[@]}"' _ "$SCRIPT")
assert_contains "plugin completion lists git" "git" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$pconf" \
    bash -c 'source "$1"
        COMP_WORDS=(fcb-ctl preset ""); COMP_CWORD=2
        _fcb_ctl_completions
        printf "%s\n" "${COMPREPLY[@]}"' _ "$SCRIPT")
assert_contains "preset completion lists size-and-dirs" "size-and-dirs" "$out"
out=$(bash "$FCB" install --print)
assert_contains "install source line" "source" "$out"
assert_contains "install bind line" "bind -x" "$out"
out=$(bash "$FCB" install 2>&1) || true
assert_contains "install needs --print" "usage" "$out"

echo "== mdbook rebuild when sources are newer =="
book_home=$HOME/book-home
rm -rf "$book_home"
mkdir -p "$book_home/bin" "$book_home/docs/src" "$book_home/docs/book" "$book_home/openbin"
cp "$FCB" "$book_home/bin/fcb-ctl"
printf '[book]\ntitle = "x"\n' > "$book_home/docs/book.toml"
printf '# Summary\n\n- [Introduction](introduction.md)\n' > "$book_home/docs/src/SUMMARY.md"
printf 'old\n' > "$book_home/docs/book/index.html"
touch -d '2020-01-01 00:00:00' "$book_home/docs/book/index.html"
printf '#!/usr/bin/env bash\nmkdir -p book\nprintf "rebuilt\\n" > book/index.html\n' > "$book_home/bin/mdbook"
printf '#!/usr/bin/env bash\nprintf "%%s" "$1" > %q\n' "$book_home/opened" > "$book_home/openbin/xdg-open"
chmod +x "$book_home/bin/mdbook" "$book_home/openbin/xdg-open"
PATH="$book_home/bin:$book_home/openbin:$PATH" bash "$book_home/bin/fcb-ctl" mdbook
assert_eq "mdbook stale book rebuilt" "rebuilt" "$(cat "$book_home/docs/book/index.html")"
assert_eq "mdbook opens rebuilt index" "$book_home/docs/book/index.html" "$(cat "$book_home/opened")"
header=$(cat "$book_home/docs/src/SUMMARY.md")
assert_contains "mdbook summary fixture kept" "Introduction" "$header"

rm -rf "$book_home"
echo "$PASS $FAIL"
