#!/usr/bin/env bash
# Template plugin and shell recipes.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

TPL="$ROOT/plugins/template"

echo "== git recipe when core is sourced =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
      bash -c 'source "$1"; fcb_git; printf "%s|%s|%s" "$FCB_PLUGIN" "$FCB_SOURCE" "$FCB_FILTER"' _ "$SCRIPT")
assert_contains "fcb_git selects git plugin" "git|" "$out"
assert_contains "fcb_git loads git source" "plugins/git/fcb-git-source" "$out"
assert_contains "fcb_git uses git filter" "plugins/git/fcb-git-filter" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
      bash -c 'source "$1"; fcb_git; fcb_use_plugin fs; printf "%s|%s" "$FCB_PLUGIN" "$FCB_SOURCE"' _ "$SCRIPT")
assert_contains "fcb_use_plugin switches back" "fs|" "$out"
assert_contains "fcb_use_plugin loads fs source" "plugins/fs/fcb-source-fs" "$out"
litconf=$HOME/literal-plugin-config
printf 'FCB_PLUGIN=fs\n' > "$litconf"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$litconf" \
      bash -c 'source "$1"; fcb_git; printf "%s|%s" "$FCB_PLUGIN" "$FCB_SOURCE"' _ "$SCRIPT")
assert_contains "fcb_git wins over literal config plugin" "git|" "$out"
assert_contains "fcb_git loads git source over literal config" "plugins/git/fcb-git-source" "$out"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" \
      bash -c 'source "$1"; fcb_use_plugin 2>&1; printf "rc=%s" "$?"' _ "$SCRIPT")
assert_contains "fcb_use_plugin needs a name" "usage" "$out"
assert_contains "fcb_use_plugin usage exit 2" "rc=2" "$out"

echo "== template entry config =="
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN=template \
      bash -c 'source "$1"; printf "%s|%s|%s|%s|%s|%s|%s|%s" "$FCB_TEMPLATE_DIR" "$FCB_SOURCE" "$FCB_FILTER" "$FCB_RESULT" "$FCB_BINDINGS" "$FCB_PREVIEW_COMMAND" "$FCB_INFO_COMMAND" "$FCB_HELP"' _ "$SCRIPT")
assert_contains "template dir exported" "$TPL" "$out"
assert_contains "template source hook" "$TPL/fcb-source-template" "$out"
assert_contains "template filter hook" "$TPL/fcb-filter-template" "$out"
assert_contains "template result hook" "$TPL/fcb-result-template" "$out"
assert_contains "template bindings hook" "$TPL/fcb-bindings-template" "$out"
assert_contains "template preview hook" "$TPL/fcb-preview-template {1} {2} {3}" "$out"
assert_contains "template info hook" "$TPL/fcb-info-template" "$out"
assert_contains "template help file" "$TPL/fcb-help" "$out"

echo "== template helpers =="
tmp=$(mktemp -d)
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-source-template"); rc=$?
assert_eq "template source exits 0" "0" "$rc"
assert_eq "template source empty" "" "$out"
rec=$'\tdisplay\tpath\t1 2 f'
out=$(printf '%s\n' "$rec" | env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-filter-template"); rc=$?
assert_eq "template filter exits 0" "0" "$rc"
assert_eq "template filter passes records" "$rec" "$out"
out=$(printf 'x\n' | env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-filter-template" 2>/dev/null)
assert_eq "template filter drops malformed" "" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_MODE=widget FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-result-template" </dev/null); rc=$?
assert_eq "template result exits 0" "0" "$rc"
assert_eq "template result empty" "" "$out"
out=$(env FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-bindings-template"); rc=$?
assert_eq "template bindings default empty" "" "$out"
out=$(env FCB_BIN="$ROOT/scripts" FCB_BIND_TEMPLATE_ACTION=alt-g bash "$TPL/fcb-bindings-template")
assert_contains "template binding uses state helper" "fcb-template-state" "$out"
assert_contains "template binding uses list helper" "fcb-list-template" "$out"
assert_contains "template binding label" "template" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
      bash "$TPL/fcb-template-state" toggle)
assert_contains "template state toggles" "state_enabled=1" "$(cat "$tmp/template/state")"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' FCB_SOURCE="$TPL/fcb-source-template" FCB_FILTER="$TPL/fcb-filter-template" \
      bash "$TPL/fcb-list-template")
assert_eq "template list empty" "" "$out"
[[ -f $tmp/list ]] && { echo "  PASS  template list saved"; PASS=$((PASS+1)); } || { echo "  FAIL  template list not saved"; FAIL=$((FAIL+1)); }
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" FCB_CWD="$WORKDIR" FCB_WORD='' \
      bash "$TPL/fcb-info-template")
assert_contains "template info shows title" "$WORKDIR" "$out"
assert_contains "template info shows plugin label" "template: $WORKDIR" "$out"
out=$(env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-preview-template" "" "/x" "data"); rc=$?
assert_eq "template preview exits 0" "0" "$rc"
rc=0; env FCB_SESSION_DIR="$tmp" FCB_BIN="$ROOT/scripts" bash "$TPL/fcb-preview-template" "" >/dev/null 2>&1 || rc=$?
assert_eq "template preview too few args" "2" "$rc"

echo "== template copied to an arbitrary directory =="
custom_tpl=$HOME/anywhere/mytemplate
mkdir -p "$HOME/anywhere"
cp -R "$TPL" "$custom_tpl"
out=$(env -i PATH="$PATH" HOME="$HOME" FCB_CONFIG="$ROOT/fcb-complete.conf" FCB_PLUGIN="$custom_tpl" \
      bash -c 'source "$1"; printf "%s|%s" "$FCB_TEMPLATE_DIR" "$FCB_SOURCE"' _ "$SCRIPT")
assert_contains "copied template dir" "$custom_tpl" "$out"
assert_contains "copied template source" "$custom_tpl/fcb-source-template" "$out"
out=$(cd "$WORKDIR" && env FCB_SESSION_DIR="$tmp" FCB_CWD="$custom_tpl" FCB_WORD='' FCB_MODE=widget FCB_BIN="$ROOT/scripts" \
      bash -c 'source "$1/lib/fcb-common.bash"; source "$2/fcb-template-defaults.bash"; "$2/fcb-info-template"' _ "$ROOT/scripts" "$custom_tpl")
assert_contains "copied template info" "$custom_tpl" "$out"

echo "== template can be selected =="
conf=$HOME/template-config
env FCB_CONFIG="$conf" XDG_CONFIG_HOME="$HOME/.config" bash "$ROOT/scripts/fcb-ctl" plugin template >/dev/null
assert_contains "plugin writes template" "FCB_PLUGIN=template" "$(cat "$conf")"
out=$(env FCB_CONFIG="$conf" bash "$ROOT/scripts/fcb-ctl" check-config)
assert_contains "template check-config ok" "config ok" "$out"

rm -rf "$tmp"
echo "$PASS $FAIL"
