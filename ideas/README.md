# Ideas documents

These documents analyse requested changes to fzf-complete. Version 3.0 on the `plugins` branch uses a small core with hooks and plugin scripts. The bundled plugins are the filesystem plugin (`plugins/fs/`), the fd plugin (`plugins/fd/`), the git plugin (`plugins/git/`), and the rg plugin (`plugins/rg/`).

Each document covers one feature: behaviour, design, edge cases, code touchpoints, and review notes against the 3.0 architecture.

Documents for features that are already implemented were removed from this directory. Documents:

## Documents

| Document                   | Requirement                                        | Status in 3.0                                  |
| ---                        | ---                                                | ---                                            |
| [04-help.md]               | Roomier help with descriptions                     | pager help is implemented; help types not done |
| [08-more-git-pickers.md]   | Git commit, branch, and stash pickers              | proposed; selected improvement                 |
| [09-git-status-actions.md] | Stage, unstage, diff preview, status filter        | proposed                                       |
| [10-smarter-bookmarks.md]  | Bookmark editing through `fcb-ctl bookmarks`       | proposed; picker behaviour unchanged           |
| [12-user-plugin-dir.md]    | User plugin folder and plugin list/remove/validate | proposed                                       |
| [13-preset-snapshots.md]   | `fcb-ctl preset save` and `preset show`            | proposed                                       |
| [14-rich-fcb-options.md]   | Multiple roots and new `fcb` flags                 | proposed; multi-root support is new            |
| [15-plugin-metadata.md]    | Plugin option metadata for validation              | proposed                                       |
| [16-plugin-check.md]       | `fcb-ctl plugin check` smoke checker               | proposed                                       |
| [17-key-hint-footer.md]    | Configurable key-hint footer                       | proposed; helper may use Perl                  |
| [20-friendly-errors.md]    | Error messages with a next step                    | proposed                                       |
| [21-help-examples.md]      | `fcb-ctl help COMMAND` examples                    | proposed                                       |

[04-help.md]: 04-help.md
[08-more-git-pickers.md]: 08-more-git-pickers.md
[09-git-status-actions.md]: 09-git-status-actions.md
[10-smarter-bookmarks.md]: 10-smarter-bookmarks.md
[12-user-plugin-dir.md]: 12-user-plugin-dir.md
[13-preset-snapshots.md]: 13-preset-snapshots.md
[14-rich-fcb-options.md]: 14-rich-fcb-options.md
[15-plugin-metadata.md]: 15-plugin-metadata.md
[16-plugin-check.md]: 16-plugin-check.md
[17-key-hint-footer.md]: 17-key-hint-footer.md
[20-friendly-errors.md]: 20-friendly-errors.md
[21-help-examples.md]: 21-help-examples.md

## Current architecture facts

- Core is `fcb-complete.bash`. It has six hooks: `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_BINDINGS`, `FCB_PREVIEW_COMMAND`, and `FCB_INFO_COMMAND`. Empty disables a hook.
- Core context variables are `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_MODE`, `FCB_LINE`, `FCB_POINT`, `FCB_WORD`, and `FCB_CWD`. Scripts own everything inside `FCB_SESSION_DIR` except the core-owned `query` file.
- Records have 3 tab-separated fields: display, return, and user data. Core shows field 1, returns field 2, and passes field 2 to `FCB_RESULT`. Core never reads field 3.
- The config template `fcb-complete.conf` sources one plugin entry file for a name under `$FCB_BIN` or for any directory path: `<dir>/fcb-<basename>.conf`, or the single `fcb-*.conf` in that directory. Entry files resolve their own directory, so plugins work from any location. That entry file sources the rest of the plugin config.
- Filesystem plugin files: `plugins/fs/fcb-fs.conf`, `fcb-fs-defaults.bash`, `fcb-source-fs`, `fcb-filter-fs`, `fcb-result-fs`, `fcb-bindings-fs`, `fcb-list`, `fcb-fs-state`, `fcb-reload`, `fcb-pick`, `fcb-bookmarks`, `fcb-preview`, `fcb-preview-zoom`, `fcb-info`, `fcb-help`, `fcb-cursor`, `fcb-keys`, `fcb-source-picker`, `README.md`.
- fd plugin files: `plugins/fd/fcb-fd.conf`, `fcb-fd-defaults.bash`, `fcb-fd-source`, `fcb-fd-filter`, `README.md`.
- rg plugin files: `plugins/rg/fcb-rg.conf`, `fcb-rg-defaults.bash`, `fcb-rg-source`, `fcb-rg-filter`, `fcb-rg-result`, `fcb-rg-bindings`, `fcb-rg-preview`, `fcb-rg-info`, `fcb-rg-state`, `fcb-rg-pattern`, `fcb-rg-jump`, `fcb-rg`, `fcb-help`, `README.md`.
- Git plugin files: `plugins/git/fcb-git.conf`, `fcb-git-defaults.bash`, `fcb-git-source`, `fcb-git-filter`, `fcb-git-bindings`, `fcb-git-state`, `README.md`.
- Config loading: `FCB_CONFIG` can list colon-separated files; a project `.fcb.conf` overrides user settings. Core loads them; `scripts/lib/fcb-common.bash` holds the small find/source helpers.
- Hooks are commands run directly, without an extra `bash -c` wrapper. A hook that needs shell syntax must be a script.
- Core has no plugin option logic and no config checks. `fcb-ctl check-config` checks the core config, the filesystem plugin entry config, and the selected plugin entry config.
- The Makefile minimum fzf version is 0.70.0. Any feature that needs newer fzf actions (`unbind`, `rebind`, `toggle-header`, events) must raise the minimum or check the version.

## Decisions from review notes

- Cursor memory is a filesystem plugin helper with its own tests and docs. It does not add optional helper loading to core.
- Two-key bindings are a separate plugin/helper. Core only passes binding lines from `FCB_BINDINGS`.
- Help stays a static file per plugin. The help key opens it in a pager (default `less`); an inline header is optional with `FCB_HELP_INLINE=1`. Generated help or extra help types need an explicit design decision because core ignores binding labels.
- Source switching is a filesystem-plugin feature. Core has one source/filter pair per session.
- All git behaviour lives in the git plugin, outside core. A git filter handles glyphs instead of extending the record format.
- `fcb` prints selections to stdout. Ctrl-F calls the widget function that inserts text into the command line.
- `rg` content search is the bundled rg plugin under `plugins/rg/` with its own hooks, state, tests, and docs.
- When a path returned by a filter is hidden or excluded by the current filters, show an error message and do nothing.
