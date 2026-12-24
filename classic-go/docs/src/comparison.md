# Comparison of implementations

The repository keeps three implementations on separate branches:

- **classic** (`main`): Bash picker with helper scripts and `fcb-ctl`.
- **plugins** (`plugins`): Bash core with a plugin and hook system.
- **classic-go** (`go`, this directory): single Go executable.

The table compares user-visible features. "Yes" means the feature works out of the box. "No" means it is not part of that implementation.

## Architecture and configuration

| Feature                      | classic (`main`)                      | plugins (`plugins`)           | classic-go (`go`)                               |
| ---                          | ---                                   | ---                           | ---                                             |
| Language and runtime         | Bash                                  | Bash                          | Go binary (Go 1.22+ to build)                   |
| Picker entry                 | `fzf-complete.bash` + scripts         | `fcb-complete.bash` + plugins | One binary `fcb`, internal hooks                |
| Runtime files                | Picker, helpers, config               | Picker, plugins, config       | Only `fcb`; config auto-created                 |
| Config file creation         | User creates or copies                | User creates                  | Built-in template when missing                  |
| Config file syntax           | Bash, sourced                         | Bash, sourced                 | Safe Bash subset, parsed                        |
| Arbitrary Bash in config     | Yes                                   | Yes                           | No                                              |
| Config path                  | `~/.config/fzf-complete/config` (XDG) | Same                          | Same                                            |
| Config file list, `-c`       | No                                    | Yes (`FCB_CONFIG` list)       | Yes (`FCB_CONFIG`, `-c`/`--config`)             |
| Option variable prefix       | `FCB_*`                               | `FCB_*`                       | `FCB_*`                                         |
| Environment wins over file   | Yes                                   | Yes                           | Yes                                             |
| Shell vars win before load   | Yes (sourced)                         | Yes (sourced)                 | Yes (via `--shell-init` wrapper)                |
| Config reloaded on each open | Yes                                   | Yes                           | Yes                                             |
| Project config (`.fcb.conf`) | No                                    | Yes                           | Yes (optional parent lookup)                    |
| Docs location                | Root `docs/` and `docs/*.1`           | Root `docs/` and `docs/*.1`   | `classic-go/docs/` + `man/fcb.1`; book embedded |
| Docs without repo files      | No                                    | No                            | Yes (`--control mdbook` uses embedded book)     |

## Discovery and listing

| Feature                               | classic (`main`)        | plugins (`plugins`)         | classic-go (`go`)                             |
| ---                                   | ---                     | ---                         | ---                                           |
| Filesystem discovery                  | GNU `find`              | `fs` plugin + GNU `find`    | Built-in Go directory walk                    |
| Optional `fd` backend                 | No                      | Yes (`fd` plugin)           | No (use `fs` or named source)                 |
| Git file source                       | Script via `FCB_SOURCE` | `git` plugin                | Built-in `git` plugin with status             |
| Content search (`rg`)                 | No                      | Yes (`rg` plugin)           | Built-in `rg` plugin                          |
| Plugins and custom plugins            | No                      | Yes (hooks, external files) | Built-in `fs`, `git`, `rg`; no external files |
| Deep scan toggle (`Alt-D`), depth     | Yes                     | Yes                         | Yes                                           |
| Hidden files toggle (`Alt-.`)         | Yes                     | Yes                         | Yes                                           |
| Junk and exclude pruning              | Yes                     | Yes                         | Yes                                           |
| `.gitignore` nested and `!` rules     | Root only               | Root and nested             | Every dir, nested rules, `**`, `!`            |
| Runtime `.gitignore` toggle           | No (config only)        | Yes (`Alt-I`)               | Yes (`Alt-I`)                                 |
| Named filter sets, `Alt-E` cycle      | Yes                     | Yes                         | Yes                                           |
| Named sources: toggle, cycle, picker  | No                      | Yes (`FCB_SOURCES_*`)       | Yes (`FCB_SOURCES_*`, `Alt-s/c/S`)            |
| Filter pipeline (`FCB_FILTER`)        | Yes                     | Yes (hook command)          | Yes, built-in discovery only                  |
| Kind lens: all, dirs, files (`Alt-F`) | Yes                     | Yes                         | Yes                                           |
| Size column toggle (`Alt-Z`)          | Yes                     | Yes                         | Yes (`Alt-z`; `Alt-Shift-Z` zooms)            |
| Sort dirs first, then newest          | Yes                     | Yes; `fd` alphabetical      | Yes (`mtime`; `FCB_SORT_MODE=alpha`)          |
| Multiple start roots                  | No                      | Yes                         | Yes (`fcb DIR...`, `FCB_START_ROOTS`)         |
| No result cap                         | Yes                     | Yes                         | Yes                                           |

