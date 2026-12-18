# Dynamic content filter with rg

## Separate script

Add a separate script, for example `scripts/fcb-rg`, with value on its own. It runs `rg`, shows matching lines in fzf with a preview, and prints the selected file path or paths to stdout. It can be used standalone.

## Contract

- Input: optional directory and optional `rg` pattern or arguments.
- Output: one selected path per line on stdout.
- Exit status: 0 on selection, 130 on cancel.
- Preview: show the file around the matching line, for example with `bat --highlight-line N` or `sed -n`.
- Display: show matching lines, not only file names. Keep the path in a separate field or parse it safely. Do not split `path:line:text` with a naive `cut`, because paths can contain `:`.
- Multi-select: support `--multi` if the caller wants several files. This is an option. The integration can use the first path or mark all paths in the current directory.

Use `rg --json` or `rg --null` to get the path and line number without splitting on `:`. `rg --json` gives structured match events with the path and line number.

## Integration with fzf-complete

Add a generic path-filter hook, for example `FZF_COMPLETE_PATH_FILTER` and `FZF_COMPLETE_BIND_PATH_FILTER`. The default command is `fcb-rg`; users can set any script that follows the same stdout contract.

Flow:

1. The user presses the binding inside fzf-complete.
2. fzf runs the path filter with `execute(...)` so the nested fzf gets the terminal. Redirect stdout to `$FZF_COMPLETE_TMP/pathsel`.
3. A `transform` helper reads `pathsel`. It sets `ROOT` to the directory of the selected path, sets the target path for cursor restore, saves state, and prints `reload(...)+clear-query`.
4. The `load` event moves the cursor to the selected file in the new list.
5. The user presses Enter to accept the file, or chooses another entry.

This reuses the cursor memory from [01-cursor-memory.md](01-cursor-memory.md). The selected file becomes the target path, so it is focused after the reload.

## Edge cases

- The selected path is outside the current `ROOT`: set `ROOT` to its directory. This is the normal case for a repository-wide `rg` search.
- The selected path is hidden or excluded by the current filters: show an error message and do nothing. Do not relax `HIDDEN`, `KIND`, or filter sets silently.
- The selected path is relative: resolve it to an absolute path before changing `ROOT`.
- The path contains spaces or newlines: use a safe delimiter or NUL-separated output between the filter and the helper.
- Nested fzf: test `execute(...)` in inline mode and in tmux popup mode. The nested fzf must get the terminal and must not corrupt the outer fzf screen.
- Preview: the outer preview shows the selected file after the reload; the inner `fcb-rg` preview shows the matching line before selection.
- `rg` is not installed: show an error message and do nothing.
- No matches: show an empty list or a message, and return 130 on cancel.

## Code touchpoints

New script `scripts/fcb-rg`, a path-filter hook in `_fc_fzf_args` and `scripts/fcb-reload`, config variables in `fzf-complete.conf`, new tests, and a new documentation page.
