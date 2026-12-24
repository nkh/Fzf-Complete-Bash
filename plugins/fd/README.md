# fd plugin

The fd plugins `fd` (fd-find) for fast directory listing. It keeps the filesystem plugin's navigation, preview, marks, bookmarks, info, help, and result hooks. It replaces only the source and filter hooks.

Differences from the `fs` plugin:

- Listings use `fd` instead of `find`.
- Files are sorted alphabetically, not by mtime.
- Directories come first when `FCB_DIRS_FIRST=1` (the default).
- The rest of the display, navigation, preview, and filtering behavior is the same as the `fs` plugin, including the `Alt-I` `.gitignore` toggle.

## Files

- `fcb-fd.conf`: entry config. Sources the fs plugin entry, `fcb-fd-defaults.bash`, and sets `FCB_SOURCE` and `FCB_FILTER`.
- `fcb-fd-defaults.bash`: `FCB_FD_BIN`, `FCB_FD_PREVIEW_WINDOW`, and `FCB_SORT_MODE=alpha`.
- `fcb-fd-source`: hook for `FCB_SOURCE`. Runs `fd` and one batched `stat`.
- `fcb-fd-filter`: hook for `FCB_FILTER`. Runs the shared fs filter with alphabetical sorting.
- `README.md`: this file.

## Options

| Variable                | Default          | Meaning                                                           |
| ---                     | ---              | ---                                                               |
| `FCB_FD_BIN`            | `fd`             | fd executable name or path; `fdfind` is used when `fd` is missing |
| `FCB_FD_DIR`            | plugin directory | directory of the fd plugin; set by the entry file                 |
| `FCB_FD_PREVIEW_WINDOW` | `right:65%:wrap` | preview window; `FCB_PREVIEW_WINDOW` is the shared fallback       |
| `FCB_SORT_MODE`         | `alpha`          | sort mode; the fd plugin defaults to alphabetical sorting         |

All other options come from the fs plugin, including `FCB_DIRS_FIRST`, `FCB_MAXDEPTH`, `FCB_SHOW_HIDDEN`, `FCB_IGNORE_JUNK`, `FCB_EXCLUDE`, `FCB_GITIGNORE`, and `FCB_FIND_TYPE`.

## Use

```sh
fcb-ctl plugin fd
fcb-ctl check-config
```

Or select it for one shell after loading the core:

```sh
fcb_use_plugin fd
```

If the word at the cursor is a directory path, the list starts in that directory. Relative and absolute paths work, with or without a trailing slash. The same rule applies to the `fs` plugin.

See `docs/src/plugins.md` and `docs/src/configuration.md` in the mdBook.
