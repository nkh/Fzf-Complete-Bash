# Keys and bindings

Every key has a config variable. Set a variable to an empty value to disable that key.

| Key           | Config variable                | Action                                                       |
| ---           | ---                            | ---                                                          |
| `Ctrl-F`      | `FCB_BIND_KEY`                 | Open the widget in Bash                                      |
| `Tab`         | `FCB_BIND_TOGGLE_MARK`         | Mark/unmark the row, move down                               |
| `Shift-Tab`   | `FCB_BIND_TOGGLE_MARK_UP`      | Mark/unmark the row, move up                                 |
| `Alt-A`       | `FCB_BIND_SELECT_ALL`          | Mark all matches                                             |
| `Alt-Shift-A` | `FCB_BIND_DESELECT_ALL`        | Clear all marks                                              |
| `Alt-T`       | `FCB_BIND_TOP`                 | Jump to the first match                                      |
| `Alt-B`       | `FCB_BIND_BOTTOM`              | Jump to the last match                                       |
| `Alt-.`       | `FCB_BIND_TOGGLE_HIDDEN`       | Toggle hidden files                                          |
| `Alt-I`       | `FCB_BIND_TOGGLE_GITIGNORE`    | Toggle `.gitignore` filtering for the session                |
| `Alt-D`       | `FCB_BIND_TOGGLE_SUBDIRS`      | Toggle deep scan                                             |
| `Alt-V`       | `FCB_BIND_TOGGLE_PREVIEW`      | Toggle preview                                               |
| `Alt-S`       | `FCB_BIND_TOGGLE_SIZE`         | Toggle the size column                                       |
| `Alt-Z`       | `FCB_BIND_TOGGLE_PREVIEW_ZOOM` | Zoom the preview window                                      |
| `Alt-X`       | `FCB_BIND_FLIP_PREVIEW`        | Flip the preview between side and bottom                     |
| `Alt-F`       | `FCB_BIND_TOGGLE_HEIGHT`       | Swap height with `100%`                                      |
| `Alt-N`       | `FCB_BIND_TOGGLE_NAV`          | Toggle navigation                                            |
| `Alt-K`       | `FCB_BIND_KIND_FILTER`         | Cycle kind lens: all, dirs, files                            |
| `Alt-E`       | `FCB_BIND_SETS_CYCLE`          | Cycle active filter sets                                     |
| `Alt-?`       | `FCB_BIND_HELP`                | Toggle the help header                                       |
| `Alt-M`       | `FCB_BIND_BOOKMARK_ADD`        | Bookmark the current directory                               |
| `Alt-R`       | `FCB_BIND_BOOKMARK_REMOVE`     | Remove the current or focused bookmark                       |
| `Alt-L`       | `FCB_BIND_BOOKMARKS`           | Open/close the bookmarks list (`Alt-'` also works)           |
| `Alt-H`       | `FCB_BIND_HISTORY`             | Pick a visited directory from session history                |
| `Right`       | `FCB_BIND_DESCEND`             | Enter the focused directory                                  |
| `Left`        | `FCB_BIND_ASCEND`              | Go to the parent directory                                   |
| `Alt-U`       | `FCB_BIND_GIT_UNTRACKED`       | Git plugin: toggle untracked files                           |
| `Alt-/`       | `FCB_BIND_RG_JUMP`             | Switch to ripgrep search with the current query              |
| `Alt-Shift-P` | `FCB_BIND_PLUGIN_PICKER`       | Pick a plugin from `FCB_PLUGINS`                             |
| `Alt-p`       | `FCB_BIND_PLUGIN_CYCLE`        | Cycle plugins from `FCB_PLUGINS`                             |
| `Alt-O`       | `FCB_BIND_SOURCE_TOGGLE`       | Toggle the configured/first named source                     |
| `Alt-C`       | `FCB_BIND_SOURCE_CYCLE`        | Cycle default and named sources                              |
| `Alt-Shift-C` | `FCB_BIND_SOURCE_PICKER`       | Pick a named source                                          |
| `Enter`       | fixed                          | Accept selected/marked paths; in bookmarks: jump to bookmark |
| `Esc`         | fixed                          | Cancel; in bookmarks: return to the files list               |

Keys for the `rg` plugin (replace the normal bindings while `rg` is active):