## Selection and insertion

| Feature                                    | classic (`main`)            | plugins (`plugins`)  | classic-go (`go`)                                     |
| ---                                        | ---                         | ---                  | ---                                                   |
| Multi-select with `Tab` / `Shift-Tab`      | Yes                         | Yes                  | Yes                                                   |
| Mark all / clear (`Alt-A` / `Alt-Shift-A`) | Yes                         | Yes                  | Yes                                                   |
| Top / bottom (`Alt-T` / `Alt-B`)           | Yes                         | Yes                  | Yes                                                   |
| Marks survive directory moves              | Yes                         | Yes                  | Yes                                                   |
| Selection count and size feedback          | Yes                         | Yes                  | Yes (always shown; compatibility option)              |
| Relative or absolute insertion             | Yes, `FCB_INSERT_FULL_PATH` | Yes                  | Yes, `FCB_INSERT_FULL_PATH`                           |
| Trailing `/` dirs, space after file        | Yes                         | Yes                  | Yes                                                   |
| Bash-safe quoting on insert                | Yes                         | Yes                  | Yes                                                   |
| Word expansion: `~`, `$VAR`, globs         | Yes                         | Yes                  | Yes (`~`, `$VAR`, prefix pattern)                     |
| Command substitution in typed word         | Never executed              | Never executed       | Never executed                                        |
| `fcb [DIR]` path picker CLI                | Yes                         | Yes                  | Yes                                                   |
| `fcb --help`, `--version`, `--shell-init`  | No (`fcb-ctl`)              | Partial via wrappers | Yes, plus `--plugin`, `--control`, `--completion`     |
| Generated Bash completion                  | Yes                         | Yes                  | Yes (`fcb --completion bash`, `--control completion`) |

## Navigation, bookmarks and views

| Feature                                | classic (`main`)             | plugins (`plugins`)                 | classic-go (`go`)            |
| ---                                    | ---                          | ---                                 | ---                          |
| Descend / ascend (`Right` / `Left`)    | Yes                          | Yes                                 | Yes                          |
| Navigation toggle (`Alt-N`)            | Yes                          | Yes                                 | Yes                          |
| Cursor memory per directory            | No                           | Yes                                 | Yes                          |
| Bookmarks add, remove, list            | Yes                          | Yes                                 | Yes                          |
| Bookmark file format                   | Plain path lines             | Named entries                       | Plain path lines (classic)   |
| Marks survive bookmark jumps           | Yes                          | Yes                                 | Yes                          |
| Default previews (`tree`/`bat`/`file`) | Yes                          | Yes                                 | Yes                          |
| Custom preview commands                | Yes                          | Yes                                 | Yes                          |
| Preview window width                   | Right, 50%                   | Right, 65%                          | Right, 50%                   |
| Preview zoom (`Alt-Shift-Z`)           | No                           | Yes                                 | Yes                          |
| Height toggle (`Alt-H`) keeps query    | Yes                          | Yes                                 | Yes                          |
| tmux popup (`FCB_TMUX`)                | Yes                          | Yes                                 | Yes                          |
| Path title width, margin, `~`          | Yes                          | Yes                                 | Yes                          |
| Full path column and insertion         | Yes                          | Yes                                 | Yes                          |
| Help key                               | Header cheat sheet (`Alt-?`) | Help file in pager; optional header | Header cheat sheet (`Alt-?`) |

