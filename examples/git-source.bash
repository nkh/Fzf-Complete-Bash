#!/usr/bin/env bash
# Fast git-tracked file source for fzf-complete.
#
# Enable with (config or environment):
#
#   FZF_COMPLETE_SOURCE="bash /path/to/examples/git-source.bash"
#
# When FZF_COMPLETE_SOURCE is set, filesystem find/glob is NOT used.
# This command alone supplies candidates.
#
# Required output format (one record per line):
#   mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
#   kind = d | f | l
#
set -euo pipefail

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# -c cached (tracked), -o others untracked but not ignored, -z NUL-separated
# Exclude directories that git does not list as files.
# Use one find pass over the listed paths for mtime/size (batch).
mapfile -d '' -t files < <(git ls-files -z --cached 2>/dev/null)
(( ${#files[@]} == 0 )) && exit 0

printf '%s\0' "${files[@]}" |
  find -files0-from - -maxdepth 0 \
    \( -type f -o -type d -o -type l \) \
    -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
  awk -F '\t' '{ print int($1) "\t" $2 "\t" $3 "\t" $4 }'
