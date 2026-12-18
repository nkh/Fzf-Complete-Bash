#!/usr/bin/env bash
# Static checks for the clean-implementation requirements.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

core=$(cat "$SCRIPT")
conf=$(cat "$ROOT/fzf-complete.conf")

echo "== size =="
lines=$(wc -l < "$SCRIPT")
if (( lines < 400 )); then echo "  PASS  core is $lines lines (< 400)"; PASS=$((PASS + 1))
else echo "  FAIL  core is $lines lines"; FAIL=$((FAIL + 1)); fi

echo "== removed designs are gone =="
for sym in path_ignore exclude_engine cap_records count_stream FZF_COMPLETE_MAX_ENTRIES FZF_COMPLETE_FULLSCREEN FZF_COMPLETE_USE_FD session.env; do
  assert_not_contains "no $sym in core" "$sym" "$core"
  assert_not_contains "no $sym in conf" "$sym" "$conf"
done
assert_not_contains "no fd backend" "-0 2>/dev/null" "$core"
assert_not_contains "no fzf version probe" "fzf --version" "$core"
assert_not_contains "no env dump discovery" "set -o posix" "$core"
assert_not_contains "no generated helper scripts" '< RELOAD' "$core"

echo "== one find process =="
assert_eq "single find call in core" "1" "$(grep -c '^\s*find "\$ROOT"' "$SCRIPT")"

echo "== no eval in expansion =="
expand_body=$(sed -n '/^_fc_expand()/,/^}/p' "$SCRIPT")
assert_not_contains "expand has no eval" "eval" "$expand_body"
assert_not_contains "expand has no printf -v injection" "printf -v \"\$in" "$expand_body"

echo "== static block is gone =="
assert_not_contains "no heredoc helper generation in core" "cat >" "$core"
assert_eq "reload command is not a temp file" "0" "$(grep -c 'reload_sh=' "$SCRIPT")"

echo "== helpers installed statically =="
for h in fcb fcb-ctl fcb-info fcb-sel-sync fcb-reload fcb-preview fcb-pick fcb-bookmarks; do
  [[ -x $ROOT/scripts/$h ]] && { echo "  PASS  $h present"; PASS=$((PASS + 1)); }
  [[ -x $ROOT/scripts/$h ]] || { echo "  FAIL  $h missing"; FAIL=$((FAIL + 1)); }
done
[[ ! -e $ROOT/scripts/fcs ]] && { echo "  PASS  fcs renamed"; PASS=$((PASS + 1)); }
[[ ! -e $ROOT/scripts/fcs ]] || { echo "  FAIL  old fcs still exists"; FAIL=$((FAIL + 1)); }

[[ -f $ROOT/examples/git-source.bash ]] && { echo "  PASS  git-source example present"; PASS=$((PASS + 1)); }
[[ -f $ROOT/examples/git-source.bash ]] || { echo "  FAIL  git-source example missing"; FAIL=$((FAIL + 1)); }

for man in docs/fzf-complete.7 docs/fcb.1 docs/fcb-ctl.1; do
  [[ -s $ROOT/$man ]] && { echo "  PASS  $man present"; PASS=$((PASS + 1)); }
  [[ -s $ROOT/$man ]] || { echo "  FAIL  $man missing"; FAIL=$((FAIL + 1)); }
done
assert_not_contains "man page has no fcs name" "fcs" "$(cat "$ROOT/docs/fcb-ctl.1")"
assert_not_contains "man page has no fullscreen var" "FULLSCREEN" "$(cat "$ROOT/docs/fzf-complete.7")"

mk=$(cat "$ROOT/Makefile")
assert_contains "makefile book-open target" "book-open:" "$mk"
assert_contains "makefile installs man7" "share/man/man7" "$mk"
assert_contains "makefile installs man1" "share/man/man1" "$mk"
assert_contains "makefile fzf min version" "FZF_MIN" "$mk"
assert_contains "makefile install requires check" "install: _check_files check" "$mk"
assert_contains "filter sets in find" "FZF_COMPLETE_FILTER_SET_" "$core"
assert_contains "source support in core" "FZF_COMPLETE_SOURCE" "$core"
assert_contains "gitignore negation in core" "neg+=('!'" "$core"
assert_contains "presets list includes S=11" "S=11" "$(cat "$ROOT/scripts/fcb-ctl")"

# fcb-ctl mdbook with a fake opener and the built book
tmpbin=$(mktemp -d); opened=$WORKDIR/opened
printf '#!/usr/bin/env bash\necho "$1" > %q\n' "$opened" > "$tmpbin/xdg-open"
chmod +x "$tmpbin/xdg-open"
if [[ -f $ROOT/docs/book/index.html ]]; then
  mkdir -p "$tmpbin/mdbook"
  PATH="$tmpbin:$PATH" bash "$ROOT/scripts/fcb-ctl" mdbook
  assert_eq "fcb-ctl mdbook opens index" "$ROOT/docs/book/index.html" "$(cat "$opened")"
else
  echo "  SKIP  docs/book not built (run make book)"
fi
rm -rf "$tmpbin"

echo "$PASS $FAIL"
