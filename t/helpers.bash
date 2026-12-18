# Shared test helpers — sourced by each test.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/fzf-complete.bash"
PASS=0
FAIL=0

assert_eq() {
  local name=$1 expected=$2 actual=$3
  if [[ $expected == "$actual" ]]; then echo "  PASS  $name"; PASS=$((PASS + 1))
  else echo "  FAIL  $name"; echo "        expected: [$expected]"; echo "        actual:   [$actual]"; FAIL=$((FAIL + 1)); fi
}
assert_contains() {
  local name=$1 needle=$2 haystack=$3
  if [[ $haystack == *"$needle"* ]]; then echo "  PASS  $name"; PASS=$((PASS + 1))
  else echo "  FAIL  $name (missing '$needle')"; FAIL=$((FAIL + 1)); fi
}
assert_not_contains() {
  local name=$1 needle=$2 haystack=$3
  if [[ $haystack != *"$needle"* ]]; then echo "  PASS  $name"; PASS=$((PASS + 1))
  else echo "  FAIL  $name (unexpected '$needle')"; FAIL=$((FAIL + 1)); fi
}

_test_setup() {
  export HOME
  HOME=$(mktemp -d)
  export FZF_COMPLETE_CONFIG=/dev/null
  local v
  for v in ${!FZF_COMPLETE_@}; do unset "$v" 2>/dev/null || true; done
  # shellcheck source=/dev/null
  source "$SCRIPT"
  WORKDIR=$(mktemp -d)
  cd "$WORKDIR"
}

_test_teardown() {
  rm -rf -- "${HOME:-}" "${WORKDIR:-}" "${FZF_COMPLETE_TMP:-}" 2>/dev/null || true
}

# Run one listing with the shared builder; prints entries file path.
# Usage: scan [VAR=VALUE ...] -- prefix
scan() {
  local -a envs=()
  while (( $# )) && [[ $1 != -- ]]; do envs+=("$1"); shift; done
  [[ ${1:-} == -- ]] && shift
  local prefix=${1:-} tmp
  unset SETS
  tmp=$(mktemp -d)
  local -a vars=(ROOT="$WORKDIR" PREFIX="$prefix" HIDDEN=1 SCAN=0 DEPTH=1 KIND=all SHOW_SIZE=0 NAV=0 "${envs[@]}")
  FZF_COMPLETE_TMP=$tmp
  local kv
  for kv in "${vars[@]}"; do printf -v "${kv%%=*}" '%s' "${kv#*=}"; done
  _fc_save_state
  _fc_scan > "$tmp/display"
  printf '%s' "$tmp"
}
