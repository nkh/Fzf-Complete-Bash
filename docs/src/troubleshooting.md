# Troubleshooting

## Empty list after navigation

- Ensure you re-sourced a recent `fzf-complete.bash` (reload must include the `find` fallback when `fd` is unused).
- Query is cleared on navigate; if the list is still empty, check `FIND_TYPE` and `FILTER`.

## Full paths in the list

```bash
export FZF_COMPLETE_SHOW_FULL_PATH=0
# Rows are always age | size | name | fullpath; with-nth shows age+name (or +size).
# Name is relative when SHOW_FULL_PATH=0.
source /path/to/fzf-complete.bash
```

## Size column toggle does nothing

`alt-z` uses fzf `change-with-nth` (needs a recent fzf, roughly ≥ 0.70).
Upgrade fzf, or use `fzf_complete_toggle_size` / `SHOW_SIZE` for the next open.

## Height toggle flashes / restarts

`alt-s` cannot change `--height` inside a running fzf process; the widget
restarts the same session with `--height=100%` or `HEIGHT` and restores the query.

## Kind lens shows nothing

A directory with no subdirectories under the `dirs` lens (or no regular
entries under `files`) is normal — fzf shows its empty state. Press `alt-f`
again to cycle back to `all`. The lens never hides entries from the scan;
it filters the display only.

## Counts show `?`

Upgrade fzf to **≥ 0.48** for `FZF_POS` / `FZF_MATCH_COUNT` / `FZF_TOTAL_COUNT`.

## The `sel N · size` segment never appears

It needs fzf **≥ 0.75** (`FZF_SELECT_COUNT`); on older fzf the rest of the
info line still works. A `?` size after `select-all` means the marked set was
too large to mirror (OS argument limit) — the count is still correct.

## `select-all` does nothing

The list was truncated by `FZF_COMPLETE_MAX_ENTRIES` (the info line shows the
`[N+]` chip): accepting every entry of a partially invisible list is
disabled by design. Raise the cap, or narrow with a query first.

## `''` inserted on the command line

Upgrade to a version that skips empty accept fields and normalizes directory paths; multi-select after ascend was a known bug.

## No colours

- Install `lscolors` or rely on the built-in type colours (`COLOR=1`).
- Confirm `fzf` is started with `--ansi` (default in the widget).

## Left/right clear my query although navigation is off

They no longer do: when `NAVIGATION=0` (or after `alt-n` disables it),
left/right produce the fzf `ignore` action via `transform(...)` and nothing
else happens — no reload, no `clear-query`, no jump to the first entry.
`transform` needs fzf **≥ 0.45**; on older fzf the keybind is rejected at
startup, so upgrade fzf if left/right do nothing at all.

## Config values include comments

Old loaders treated `# …` as part of the value. Current versions strip inline comments; re-source after upgrade.

## `make install` and missing `fcs`

Install from a tree that has `scripts/fcs`. The Makefile installs that path explicitly.
