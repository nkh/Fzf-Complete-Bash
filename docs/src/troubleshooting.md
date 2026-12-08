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

`alt-f` cannot change `--height` inside a running fzf process; the widget
restarts the same session with `--height=100%` or `HEIGHT` and restores the query.

## `''` inserted on the command line

Upgrade to a version that skips empty accept fields and normalizes directory paths; multi-select after ascend was a known bug.

## No colours

- Install `lscolors` or rely on the built-in type colours (`COLOR=1`).
- Confirm `fzf` is started with `--ansi` (default in the widget).

## Counts show `?`

Upgrade fzf to **≥ 0.48** for `FZF_POS` / `FZF_MATCH_COUNT` / `FZF_TOTAL_COUNT`.

## Config values include comments

Old loaders treated `# …` as part of the value. Current versions strip inline comments; re-source after upgrade.

## `make install` and missing `fcs`

Install from a tree that has `scripts/fcs`. The Makefile installs that path explicitly.
