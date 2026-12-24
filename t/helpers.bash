# Shared test helpers — sourced by each test.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/fcb-complete.bash"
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
  local v cfg="$ROOT/fcb-complete.conf"
  for v in ${!FCB_@}; do unset "$v" 2>/dev/null || true; done
  export FCB_CONFIG="$cfg"
  source "$SCRIPT"
  # Helpers invoked directly by tests read the loaded config from the environment.
  for v in ${!FCB_@}; do export "$v"; done
  WORKDIR=$(mktemp -d)
  cd "$WORKDIR"
  export FCB_BIN="$ROOT/scripts"
}

_test_teardown() {
  rm -rf -- "${HOME:-}" "${WORKDIR:-}" "${FCB_SESSION_DIR:-}" 2>/dev/null || true
}

# Run the default source and filter for a typed word. Extra VAR=VALUE args before --.
# Prints the temp dir path; output is in $tmp/out, state can be created later.
scan() {
  local -a envs=()
  while (( $# )) && [[ $1 != -- ]]; do envs+=("$1"); shift; done
  [[ ${1:-} == -- ]] && shift
  local word=${1:-} tmp
  tmp=$(mktemp -d)
  env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD="$word" FCB_MODE=widget FCB_BIN="$ROOT/scripts" \
      "${envs[@]}" bash -c '
        bash -c "$FCB_BIN/../plugins/fs/fcb-source-fs" | bash -c "$FCB_BIN/../plugins/fs/fcb-filter-fs"
      ' > "$tmp/out" 2>/dev/null
  printf '%s' "$tmp"
}

# Run only the default source for a typed word. Output is in $tmp/out.
source_records() {
  local word=${1:-} tmp; shift || true
  tmp=$(mktemp -d)
  env FCB_SESSION_DIR="$tmp" FCB_CWD="$WORKDIR" FCB_WORD="$word" FCB_MODE=widget FCB_BIN="$ROOT/scripts" "$@" \
      bash -c 'bash -c "$FCB_BIN/../plugins/fs/fcb-source-fs"' > "$tmp/out" 2>/dev/null
  printf '%s' "$tmp"
}

# Extract field 2 (return path) from a record file, relative to WORKDIR.
paths() { cut -f2 "$1/out" | sed "s|^$WORKDIR/||" | sort; }
