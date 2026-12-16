#!/usr/bin/env bash
source "$(dirname "$0")/helpers.bash"
_test_setup
trap _test_teardown EXIT

echo "== expand =="
assert_eq "tilde" "$HOME/docs" "$(_fzf_complete_expand '~/docs')"
export NDO="$WORKDIR/sub"
mkdir -p "$WORKDIR/sub"
assert_eq "var" "$WORKDIR/sub/*.md" "$(_fzf_complete_expand "\$NDO/*.md")"
assert_eq "reject cmdsubst" '$(whoami)/x' "$(_fzf_complete_expand '$(whoami)/x')"

echo "$PASS $FAIL"
