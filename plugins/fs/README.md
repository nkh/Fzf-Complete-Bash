# fs plugin

The `fs` plugin gives filesystem completion. It finds entries under the current scan root, formats and colours them, handles navigation, marks, and bookmarks, and turns accepted paths into command-line text.

## Files

- `fcb-fs.conf`: entry config sourced by the core config template. Sources `fcb-fs-defaults.bash` and sets the six hooks and `FCB_HELP`.
- `fcb-fs-defaults.bash`: option defaults for the filesystem plugin.
- `fcb-fs-common.bash`: shared filesystem state and short-path helpers.
- `fcb-source-fs`: hook for `FCB_SOURCE`. Runs `find` over all active roots and prints records. `FCB_START_ROOTS` (newline-separated absolute directories) sets the first listing roots; navigation stores a single root.
- `fcb-filter-fs`: hook for `FCB_FILTER`. Sorts, formats, and colours records. Display paths are relative to the longest matching scan root.
- `fcb-result-fs`: hook for `FCB_RESULT`. Formats accepted paths for insertion.
- `fcb-bindings-fs`: hook for `FCB_BINDINGS`. Prints default bindings, including the `.gitignore` toggle (`FCB_BIND_TOGGLE_GITIGNORE`, default `alt-i,alt-I`) and the key that switches the session to the rg plugin (`FCB_RG_JUMP_BIND`, default `alt-/`) when the rg plugin is installed.
- `fcb-list`: reload command used by bindings.
- `fcb-fs-state`: changes view state for bindings.
- `fcb-reload`: changes the scan root on descend and ascend.
- `fcb-cursor`: remembers the focused entry per directory and restores it on the fzf `load` event. State is `$FCB_SESSION_DIR/fs/cursor`.
- `fcb-keys`: optional leader key and multi-key sequences from `FCB_LEADER` and `FCB_LEADER_BINDINGS`.
- `fcb-source-picker`: nested fzf picker for named `FCB_SOURCES_<name>` sources. The active source is saved in the plugin state.
- `fcb-pick`: keeps marks across reloads and directory changes.
- `fcb-bookmarks`: manages saved directory bookmarks and bookmark mode. The bookmark file has one entry per line: `name : directory` or ` : directory` (empty name). The plugin adds directories with an empty name. `fcb-ctl bookmarks` lists, edits, adds, and removes entries.
- `fcb-history`: nested fzf picker for the directories visited in this session. The history is `$FCB_SESSION_DIR/fs/history`, newest first, repeated visits kept.
- `fcb-preview`: preview helper used by `FCB_PREVIEW_COMMAND`.
- `fcb-preview-zoom`: toggles the preview window between normal and zoomed layouts (default zoom `right:85%:wrap`). State is `$FCB_SESSION_DIR/fs/preview-zoom`.
- `fcb-info`: info-bar helper used by `FCB_INFO_COMMAND`. It shows a `zoom` marker while the preview is zoomed.
- `fcb-help`: help text shown in the pager, or as an inline header when `FCB_HELP_INLINE=1`.

## Use

The plugin is selected by default (`FCB_PLUGIN=fs`). It can also be copied to any directory and selected by path:

```sh
FCB_PLUGIN=$HOME/my-plugins/fs
```

The entry file resolves its own directory, so the helpers work from any location.

`FCB_START_ROOTS` is a newline-separated list of absolute directories for the first listing. `fcb DIR1 DIR2` sets it; a root `name:` resolves through the bookmark file. The state file stores `roots=(...)` and `root=`; descend and ascend continue from the first root.

Useful options: `FCB_FS_PREVIEW_WINDOW` sets the preview window (default `right:65%:wrap`; `FCB_PREVIEW_WINDOW` is the shared fallback), `FCB_PREVIEW_DIR` sets a custom directory preview (the default uses `ls -A -t -1 --color=always`), `FCB_BIND_TOGGLE_PREVIEW_ZOOM` sets the zoom key (default `alt-z`), `FCB_PREVIEW_ZOOM_WINDOW` sets the zoom window (default `right:85%:wrap`), `FCB_COLOR`/`NO_COLOR`/`FCB_FORCE_COLOR` control colour (any non-empty `NO_COLOR`, including `0`, disables colour unless `FCB_FORCE_COLOR=1`), `FCB_PALETTE=high-contrast` selects stronger status colours, `FCB_STATUS_COLOR_CLEAN`, `FCB_STATUS_COLOR_CHANGED`, `FCB_STATUS_COLOR_ADDED`, `FCB_STATUS_COLOR_DELETED`, and `FCB_STATUS_COLOR_RENAMED` override one git status colour each, and `FCB_ASCII=1` uses plain ASCII punctuation.

## Junk, exclude, and named filter sets

`FCB_JUNK` is a space-separated list of entry names or globs (default `.git node_modules`). It prunes matching entries and their subtrees, but only when `FCB_IGNORE_JUNK=1` (the default). Set `FCB_IGNORE_JUNK=0` to keep junk, or set `FCB_JUNK=''` to keep junk pruning enabled with no patterns.

`FCB_EXCLUDE` is a space-separated list of extra prune patterns and is always active. A pattern without `/` matches an entry name; a pattern with `/` matches the entry path.

`FCB_FILTER_SET_<name>` defines a named filter set. The value is a comma-separated list of globs with the same name/path rule as `FCB_EXCLUDE`. `FCB_FILTER_SETS_ACTIVE` is a space-separated list of sets that are active at the start of the picker. `Alt-E` (`FCB_BIND_SETS_CYCLE`) cycles the defined sets in alphabetical order: each press adds the next inactive set, and after all sets are active the next press clears them all. The key exists only when at least one `FCB_FILTER_SET_*` variable is defined; set `FCB_BIND_SETS_CYCLE=''` to disable it.

```sh
# in the config, or exported in the shell
export FCB_JUNK='.git node_modules .cache'
export FCB_EXCLUDE='*.log build'
export FCB_FILTER_SET_web='node_modules, dist, *.min.js'
export FCB_FILTER_SET_docs='*.pdf, *.docx'
export FCB_FILTER_SETS_ACTIVE='web'

# one completion only: leading FCB_* assignments before the command
FCB_EXCLUDE='build' vim src/<Ctrl-F>
FCB_FILTER_SETS_ACTIVE='web docs' vim src/<Ctrl-F>

# CLI, one run only
FCB_JUNK='.git node_modules build' fcb ~/repo
```

Leading assignments apply only to that completion. Exported variables apply to every following `Ctrl-F` until changed or unset. Config file values are used when there is no exported or command-line override. The `fd` plugin uses the same three settings; the `git` and `rg` plugins use their own file lists.

## Tests

The filesystem plugin tests are `t/01-expand.bash` through `t/12-hooks.bash`, plus `t/16-cursor.bash`, `t/17-bindings.bash`, `t/18-sources.bash`, and `t/29-multi-root.bash`. They cover word expansion, listing, sorting, display and colour, config, reloads, CLI, requirements, bookmarks, reload paths, hooks, cursor memory, leader keys, and source switching. Run all tests with:

```sh
bash t/run.bash
```

See `docs/src/plugins.md` and `docs/src/helpers.md` in the mdBook.