| Key      | Config variable             | Action                                 |
| ---      | ---                         | ---                                    |
| `Ctrl-R` | `FCB_RG_BIND_RELOAD`        | Reload matches                         |
| `Alt-/`  | `FCB_RG_BIND_PROMPT`        | Prompt for a new pattern               |
| `Alt-V`  | `FCB_RG_BIND_PREVIEW`       | Toggle preview                         |
| `Alt-C`  | `FCB_RG_BIND_CONTEXT`       | Cycle preview context size             |
| `Alt-O`  | `FCB_RG_BIND_ONE_PER_FILE`  | Show one match per file or all matches |
| `Alt-I`  | `FCB_BIND_TOGGLE_GITIGNORE` | Toggle `.gitignore` filtering          |

Default values:

```sh
FCB_BIND_KEY='\C-f'
FCB_BIND_TOGGLE_HIDDEN=alt-.
FCB_BIND_TOGGLE_GITIGNORE=alt-i
FCB_BIND_TOGGLE_SUBDIRS=alt-d
FCB_BIND_TOGGLE_PREVIEW=alt-v
FCB_BIND_TOGGLE_PREVIEW_ZOOM=alt-z
FCB_BIND_FLIP_PREVIEW=alt-x
FCB_BIND_TOGGLE_SIZE=alt-s
FCB_BIND_TOGGLE_HEIGHT=alt-f
FCB_BIND_KIND_FILTER=alt-k
FCB_BIND_SETS_CYCLE=alt-e
FCB_BIND_TOGGLE_NAV=alt-n
FCB_BIND_HELP='alt-?'
FCB_BIND_SELECT_ALL=alt-a
FCB_BIND_DESELECT_ALL=alt-A
FCB_BIND_TOP=alt-t
FCB_BIND_BOTTOM=alt-b
FCB_BIND_DESCEND=right
FCB_BIND_ASCEND=left
FCB_BIND_TOGGLE_MARK=tab
FCB_BIND_TOGGLE_MARK_UP=btab
FCB_BIND_BOOKMARK_ADD=alt-m
FCB_BIND_BOOKMARK_REMOVE=alt-r
FCB_BIND_BOOKMARKS="alt-l,alt-'"
FCB_BIND_HISTORY=alt-h
FCB_BIND_GIT_UNTRACKED=alt-u
FCB_BIND_RG_JUMP=alt-/
FCB_BIND_SOURCE_TOGGLE=alt-o
FCB_BIND_SOURCE_CYCLE=alt-c
FCB_BIND_SOURCE_PICKER=alt-C
FCB_BIND_PLUGIN_CYCLE=alt-p
FCB_BIND_PLUGIN_PICKER=alt-P
FCB_RG_BIND_RELOAD=ctrl-r
FCB_RG_BIND_PROMPT=alt-/
FCB_RG_BIND_PREVIEW=alt-v
FCB_RG_BIND_CONTEXT=alt-c
FCB_RG_BIND_ONE_PER_FILE=alt-o
```

All binding settings use the `FCB_*` prefix, for example `FCB_BIND_TOGGLE_GITIGNORE=alt-i`.

## Notes

- `Alt-E` is bound only when at least one `FCB_FILTER_SET_<name>` variable is defined.
- `Tab` and `Shift-Tab` use the local variables when set; an empty `FCB_BIND_TOGGLE_MARK` falls back to `tab` and an empty `FCB_BIND_TOGGLE_MARK_UP` falls back to `btab`.
- When navigation is off, `Right` and `Left` return `ignore`. They do not reload the list, clear the query, or move the cursor.
- `Alt-I` is shown for every plugin.
- `Alt-U` is bound only in the `git` plugin.
- `Alt-Shift-P`, `Alt-p`, and the source keys are bound only when their settings are non-empty (`FCB_PLUGINS` for plugins, at least one `FCB_SOURCES_<name>` for sources). Source keys appear for `fs` and `git`.
- `Alt-/` jumps to `rg` from plugins other than `rg`.
- The cursor load hook is added for `fs` and `git`.
- A leader key adds its own prefix, `change`, `enter`, and `esc` bindings. See [Named sources, leader keys and project config](sources.md).
- In bookmarks mode, `Alt-M` does nothing. `Alt-R` removes the focused bookmark. `Enter` jumps to the bookmark directory and returns to files. `Esc` returns to the files list without choosing. `Alt-L` and `Alt-'` toggle back.
- `Alt-?` replaces the header with a cheat sheet built from the current key bindings and the configured `FCB_HELP` text; press it again to return.
