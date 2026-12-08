#!/usr/bin/env bash
set -euo pipefail
DIR=$(cd "$(dirname "$0")" && pwd)
total_pass=0
total_fail=0

shopt -s nullglob
for test in "$DIR"/[0-9]*.bash; do
  name=$(basename "$test")
  echo "---- $name ----"
  # Each test prints "PASS FAIL" as last line of numeric counts via echo "$PASS $FAIL"
  # Capture full output; parse last line for counts.
  out=$(bash "$test" 2>&1) || true
  printf '%s\n' "$out"
  # Sum PASS/FAIL lines
  p=$(printf '%s\n' "$out" | grep -c '  PASS  ' || true)
  f=$(printf '%s\n' "$out" | grep -c '  FAIL  ' || true)
  total_pass=$((total_pass + p))
  total_fail=$((total_fail + f))
  echo
done

echo "=============================="
echo "TOTAL: $total_pass passed, $total_fail failed"
[[ $total_fail -eq 0 ]]
