# Internal hooks

The binary uses internal subcommands for fzf actions, preview, info, picks, bookmarks, plugins, sources, leader keys, and cursor memory. They are not a public scripting API; this page explains how the picker works for troubleshooting and development.

All hooks read the session directory from `FCB_SESSION_DIR`. When it is not set, they exit without output.

## `fcb __reload ACTION`

The main reload command. Actions:

| Action                | Effect                                                                         |
| ---                   | ---                                                                            |
| `list` (default)      | Rescan with the active plugin/source and print rows                            |
| `kind`                | Cycle the kind lens and print rows from existing entries                       |
| `toggle-sets`         | Add the next filter set, or clear all after the last; rescan and print rows    |
| `toggle-hidden`       | Toggle hidden files; rescan and print rows                                     |
| `toggle-gitignore`    | Toggle `.gitignore` filtering; rescan and print rows                           |
| `toggle-subdirs`      | Toggle deep scan between `MAXDEPTH` and `SUBDIRS_DEPTH`; rescan and print rows |
| `toggle-size`         | Toggle the size column and print rows from existing entries                    |
| `toggle-size inplace` | Toggle the size column without output (fzf changes its column view itself)     |
| `toggle-nav`          | Toggle navigation (no output)                                                  |
| `git-untracked`       | Toggle git untracked files; rescan and print rows                              |
| `rg-context`          | Cycle the `rg` preview context: 3, 6, 15, 30                                   |
| `rglive QUERY`        | Set the live ripgrep query and print matching rows                             |
| `descend`             | Enter the directory saved in `sel`, clear the prefix; output reload actions    |
| `ascend`              | Move to the parent directory, clear the prefix; output reload actions          |
| `render`              | Print rows from existing entries                                               |

`descend` and `ascend` print `reload(<fcb> __reload list)+clear-query+first`, or `ignore` when navigation is off. They also update the cursor memory and mark `CursorPending` so the `__cursor load` hook can move the cursor after the reload.

## `fcb __bookmarks ACTION [INDEX]`

| Action           | Effect                                                             |
| ---              | ---                                                                |
| `add`            | Add the current root to the bookmarks file                         |
| `remove [INDEX]` | Remove the current root, or the focused bookmark in bookmarks mode |
| `toggle`         | Toggle between files and bookmarks mode                            |
| `enter INDEX`    | In bookmarks mode, jump to the bookmark directory                  |
| `escape`         | In bookmarks mode, return to files; otherwise print `abort`        |

Actions that change the list print `reload(<fcb> __reload list)+clear-query+first` or a reload of existing rows.

## `fcb __pick ACTION [ARGS]`

| Action         | Effect                                                                         |
| ---            | ---                                                                            |
| `toggle INDEX` | Add or remove the entry with that index in `picked`; ignored in bookmarks mode |
| `all INDEX...` | Add entries to `picked`, skipping duplicate paths                              |
| `clear`        | Empty `picked`                                                                 |

## `fcb __preview INDEX`

Print the preview for the entry with that index. For normal entries it reads `entries`; in the `rg` plugin it reads `rg.json` and shows the file around the match. The preview command runs with `bash -c`.

## `fcb __info`

Print the info line text: prompt, cursor/matches/total, and selection feedback. It reads fzf variables `FZF_POS`, `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, and `FZF_SELECT_COUNT`. In the `rg` plugin it uses the ripgrep prompt text.

## `fcb __zoom`

Toggle the session preview zoom flag and print a fzf action: `change-preview-window(<window>)`, using the normal 50% window or `FCB_PREVIEW_ZOOM_WINDOW`.

## `fcb __cursor load`

When a cursor target is pending, mark it consumed and print `pos(N)` for the target entry in the visible rows, or `first` when there is no target. Without a pending target it prints `ignore`.

## `fcb __plugin ACTION [ARGS]`

| Action                | Effect                                                                        |
| ---                   | ---                                                                           |
| `select NAME [QUERY]` | Validate and write the `plugin` marker, and optionally the `query` marker     |
| `cycle [QUERY]`       | Write the next plugin from `FCB_PLUGINS` to `plugin`, optionally with `query` |
| `picker`              | Run a small fzf list of configured plugins and write the chosen one           |
| `check`               | Print `abort` when the `plugin` marker exists, otherwise `ignore`             |

## `fcb __source ACTION [ARGS]`

| Action   | Effect                                                                                 |
| ---      | ---                                                                                    |
| `toggle` | Toggle `FCB_SOURCE_TOGGLE` or the first named source                                   |
| `cycle`  | Cycle default, then named sources in sorted order                                      |
| `picker` | Run a small fzf list of `default` and named sources; write `source-pick`               |
| `check`  | Apply the picked source, clear the query, and print reload actions; otherwise `ignore` |

## `fcb __keys ACTION [ARGS]`

Leader key logic.

| Action          | Effect                                                                          |
| ---             | ---                                                                             |
| `start [QUERY]` | Enter leader mode and save the query                                            |
| `change QUERY`  | Wait on a prefix, run an exact binding, or restore on no match                  |
| `enter [INDEX]` | Run the leader binding or accept; in bookmarks, jump                            |
| `escape`        | Leave leader mode and restore; in bookmarks, return to files; otherwise `abort` |

Action output starts with `enable-search+change-prompt(> )`, adds `change-query(<saved query>)` when needed, and then runs the configured action.

## `fcb __rg-prompt`

Read a pattern from `/dev/tty` and store it as the session `RgQuery`.

## `fcb __widget`

Read `READLINE_LINE` and `READLINE_POINT`, run the picker on the word at the cursor, and print two shell assignment lines:

```sh
READLINE_LINE=<single-quoted line>
READLINE_POINT=<number>
```

The `--shell-init` function evaluates this output. If the config is bad or the picker is cancelled, the hook prints nothing and the line stays unchanged.