## Keys, plugins and tooling

| Feature                                     | classic (`main`)                          | plugins (`plugins`)    | classic-go (`go`)                         |
| ---                                         | ---                                       | ---                    | ---                                       |
| Remappable keys with empty to disable       | Yes (`FCB_BIND_*`)                        | Yes (`FCB_BIND_*`)     | Yes (`FCB_BIND_*`)                        |
| Shell toggle helpers                        | Yes (library)                             | Yes (library, recipes) | Yes (`--shell-init` helpers)              |
| Shell recipes (`fcb_git`, `fcb_use_plugin`) | No                                        | Yes                    | Yes (from `--shell-init`)                 |
| Leader keys (`FCB_LEADER`)                  | No                                        | Yes                    | Yes (`FCB_LEADER`, `FCB_LEADER_BINDINGS`) |
| In-session plugin switch (`Alt-p`)          | No                                        | Yes                    | Yes                                       |
| `rg` plugin options, preview, highlight     | No                                        | Yes                    | Yes (`bat` preview and fallback)          |
| `fcb-ctl` config get/set, checks            | Yes (separate script)                     | Yes (separate script)  | Yes, via `fcb --control`                  |
| Presets                                     | Yes (`fcb-ctl`, `presets/`)               | Yes                    | Yes (`--control preset NAME`; no files)   |
| Man pages                                   | `fzf-complete(7)`, `fcb(1)`, `fcb-ctl(1)` | Same                   | `fcb(1)` only                             |
| mdBook documentation                        | Root `docs/`                              | Root `docs/`           | `classic-go/docs/`, embedded in binary    |
| Go tests and fake-fzf tests                 | No (Bash tests)                           | No (Bash tests)        | Yes (`make test`, `make check`)           |

## Supported settings

| Setting group                             | classic (`main`) | plugins (`plugins`) | classic-go (`go`)      |
| ---                                       | ---              | ---                 | ---                    |
| Height, layout, border, tmux              | Yes              | Yes                 | Yes                    |
| Hidden, junk, exclude, gitignore, depth   | Yes              | Yes                 | Yes                    |
| Filter sets                               | Yes              | Yes                 | Yes                    |
| Custom source and filter pipeline         | Yes              | Yes (hooks)         | Yes                    |
| Kind filter, size column, dirs first      | Yes              | Yes                 | Yes                    |
| Preview and custom preview commands       | Yes              | Yes                 | Yes                    |
| Title path: width, margin, tilde, title   | Yes              | Yes                 | Yes                    |
| Full path display and insertion           | Yes              | Yes                 | Yes                    |
| Selection feedback                        | Yes              | Yes                 | Accepted; always shown |
| Bookmarks file and bookmark keys          | Yes              | Yes                 | Yes                    |
| All key bindings                          | Yes              | Yes                 | Yes                    |
| Built-in plugins and plugin switching     | No               | Yes                 | Yes                    |
| `rg` plugin options                       | No               | Yes                 | Yes                    |
| Named sources, leader keys, cursor memory | No               | Yes                 | Yes                    |
| Project config and loader options         | No               | Yes                 | Yes                    |
| Runtime gitignore toggle and preview zoom | Partial / No     | Yes                 | Yes                    |
| Sandboxed config parser                   | No               | No                  | Yes                    |

## Summary

Choose **classic** if you want the original Bash picker and `fcb-ctl` presets. Choose **plugins** if you want a Bash plugin system with external plugin files or preset files. Choose **classic-go** if you want one self-contained executable with the classic and plugin features, multiple start roots, a safe config reader, automatic config creation, `--control`, generated completion, and embedded documentation.
