#!/usr/bin/env bash
# Static checks for the version 3.0 architecture.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

core=$(cat "$SCRIPT")
core_api=$(cat "$SCRIPT" "$ROOT/scripts/lib/fcb-fzf-options.bash")
conf=$(cat "$ROOT/fcb-complete.conf")

echo "== core size =="
lines=$(wc -l < "$SCRIPT")
if (( lines < 400 )); then echo "  PASS  core is $lines lines (< 400)"; PASS=$((PASS + 1))
else echo "  FAIL  core is $lines lines"; FAIL=$((FAIL + 1)); fi

echo "== core knows only hooks and context =="
for sym in FCB_SOURCE FCB_FILTER FCB_RESULT FCB_BINDINGS \
           FCB_PREVIEW_COMMAND FCB_INFO_COMMAND FCB_SESSION_DIR FCB_BIN FCB_MODE \
           FCB_LINE FCB_POINT FCB_WORD FCB_CWD '--accept-nth=2' '--with-nth=1' '--nth=1'; do
    assert_contains "core has $sym" "$sym" "$core_api"
done
for sym in 'find ' lscolors 'fcb-fs-state' 'fcb-pick' 'fcb-bookmarks' 'fcb-reload' 'fcb-list' \
           '_fc_scan' '_fc_insert' '_fc_render' '_fc_lens' 'accept-nth=4' \
           'FCB_KIND_FILTER' 'FCB_SHOW_HIDDEN' 'FCB_DIRS_FIRST' \
           'FCB_COLOR' 'FCB_FIND_TYPE' 'FCB_SHOW_SIZE' \
           'FCB_BOOKMARKS' 'FCB_SCAN_SUBDIRS' 'FCB_IGNORE_JUNK' \
           'FCB_JUNK' 'FCB_GITIGNORE' 'FCB_FILTER_SETS' \
           'FCB_INSERT_FULL_PATH' 'FCB_PATH_' 'FCB_PREVIEW_FILE' \
           'FCB_NAVIGATION' 'FCB_BIND_TOGGLE_HIDDEN' 'FCB_-' 'FCB_:-'; do
    assert_not_contains "core has no $sym" "$sym" "$core"
done
assert_eq "core has no awk formatting" "0" "$(grep -c 'awk ' "$SCRIPT" || true)"
assert_not_contains "no fzf version probe" "fzf --version" "$core"
assert_eq "core names no plugin config" "0" "$(grep -c 'FCB_BIN/fs/' "$SCRIPT" || true)"
assert_not_contains "core contains no syntax check" "bash -n" "$core"
assert_not_contains "core has no bash -c hook wrapper" 'bash -c' "$core"
filter_body=$(cat "$ROOT/plugins/fs/fcb-filter-fs")
assert_not_contains "filter has no colored temp file" 'colored.$$' "$filter_body"
assert_not_contains "filter has no mktemp" 'mktemp' "$filter_body"
assert_not_contains "filter has no shell loop" 'while ' "$filter_body"
assert_not_contains "filter has no coproc" 'coproc' "$filter_body"
assert_not_contains "filter has no awk colour fallback" 'ENVIRON\["LS_COLORS"\]' "$filter_body"
assert_not_contains "filter uses no date process" 'date +%s' "$filter_body"
source_body=$(cat "$ROOT/plugins/fs/fcb-source-fs")
assert_not_contains "source has no source temp file" 'source.out.$$' "$source_body"
assert_not_contains "core contains no quote check" "quote it" "$core"
# default hook paths are the only default-plugin reference; check no git plugin in core
assert_not_contains "core has no git plugin" 'git/' "$core"

