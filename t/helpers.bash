# Shared test helpers — sourced by each test and by the runner.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/fzf-complete.bash"

PASS=0
FAIL=0

assert_eq() {
  local name=$1 expected=$2 actual=$3
  if [[ $expected == "$actual" ]]; then
    echo "  PASS  $name"
    PASS=$((PASS + 1))
  else
    echo "  FAIL  $name"
    echo "        expected: [$expected]"
    echo "        actual:   [$actual]"
    FAIL=$((FAIL + 1))
  fi
}

assert_contains() {
  local name=$1 needle=$2 haystack=$3
  if [[ $haystack == *"$needle"* ]]; then
    echo "  PASS  $name"
    PASS=$((PASS + 1))
  else
    echo "  FAIL  $name (missing '$needle')"
    FAIL=$((FAIL + 1))
  fi
}

assert_not_contains() {
  local name=$1 needle=$2 haystack=$3
  if [[ $haystack != *"$needle"* ]]; then
    echo "  PASS  $name"
    PASS=$((PASS + 1))
  else
    echo "  FAIL  $name (unexpected '$needle')"
    FAIL=$((FAIL + 1))
  fi
}

# Fresh environment for each test file
_test_setup() {
  export HOME
  HOME=$(mktemp -d)
  export FZF_COMPLETE_CONFIG=/dev/null
  local v
  for v in HEIGHT LAYOUT BORDER TMUX TMUX_OPTS SHOW_HIDDEN COLOR DIRS_FIRST \
           SHOW_SIZE FILTER PREVIEW PREVIEW_FILE PREVIEW_DIR PREVIEW_BINARY \
           BIND_TOGGLE_HIDDEN BIND_SELECT_ALL BIND_DESELECT_ALL BIND_DESCEND BIND_ASCEND HELP NAVIGATION SOURCE; do
    unset "FZF_COMPLETE_$v" 2>/dev/null || true
  done
  # shellcheck source=/dev/null
  source "$SCRIPT"
  WORKDIR=$(mktemp -d)
  cd "$WORKDIR"
}

_test_teardown() {
  rm -rf -- "${HOME:-}" "${WORKDIR:-}" 2>/dev/null || true
}
