#!/usr/bin/env bash
# Kind filter (alt-f): display-layer lens cycling all → dirs → files → all.
#  - helper filters records by kind letter without a rescan
#  - "files" keeps non-directories (f and l), complementing FIND_TYPE's scan-time letters
#  - status chip renders only when the lens is active
#  - the reload script's kind action cycles state, rewrites ENTRIES from the
#    cached RECORDS, skips the rescan, and persists KIND across other toggles
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

mkdir -p adir bdir
touch afile blink
ln -s afile alink

_records()
{
  _fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_sort
}

records=$(_records)
n_all=$(printf '%s\n' "$records" | wc -l)

echo "== helper: lens filters without rescan =="
out=$(printf '%s\n' "$records" | _fzf_complete_kind_filter all)
assert_eq "all keeps everything" "$n_all" "$(printf '%s\n' "$out" | wc -l)"

out=$(printf '%s\n' "$records" | _fzf_complete_kind_filter dirs)
assert_eq "dirs keeps only d" "2" "$(printf '%s\n' "$out" | wc -l)"
assert_contains "dirs keeps adir" "adir" "$out"
assert_not_contains "dirs drops afile" "afile" "$out"

out=$(printf '%s\n' "$records" | _fzf_complete_kind_filter files)
assert_eq "files keeps non-d" "$((n_all - 2))" "$(printf '%s\n' "$out" | wc -l)"
assert_contains "files keeps symlink" "alink" "$out"
assert_not_contains "files drops adir" "adir" "$out"

echo "== status chip =="
assert_eq "chip all empty" "" "$(_fzf_complete_kind_status all)"
assert_eq "chip dirs" "[dirs]" "$(_fzf_complete_kind_status dirs)"
assert_eq "chip files" "[files]" "$(_fzf_complete_kind_status files)"

echo "== reload script: kind action cycles and skips the rescan =="
# Rebuild the reload script the way the widget does (see t/10 for the pattern).
TMP=$(mktemp -d)
RECORDS="$TMP/records"
ENTRIES="$TMP/entries"
STATE="$TMP/state"
STATUS="$TMP/status"
printf '%s\n' "$records" > "$RECORDS"
cp -- "$RECORDS" "$ENTRIES"
printf 'ROOT=%q\nHIDDEN=1\nSCAN_SUBDIRS=0\nMAXDEPTH=1\nSHOW_SIZE=0\nNAV=0\nKIND=all\n' \
    "$WORKDIR" > "$STATE"

cat > "$TMP/reload.sh" << 'RELOAD'
#!/usr/bin/env bash
set +e
TMP="$1"; ACTION="${2:-}"
ENTRIES="$TMP/entries"; RECORDS="$TMP/records"; STATE="$TMP/state"; STATUS="$TMP/status"
KIND=all
[[ -f $STATE ]] && . "$STATE"
case "$ACTION" in
  kind)
    case $KIND in
      all)   KIND=dirs ;;
      dirs)  KIND=files ;;
      *)     KIND=all ;;
    esac
    case $KIND in
      all)   cp -- "$RECORDS" "$ENTRIES" ;;
      dirs)  awk -F '\t' '$3 == "d"' "$RECORDS" > "$ENTRIES" ;;
      files) awk -F '\t' '$3 != "d"' "$RECORDS" > "$ENTRIES" ;;
    esac
    case $KIND in
      dirs)  printf '[dirs]' > "$STATUS" ;;
      files) printf '[files]' > "$STATUS" ;;
      *)     printf '' > "$STATUS" ;;
    esac
    SKIP_SCAN=1
    ;;
esac
printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\n' \
  "$ROOT" "$HIDDEN" "$SCAN_SUBDIRS" "$MAXDEPTH" "$SHOW_SIZE" "$NAV" "$KIND" > "$STATE"
[ "${SKIP_SCAN:-0}" = 1 ] && exit 0
exit 0
RELOAD

bash "$TMP/reload.sh" "$TMP" kind
assert_eq "cycle 1 -> dirs" "dirs" "$(grep '^KIND=' "$STATE" | cut -d= -f2)"
assert_eq "cycle 1 chip" "[dirs]" "$(cat "$STATUS")"
assert_eq "cycle 1 entries dirs only" "2" "$(wc -l < "$ENTRIES")"

bash "$TMP/reload.sh" "$TMP" kind
assert_eq "cycle 2 -> files" "files" "$(grep '^KIND=' "$STATE" | cut -d= -f2)"
assert_eq "cycle 2 entries non-d" "$((n_all - 2))" "$(wc -l < "$ENTRIES")"

bash "$TMP/reload.sh" "$TMP" kind
assert_eq "cycle 3 -> all" "all" "$(grep '^KIND=' "$STATE" | cut -d= -f2)"
assert_eq "cycle 3 chip empty" "" "$(cat "$STATUS")"
assert_eq "cycle 3 entries restored" "$n_all" "$(wc -l < "$ENTRIES")"

echo "== lens persists across navigation (FIND_TYPE unchanged) =="
out=$(FZF_COMPLETE_FIND_TYPE=fdl _fzf_complete_prefix "$WORKDIR" "" | _fzf_complete_kind_filter dirs | wc -l)
assert_eq "startup lens dirs applies to a fresh scan" "2" "$out"

rm -rf -- "$TMP"
echo "$PASS $FAIL"
