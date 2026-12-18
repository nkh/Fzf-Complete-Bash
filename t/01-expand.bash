#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo "== expand =="
assert_eq "tilde" "$HOME/docs" "$(_fc_expand '~/docs')"
export NDO="$WORKDIR/sub"
mkdir -p "$WORKDIR/sub"
assert_eq "var" "$WORKDIR/sub/*.md" "$(_fc_expand '$NDO/*.md')"
assert_eq "reject cmdsubst" '$(whoami)/x' "$(_fc_expand '$(whoami)/x')"
assert_eq "reject backtick" '`id`/x' "$(_fc_expand '`id`/x')"
assert_eq "literal dollar kept" 'a$b/c' "$(_fc_expand 'a$b/c')"

echo "$PASS $FAIL"
