# Session, tmux and height

## Session directory

Each picker run creates a temporary directory named `fzf-complete-*` and passes it to fzf hooks as `FCB_SESSION_DIR`. The directory is removed when the picker closes.

Files in the session directory:

| File          | Purpose                                                                                                                        |
| ---           | ---                                                                                                                            |
| `state.json`  | State: mode, root, prefix, view options, plugin, source, gitignore, preview zoom, cursor map, leader, rg query/context, config |
| `entries`     | Records: `mtime`, `size`, `kind`, `path`, `index`, optional `status` (tab-separated)                                           |
| `rg.json`     | `rg` matches: index, path, line, column, text, location                                                                        |
| `picked`      | Marked paths: `size<TAB>path`, one per line                                                                                    |
| `sel`         | Index of focused row, saved before descend or ascend                                                                           |
| `prompt`      | Text before counters in the info line                                                                                          |
| `selset`      | Indices of fzf-selected rows, for selection size feedback                                                                      |
| `selall`      | Marker for all rows selected with unknown size                                                                                 |
| `query`       | Saved query during height toggle or plugin restart                                                                             |
| `height`      | Marker that requests another picker round after height toggle                                                                  |
| `plugin`      | Marker naming the in-session plugin; requests a picker restart                                                                 |
| `source-pick` | Marker with the source chosen in the source picker                                                                             |
| `rg-pattern`  | Temp file for the ripgrep pattern prompt                                                                                       |

## Marked picks

`Tab` and `Shift-Tab` update fzf's selection and call `fcb __pick toggle`. `Alt-A` marks all matches and adds them to `picked`; `Alt-Shift-A` clears `picked`. `picked` is keyed by path, so a path stays marked across reloads, directory changes and bookmark jumps, and duplicate paths are not added.

When you accept, if `picked` has any paths, those paths are returned in order. Otherwise the accepted row's path is used. This is why marks from other directories are still inserted. For the `rg` plugin, selected indices are looked up in `rg.json` and formatted according to `FCB_RG_RESULT_FORMAT`.

## tmux popup

Inside tmux, set `FCB_TMUX=1` to use fzf's built-in popup support. `fzf-tmux` is not needed.

- `FCB_TMUX_OPTS='-p 80%,60%'` (default) becomes `--tmux=80%,60%`.
- A value that already starts with `--tmux` is passed through.
- Without `TMUX` in the environment, the normal layout and height are used.

When tmux mode is active, the port does not add `--layout` or `--height`.

## Height toggle

`Alt-F` writes the current fzf query to `query`, writes the marker file `height`, and aborts fzf. The picker loop reads the marker, swaps the height between `FCB_HEIGHT` and `100%`, and starts fzf again with the saved query. Press `Alt-F` again to return to the configured height.

## Plugin restart

In-session plugin switching uses the same restart loop. The `plugin` hook writes the chosen plugin name to `plugin`. When fzf exits, the loop reads and removes the marker, updates the session plugin, keeps the saved query (unless clearing is configured), and starts fzf again with the new plugin. This is what makes `Alt-Shift-P`, `Alt-p`, and `Alt-/` switch plugins without leaving the picker.

## Layout and height

Outside tmux the picker uses `--layout=<FCB_LAYOUT>` (default `reverse`) and `--height=<FCB_HEIGHT>` (default `--height=50%`). `FCB_BORDER=1` adds `--border`.

## Environment passed to fzf

Before starting fzf, the port writes the effective configuration back to the environment as `FCB_*` variables, including `FCB_FILTER_SET_<name>` and `FCB_SOURCES_<name>` for each entry, and sets `FCB_SESSION_DIR`. This keeps the classic hook environment names available to helper commands. The config file is loaded once per picker open, not again on hook calls.
