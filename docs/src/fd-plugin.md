# fd plugin

The fd plugins `fd` (fd-find) for fast directory listing. It keeps the filesystem plugin's navigation, preview, marks, bookmarks, info, help, and result hooks. It replaces only the source and filter hooks.

## Behavior

- Listings use `fd` instead of `find`.
- Files are sorted alphabetically, not by mtime. The `fs` plugin keeps mtime sorting.
- Directories come first when `FCB_DIRS_FIRST=1` (the default).
- Depth, hidden files, types, junk, exclude patterns, filter sets, `.gitignore` (including the `Alt-I` toggle), prefix and glob matching, preview, navigation, and insertion work like the fs plugin.

## Options

| Variable                | Default          | Meaning                                                           |
| ---                     | ---              | ---                                                               |
| `FCB_FD_BIN`            | `fd`             | fd executable name or path; `fdfind` is used when `fd` is missing |
| `FCB_FD_PREVIEW_WINDOW` | `right:65%:wrap` | preview window; `FCB_PREVIEW_WINDOW` is the shared fallback       |
| `FCB_SORT_MODE`         | `alpha`          | sort mode; the fd plugin defaults to alphabetical sorting         |

All other options come from the fs plugin. See [Configuration](configuration.md) for `FCB_DIRS_FIRST`, `FCB_MAXDEPTH`, `FCB_SHOW_HIDDEN`, `FCB_IGNORE_JUNK`, `FCB_EXCLUDE`, `FCB_GITIGNORE`, and `FCB_FIND_TYPE`.

## Files

- `plugins/fd/fcb-fd.conf`: entry config.
- `plugins/fd/fcb-fd-defaults.bash`: plugin defaults.
- `plugins/fd/fcb-fd-source`: source hook.
- `plugins/fd/fcb-fd-filter`: filter hook; runs the fs filter with alphabetical sorting.
- `plugins/fd/README.md`: plugin README.

## Use

```sh
fcb-ctl plugin fd
fcb-ctl check-config
```

Or select it for one shell:

```sh
source ~/.local/share/fzf-complete/fcb-complete.bash   # installed path
# or, in a clone: source ./fcb-complete.bash
fcb_use_plugin fd
```

See [Plugins](plugins.md) and [Configuration](configuration.md).
