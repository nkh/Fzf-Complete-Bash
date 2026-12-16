#!/usr/bin/env bash
# Regression test for the navigation guard:
# when navigation mode is off (NAV=0), pressing left/right must produce the
# "ignore" action (fzf does nothing at all) — NOT a reload chain with
# clear-query+first that wipes the query and jumps the cursor to row 1.
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo "== navigation guard: NAV=0 -> left/right print 'ignore' =="

# Fixture directory with a subdirectory
mkdir -p sub
: > sub/nested.txt
: > plain_file
SUBDIR=$(cd sub && pwd -P)

# Rebuild the reload script the same way the widget does. The heredoc below
# must stay in sync with the descend/ascend cases in fzf_complete.bash; the
# assertions catch both regressions in the action logic and in the generated
# script (e.g. quoting of $0 / $TMP).
TMP=$(mktemp -d)
ENTRIES="$TMP/entries"
STATE="$TMP/state"
RELOAD_SH="$TMP/reload.sh"
initial_scan=0
subdirs_depth=5
initial_maxdepth=1
nav_root=$(pwd -P)

cat > "$RELOAD_SH" << RELOAD
#!/usr/bin/env bash
set +e
TMP="$TMP"
ENTRIES="\$TMP/entries"
STATE="\$TMP/state"
ACTION="\${1:-}"
ARG="\${2:-}"

SHOW_SIZE="0"
COLOR="1"
DIRS_FIRST="0"
SOURCE=''
FILTER=''
SUBDIRS_DEPTH="$subdirs_depth"
DEFAULT_MAXDEPTH="1"

ROOT="."
HIDDEN="1"
SCAN_SUBDIRS="$initial_scan"
MAXDEPTH="$initial_maxdepth"
NAV="${FZF_COMPLETE_NAVIGATION:-0}"
[[ -f \$STATE ]] && . "\$STATE"

case "\$ACTION" in
  list) ;;
  descend)
    if [[ -f \$TMP/sel ]]; then
      ARG=\$(cat "\$TMP/sel")
    fi
    ARG=\${ARG%/}
    if [[ \$NAV == 1 ]]; then
      if [[ -n \$ARG && -d \$ARG ]]; then
        ROOT=\$(cd -- "\$ARG" 2>/dev/null && pwd -P || printf '%s' "\$ARG")
      fi
      printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \\
        "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" > "\$STATE"
      printf 'reload(%q list)+clear-query+first\n' "\$0"
    else
      printf 'ignore\n'
    fi
    exit 0
    ;;
  ascend)
    if [[ \$NAV == 1 ]]; then
      if [[ \$ROOT == . ]]; then
        ROOT=\$(pwd -P)/..
      else
        ROOT=\$(dirname -- "\$ROOT")
      fi
      ROOT=\$(cd -- "\$ROOT" 2>/dev/null && pwd -P || echo "\$ROOT")
      [[ -z \$ROOT ]] && ROOT=/
      printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \\
        "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" > "\$STATE"
      printf 'reload(%q list)+clear-query+first\n' "\$0"
    else
      printf 'ignore\n'
    fi
    exit 0
    ;;
esac

ROOT=\$(cd -- "\$ROOT" 2>/dev/null && pwd -P || printf '%s' "\$ROOT")
printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \\
  "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" > "\$STATE"
RELOAD
chmod +x "$RELOAD_SH"

# State: navigation off, listing root = fixture dir
printf 'ROOT=%q\nHIDDEN=1\nSCAN_SUBDIRS=0\nMAXDEPTH=1\nSHOW_SIZE=0\nNAV=0\n' \
    "$nav_root" > "$STATE"

# --- NAV off ---
out=$(bash "$RELOAD_SH" descend)
assert_eq "descend NAV=0 prints ignore" "ignore" "$out"
out=$(bash "$RELOAD_SH" ascend)
assert_eq "ascend NAV=0 prints ignore" "ignore" "$out"

# State must be untouched by an ignored keypress
new_root=$(grep '^ROOT=' "$STATE")
assert_eq "descend NAV=0 keeps ROOT" "ROOT=$(printf '%q' "$nav_root")" "$new_root"

# --- NAV on: descend on a directory ---
printf 'ROOT=%q\nHIDDEN=1\nSCAN_SUBDIRS=0\nMAXDEPTH=1\nSHOW_SIZE=0\nNAV=1\n' \
    "$nav_root" > "$STATE"
printf '%s' "$SUBDIR" > "$TMP/sel"
out=$(bash "$RELOAD_SH" descend)
assert_contains "descend NAV=1 emits reload chain" "reload(" "$out"
assert_contains "descend NAV=1 clears query" "clear-query" "$out"
assert_contains "descend NAV=1 moves to first" "first" "$out"
# state updated to the subdirectory
new_root=$(grep '^ROOT=' "$STATE")
assert_eq "descend NAV=1 sets ROOT to subdir" "ROOT=$(printf '%q' "$SUBDIR")" "$new_root"

# --- NAV on: descend on a plain file re-lists current root (classic behavior) ---
printf 'ROOT=%q\nHIDDEN=1\nSCAN_SUBDIRS=0\nMAXDEPTH=1\nSHOW_SIZE=0\nNAV=1\n' \
    "$nav_root" > "$STATE"
printf '%s' "$PWD/plain_file" > "$TMP/sel"
out=$(bash "$RELOAD_SH" descend)
assert_contains "descend NAV=1 on file still reloads" "reload(" "$out"
new_root=$(grep '^ROOT=' "$STATE")
assert_eq "descend NAV=1 on file keeps ROOT" "ROOT=$(printf '%q' "$nav_root")" "$new_root"

# --- NAV on: ascend goes to parent ---
parent=$(dirname -- "$nav_root")
printf 'ROOT=%q\nHIDDEN=1\nSCAN_SUBDIRS=0\nMAXDEPTH=1\nSHOW_SIZE=0\nNAV=1\n' \
    "$nav_root" > "$STATE"
out=$(bash "$RELOAD_SH" ascend)
assert_contains "ascend NAV=1 emits reload chain" "reload(" "$out"
new_root=$(grep '^ROOT=' "$STATE")
assert_eq "ascend NAV=1 sets ROOT to parent" "ROOT=$(printf '%q' "$parent")" "$new_root"

rm -rf -- "$TMP"
echo "$PASS $FAIL"
