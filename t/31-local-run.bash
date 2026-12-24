#!/usr/bin/env bash
# Run fcb from a clone without installing it. Assets come from the clone, but
# the user config and bookmark data stay in the user directories.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

clone=$WORKDIR/clone
mkdir -p "$clone"
cp -R "$ROOT/Makefile" "$ROOT/fcb-complete.bash" "$ROOT/fcb-complete.conf" \
    "$ROOT/scripts" "$ROOT/plugins" "$ROOT/presets" "$clone/"
clone=$(cd "$clone" && pwd -P)
template_copy=$WORKDIR/template.conf
cp "$clone/fcb-complete.conf" "$template_copy"
free_home=$WORKDIR/home
mkdir -p "$free_home" "$clone/proj"
printf 'one\n' > "$clone/proj/one.txt"
user_conf=$free_home/.config/fzf-complete/config
user_bookmarks=$free_home/.local/share/fzf-complete/bookmarks

echo "== core finds plugins and presets in the clone and config in HOME =="
out=$(cd "$clone" && env -i HOME="$free_home" PATH="$PATH" bash -c '
    source ./fcb-complete.bash
    printf "%s|%s|%s|%s" "$FCB_CONFIG" "$FCB_SOURCE" "$FCB_BOOKMARKS" "$FCB_PRESET_FILE"')
assert_contains "user config used from clone" "$user_conf" "$out"
assert_contains "clone fs plugin used" "$clone/plugins/fs/fcb-source-fs" "$out"
assert_contains "user bookmarks used from clone" "$user_bookmarks" "$out"
assert_contains "default preset still loads" "|default" "$out"
assert_eq "core source left HOME empty" "" "$(find "$free_home" -mindepth 1 2>/dev/null)"

out=$(env -i HOME="$free_home" PATH="$PATH" FCB_CONFIG="$WORKDIR/other.conf" \
    bash -c 'source "$1"; printf "%s" "$FCB_CONFIG"' _ "$clone/fcb-complete.bash")
assert_eq "explicit FCB_CONFIG wins in a clone" "$WORKDIR/other.conf" "$out"

echo "== fcb-ctl reads the user config and clone presets =="
ctl() {
    env -i HOME="$free_home" PATH="$PATH" bash "$clone/scripts/fcb-ctl" "$@"
}
assert_eq "fcb-ctl reads shipped template before user config exists" "fs" "$(ctl get FCB_PLUGIN)"
presets=$(ctl presets | tr '\n' ' ')
assert_contains "fcb-ctl lists repo presets" "preview" "$presets"
assert_contains "fcb-ctl lists default preset" "default" "$presets"
out=$(ctl bookmarks path)
assert_eq "fcb-ctl bookmark path is in HOME" "$user_bookmarks" "$out"
assert_eq "read-only fcb-ctl left HOME empty" "" "$(find "$free_home" -mindepth 1 2>/dev/null)"

echo "== fcb-ctl writes the user config and never the clone template =="
ctl preset preview >/dev/null
assert_eq "fcb-ctl uses user config after create" "$user_conf" "$(ctl get FCB_CONFIG)"
assert_eq "preset pointer updated in user config" "preview" "$(ctl preset)"
assert_contains "preset stored in user config" "FCB_PRESET_FILE=\${FCB_PRESET_FILE:-preview}" \
    "$(cat "$user_conf")"
cmp -s "$clone/fcb-complete.conf" "$template_copy" &&
    { echo "  PASS  preset left clone template unchanged"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  preset changed clone template"; FAIL=$((FAIL + 1)); }
assert_eq "no preset files copied to config directory" "no" \
    "$([[ -e $free_home/.config/fzf-complete/preview ]] && echo yes || echo no)"

ctl plugin rg
assert_contains "plugin written to user config" "FCB_PLUGIN=rg" "$(cat "$user_conf")"
assert_contains "plugin list written to user config" "FCB_PLUGINS=rg" "$(cat "$user_conf")"
cmp -s "$clone/fcb-complete.conf" "$template_copy" &&
    { echo "  PASS  plugin left clone template unchanged"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  plugin changed clone template"; FAIL=$((FAIL + 1)); }

ctl set FCB_HEIGHT --height=20
assert_contains "set wrote user config" "FCB_HEIGHT=--height=20" "$(cat "$user_conf")"
cmp -s "$clone/fcb-complete.conf" "$template_copy" &&
    { echo "  PASS  set left clone template unchanged"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  set changed clone template"; FAIL=$((FAIL + 1)); }

out=$(ctl bookmarks add "$clone/proj")
assert_contains "bookmark added from clone" "bookmark added" "$out"
assert_eq "bookmark stored in HOME" " : $clone/proj" "$(cat "$user_bookmarks")"
[[ ! -e $clone/.fcb ]] && { echo "  PASS  no bookmark data in clone"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  bookmark data written into clone"; FAIL=$((FAIL + 1)); }

echo "== fcb CLI finds user config and clone preset fallback =="
fake_bin=$WORKDIR/fakebin
mkdir -p "$fake_bin"
cat > "$fake_bin/fzf" <<'EOF'
#!/usr/bin/env bash
cat > "$FAKE_STDIN"
printf '%s\n' "$FAKE_OUT"
exit 0
EOF
chmod +x "$fake_bin/fzf"
out=$(cd "$clone/proj" && env -i HOME="$free_home" PATH="$fake_bin:$PATH" \
    FAKE_OUT="$clone/proj/one.txt" FAKE_STDIN="$WORKDIR/stdin" \
    bash "$clone/scripts/fcb" --preset preview --plugin fs)
assert_eq "fcb prints the chosen path" "$clone/proj/one.txt" "$out"
assert_contains "fcb listed files from the clone root" "one.txt" "$(cat "$WORKDIR/stdin")"
cmp -s "$clone/fcb-complete.conf" "$template_copy" &&
    { echo "  PASS  fcb CLI left clone template unchanged"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  fcb CLI changed clone template"; FAIL=$((FAIL + 1)); }

echo "== installed layout keeps the XDG default =="
install_like=$WORKDIR/install-like
mkdir -p "$install_like/share/fzf-complete"
cp -R "$ROOT/Makefile" "$ROOT/fcb-complete.bash" "$ROOT/fcb-complete.conf" \
    "$ROOT/scripts" "$ROOT/plugins" "$ROOT/presets" "$install_like/share/fzf-complete/"
rm -f "$install_like/share/fzf-complete/Makefile"
uhome=$WORKDIR/installed-home
mkdir -p "$uhome"
out=$(env -i HOME="$uhome" PATH="$PATH" bash -c '
    source "$1"
    printf "%s" "$FCB_CONFIG"' _ "$install_like/share/fzf-complete/fcb-complete.bash")
assert_eq "installed layout uses user config" "$uhome/.config/fzf-complete/config" "$out"
assert_eq "read-only check left installed HOME empty" "" "$(find "$uhome" -mindepth 1 2>/dev/null)"

echo "== preset files are not copied into the current directory =="
run_dir=$WORKDIR/preset-run
mkdir -p "$run_dir"
ctl_installed="$install_like/share/fzf-complete/scripts/fcb-ctl"
out=$(cd "$run_dir" && env -i HOME="$uhome" PATH="$PATH" FCB_CONFIG=my.conf \
    bash "$ctl_installed" presets)
assert_contains "installed presets list shipped preset" "preview" "$out"
out=$(cd "$run_dir" && env -i HOME="$uhome" PATH="$PATH" FCB_CONFIG=my.conf \
    bash "$ctl_installed" preset preview)
assert_contains "installed preset selects shipped preset" "preset preview enabled" "$out"
[[ ! -e $run_dir/default && ! -e $run_dir/preview ]] &&
    { echo "  PASS  preset command copied no preset files to cwd"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  preset command copied preset files to cwd"; FAIL=$((FAIL + 1)); }

echo "== stale template pointer never redirects writes or core config =="
stale_home=$WORKDIR/stale-home
mkdir -p "$stale_home/.config/fzf-complete"
printf "FCB_PLUGINS='rg fs'\n" > "$stale_home/.config/fzf-complete/config"
out=$(cd "$clone" && env -i HOME="$stale_home" PATH="$PATH" \
    FCB_CONFIG="$clone/fcb-complete.conf" bash -c '
        source ./fcb-complete.bash
        printf "%s|%s" "$FCB_PLUGIN" "$FCB_PLUGINS"')
assert_eq "core ignores template FCB_CONFIG and reads user config" "rg|rg fs" "$out"
out=$(cd "$clone" && env -i HOME="$stale_home" PATH="$PATH" \
    FCB_CONFIG="$clone/fcb-complete.conf" bash "$clone/scripts/fcb-ctl" plugin fd 2>&1)
assert_eq "plugin with template FCB_CONFIG succeeds silently" "" "$out"
assert_contains "plugin with template FCB_CONFIG writes user config" "FCB_PLUGIN=fd" \
    "$(cat "$stale_home/.config/fzf-complete/config")"
cmp -s "$clone/fcb-complete.conf" "$template_copy" &&
    { echo "  PASS  plugin with template FCB_CONFIG left clone template unchanged"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  plugin with template FCB_CONFIG changed clone template"; FAIL=$((FAIL + 1)); }
out=$(cd "$clone" && env -i HOME="$stale_home" PATH="$PATH" \
    FCB_CONFIG="$clone/fcb-complete.conf" bash "$clone/scripts/fcb-ctl" \
    set FCB_PLUGINS 'fs rg git fd' 2>&1)
assert_eq "set list with template FCB_CONFIG succeeds silently" "" "$out"
assert_contains "quoted plugin list written to user config" "FCB_PLUGINS='fs rg git fd'" \
    "$(cat "$stale_home/.config/fzf-complete/config")"
cmp -s "$clone/fcb-complete.conf" "$template_copy" &&
    { echo "  PASS  set with template FCB_CONFIG left clone template unchanged"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  set with template FCB_CONFIG changed clone template"; FAIL=$((FAIL + 1)); }

echo "== re-sourcing core drops old loaded plugin state =="
old_home=$WORKDIR/old-home
mkdir -p "$old_home/.config/fzf-complete"
cp "$clone/fcb-complete.conf" "$old_home/.config/fzf-complete/config"
out=$(cd "$clone" && env -i HOME="$old_home" PATH="$PATH" bash -c '
    _fcb_load_config() { :; }
    FCB_PLUGIN=fd
    FCB_SOURCE=/old/fd-source
    source ./fcb-complete.bash
    printf "%s|%s" "$FCB_PLUGIN" "${FCB_SOURCE##*/}"')
assert_eq "old shell plugin state does not win after source" "fs|fcb-source-fs" "$out"

re_home=$WORKDIR/resource-home
mkdir -p "$re_home/.config/fzf-complete"
printf "FCB_PLUGINS=fd\n" > "$re_home/.config/fzf-complete/config"
out=$(cd "$clone" && env -i HOME="$re_home" PATH="$PATH" bash -c '
    source ./fcb-complete.bash
    printf "FCB_PLUGIN=fs\nFCB_PLUGINS=\n" > "$HOME/.config/fzf-complete/config"
    source ./fcb-complete.bash
    printf "%s|%s" "$FCB_PLUGIN" "${FCB_SOURCE##*/}"')
assert_eq "re-source drops previously loaded plugin" "fs|fcb-source-fs" "$out"

echo "== removing the clone leaves user data and the template stays clean =="
rm -rf "$clone"
assert_eq "clone is gone" "no" "$([[ -e $clone ]] && echo yes || echo no)"
cmp -s "$template_copy" "$ROOT/fcb-complete.conf" &&
    { echo "  PASS  repo template matches shipping template"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  repo template differs from shipping template"; FAIL=$((FAIL + 1)); }
[[ -s $user_conf ]] && { echo "  PASS  user config stays in HOME"; PASS=$((PASS + 1)); } ||
    { echo "  FAIL  user config missing after clone removal"; FAIL=$((FAIL + 1)); }

echo "$PASS $FAIL"