echo "== helpers are standalone =="
for f in "$ROOT"/plugins/fs/* "$ROOT"/plugins/git/fcb-* "$ROOT"/plugins/fd/fcb-* "$ROOT"/plugins/rg/fcb-* "$ROOT"/scripts/lib/fcb-common.bash; do
    [[ -f $f ]] || continue
    body=$(cat "$f")
    assert_not_contains "$(basename "$f") no _fc_ call" "_fc_" "$body"
    assert_not_contains "$(basename "$f") no core sourcing" "fcb-complete.bash" "$body"
done
common=$(cat "$ROOT/scripts/lib/fcb-common.bash")
assert_not_contains "common lib has no core variables" "FCB_SESSION_DIR" "$common"
assert_not_contains "common lib reads no config" "FCB_CONFIG" "$common"
assert_not_contains "common lib reads no state files" "fs/state" "$common"
assert_eq "no shellcheck source directives" "0" \
    "$(grep -rlE 'shellcheck[[:space:]]+source=/dev/null' "$SCRIPT" "$ROOT/fcb-complete.conf" "$ROOT/scripts" "$ROOT/t" | wc -l | tr -d ' ')"
assert_eq "no plugin option fallback defaults in scripts" "0" \
    "$(grep -rn 'FCB_[A-Za-z0-9_]*:-' "$ROOT/plugins/fs" "$ROOT/plugins/git" "$ROOT/scripts/lib" | grep -v -E 'FCB_(ROOT|PREFIX|CWD|BIN|FS_DIR):-' | wc -l | tr -d ' ')"
assert_eq "core uses vars without fallback" "0" \
    "$(grep -c 'FCB_[A-Za-z0-9_]*:-' "$SCRIPT" || true)"

echo "== files present =="
for h in fcb-fs.conf fcb-fs-defaults.bash README.md fcb-source-fs fcb-filter-fs fcb-result-fs fcb-bindings-fs fcb-list fcb-fs-state fcb-reload fcb-pick fcb-bookmarks fcb-history fcb-preview fcb-info fcb-cursor fcb-keys fcb-source-picker; do
    [[ -f $ROOT/plugins/fs/$h ]] && { echo "  PASS  default/$h present"; PASS=$((PASS + 1)); }
    [[ -f $ROOT/plugins/fs/$h ]] || { echo "  FAIL  default/$h missing"; FAIL=$((FAIL + 1)); }
done
for h in fcb-git.conf fcb-git-defaults.bash fcb-git-source fcb-git-filter fcb-git-bindings fcb-git-state README.md; do
    [[ -f $ROOT/plugins/git/$h ]] && { echo "  PASS  git/$h present"; PASS=$((PASS + 1)); }
    [[ -f $ROOT/plugins/git/$h ]] || { echo "  FAIL  git/$h missing"; FAIL=$((FAIL + 1)); }
done
[[ ! -e $ROOT/plugins/git-status ]] && { echo "  PASS  separate git-status plugin removed"; PASS=$((PASS + 1)); }
[[ -x $ROOT/plugins/git/fcb-git-source && -x $ROOT/plugins/git/fcb-git-filter && -x $ROOT/plugins/git/fcb-git-bindings && -x $ROOT/plugins/git/fcb-git-state ]] && { echo "  PASS  git helpers executable"; PASS=$((PASS + 1)); }
[[ -x $ROOT/scripts/fcb-plugins ]] && { echo "  PASS  plugin helper executable"; PASS=$((PASS + 1)); }
[[ -x $ROOT/scripts/fcb-gitignore ]] && { echo "  PASS  gitignore helper executable"; PASS=$((PASS + 1)); }
[[ -s $ROOT/docs/src/try-it.md ]] && { echo "  PASS  docs/src/try-it.md present"; PASS=$((PASS + 1)); }
summary=$(cat "$ROOT/docs/src/SUMMARY.md")
assert_contains "summary lists try it page" "try-it.md" "$summary"
assert_contains "summary lists introduction first" "- [Introduction](introduction.md)" "$summary"
for h in fcb-fd.conf fcb-fd-defaults.bash fcb-fd-source fcb-fd-filter README.md; do
    [[ -f $ROOT/plugins/fd/$h ]] && { echo "  PASS  fd/$h present"; PASS=$((PASS + 1)); }
    [[ -f $ROOT/plugins/fd/$h ]] || { echo "  FAIL  fd/$h missing"; FAIL=$((FAIL + 1)); }
done
for h in fcb-rg.conf fcb-rg-defaults.bash fcb-rg-source fcb-rg-filter fcb-rg-query fcb-rg-result fcb-rg-bindings fcb-rg-preview fcb-rg-info fcb-rg-state fcb-rg-pattern fcb-rg-jump fcb-rg fcb-rg-completion.bash fcb-help README.md; do
    [[ -f $ROOT/plugins/rg/$h ]] && { echo "  PASS  rg/$h present"; PASS=$((PASS + 1)); }
    [[ -f $ROOT/plugins/rg/$h ]] || { echo "  FAIL  rg/$h missing"; FAIL=$((FAIL + 1)); }
done
[[ -x $ROOT/scripts/fcb && -x $ROOT/scripts/fcb-ctl && -r $ROOT/scripts/fcb-ctl-completion.bash ]] && { echo "  PASS  fcb, fcb-ctl, and completion present"; PASS=$((PASS + 1)); }
for p in default reset size-and-dirs preview navigation git exclude-junk hide-hidden files-only dirs-only depth-3 subdirs full-height all; do
    [[ -f $ROOT/presets/$p ]] && { echo "  PASS  preset $p present"; PASS=$((PASS + 1)); }
    [[ -f $ROOT/presets/$p ]] || { echo "  FAIL  preset $p missing"; FAIL=$((FAIL + 1)); }
done
[[ ! -e $ROOT/scripts/fcb-sel-sync ]] && { echo "  PASS  fcb-sel-sync deleted"; PASS=$((PASS + 1)); }
[[ ! -e $ROOT/scripts/fcb-reload ]] && { echo "  PASS  old helper location gone"; PASS=$((PASS + 1)); }

generated_bindings=$("$ROOT/scripts/fcb-bindings-doc" | diff -u "$ROOT/BINDINGS.md" - 2>/dev/null || true)
if [[ -z $generated_bindings ]]; then
    echo "  PASS  BINDINGS.md matches generator"
    PASS=$((PASS + 1))
else
    echo "  FAIL  BINDINGS.md is out of date (run make bindings)"
    FAIL=$((FAIL + 1))
fi

echo "== docs and man pages =="
for pg in architecture.md plugins.md helpers.md pipeline.md bindings.md configuration.md cursor-memory.md leader-keys.md source-switching.md overview.md; do
    [[ -s $ROOT/docs/src/$pg ]] && { echo "  PASS  docs/src/$pg present"; PASS=$((PASS + 1)); }
    [[ -s $ROOT/docs/src/$pg ]] || { echo "  FAIL  docs/src/$pg missing"; FAIL=$((FAIL + 1)); }
done
summary=$(cat "$ROOT/docs/src/SUMMARY.md")
assert_contains "summary lists introduction first" "- [Introduction](introduction.md)" "$summary"
assert_contains "summary lists overview second" "- [Overview](overview.md)" "$summary"
assert_contains "summary lists architecture" "architecture.md" "$summary"
assert_contains "summary lists plugins" "plugins.md" "$summary"
overview=$(cat "$ROOT/docs/src/overview.md")
assert_contains "overview covers preset commands" "fcb-ctl preset" "$overview"
assert_contains "overview covers plugins" "FCB_GIT_SHOW_STATUS" "$overview"
plugins=$(cat "$ROOT/docs/src/plugins.md")
assert_contains "plugins doc has git source example" "fcb-git-source" "$plugins"
assert_contains "plugins doc has git bindings example" "fcb-git-bindings" "$plugins"
assert_contains "plugins doc names git entry config" "fcb-git.conf" "$plugins"
assert_contains "plugins doc names fs entry config" "fcb-fs.conf" "$plugins"
assert_contains "plugins doc covers filesystem plugin" "Filesystem plugin" "$plugins"
assert_contains "plugins doc covers git plugin" "Git plugin" "$plugins"
assert_contains "plugins doc covers git status option" "FCB_GIT_SHOW_STATUS" "$plugins"
assert_contains "summary lists cursor memory" "cursor-memory.md" "$summary"
assert_contains "summary lists leader keys" "leader-keys.md" "$summary"
assert_contains "summary lists source switching" "source-switching.md" "$summary"
assert_contains "plugins doc has config lines" "FCB_SOURCE" "$plugins"
intro=$(cat "$ROOT/docs/src/introduction.md")
assert_contains "introduction has screenshot" "screenshot-preview.png" "$intro"
[[ -s $ROOT/docs/src/screenshot-preview.png ]] && { echo "  PASS  intro screenshot present"; PASS=$((PASS + 1)); }
[[ -s $ROOT/docs/src/screenshot-preview.png ]] || { echo "  FAIL  intro screenshot missing"; FAIL=$((FAIL + 1)); }
for man in docs/fzf-complete.7 docs/fcb.1 docs/fcb-ctl.1; do
    [[ -s $ROOT/$man ]] && { echo "  PASS  $man present"; PASS=$((PASS + 1)); }
    [[ -s $ROOT/$man ]] || { echo "  FAIL  $man missing"; FAIL=$((FAIL + 1)); }
done

echo "== makefile =="
mk=$(cat "$ROOT/Makefile")
assert_contains "makefile installs man7" "share/man/man7" "$mk"
assert_contains "makefile installs man1" "share/man/man1" "$mk"
assert_contains "makefile fzf min version" "FZF_MIN" "$mk"
assert_contains "makefile install requires check" "install: _check_files check" "$mk"
assert_contains "makefile installs fs plugin" "plugins/fs" "$mk"
assert_contains "makefile installs git plugin" "plugins/git" "$mk"
assert_contains "makefile installs fd plugin" "plugins/fd" "$mk"
assert_contains "makefile installs rg plugin" "plugins/rg" "$mk"
assert_contains "makefile installs plugin switch helper" "scripts/fcb-plugins" "$mk"
assert_contains "makefile installs gitignore helper" "scripts/fcb-gitignore" "$mk"
assert_contains "makefile installs common lib" "scripts/lib" "$mk"
assert_contains "makefile installs fcb-ctl completion" "fcb-ctl-completion" "$mk"
assert_contains "makefile installs presets" "presets" "$mk"
assert_not_contains "makefile no old helper list" "fcb-sel-sync" "$mk"
assert_not_contains "makefile no old example" "examples/git-source" "$mk"

# No old FZF_COMPLETE_ prefix remains in the repository.
old_prefix=$(grep -rl 'FZF_COMPLETE_' "$ROOT" --exclude-dir=.git --exclude-dir=book --exclude=08-requirements.bash 2>/dev/null | wc -l | tr -d ' ' || true)
assert_eq "no FZF_COMPLETE_ prefix in repo" "0" "$old_prefix"

# fcb-ctl mdbook with a fake opener and the built book
tmpbin=$(mktemp -d); opened=$WORKDIR/opened
printf '#!/usr/bin/env bash\necho "$1" > %q\n' "$opened" > "$tmpbin/xdg-open"
chmod +x "$tmpbin/xdg-open"
if [[ -f $ROOT/docs/book/index.html ]]; then
    PATH="$tmpbin:$PATH" bash "$ROOT/scripts/fcb-ctl" mdbook
    assert_eq "fcb-ctl mdbook opens index" "$ROOT/docs/book/index.html" "$(cat "$opened")"
else
    echo "  SKIP  docs/book not built (run make book)"
fi
rm -rf "$tmpbin"

echo "$PASS $FAIL"
