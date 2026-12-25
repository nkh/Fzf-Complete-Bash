# Built-in plugins

Plugins are compiled into `fcb`. There are no plugin directories, scripts, or files to load. The built-in plugins are:

| Plugin | Description                                                             |
| ---    | ---                                                                     |
| `fs`   | Normal filesystem browser; the default                                  |
| `git`  | Lists tracked and untracked files from git, with a status column        |
| `rg`   | Runs `rg` (ripgrep) and lists matches with a syntax-highlighted preview |

## Choosing a plugin

There are four ways to choose a plugin:

1. One CLI run: `fcb --plugin git DIR...`
2. Configuration or environment: `FCB_PLUGIN=git` (or `FCB_PLUGIN=git`)
3. Saved default: `fcb --control plugin git` (or `fcb --control plugin rg fs` for an ordered switch list: `rg` starts and both can be switched during a session)
4. During a session: `Alt-Shift-P` picker or `Alt-p` cycle when `FCB_PLUGINS` is set

`FCB_PLUGIN` must be a built-in name. An unknown name on the CLI exits `2` with `fcb: unknown plugin: NAME`; on `--control plugin` it exits `1`. In the config file an unknown plugin falls back to the normal `fs` listing (the scan switch has no case for it).

### In-session switching

Set a list of plugins to cycle or pick from, in switch order:

```sh
FCB_PLUGINS='fs git rg'
```

`fcb --control plugin rg fs` writes `FCB_PLUGIN=rg` and `FCB_PLUGINS='rg fs'`. The first entry starts; `Alt-p` and `Alt-Shift-P` switch during the session without another `--control` call.

- `Alt-Shift-P` (`FCB_BIND_PLUGIN_PICKER`) opens a small fzf list with the names from `FCB_PLUGINS`. Choosing a name restarts the picker with that plugin.
- `Alt-p` (`FCB_BIND_PLUGIN_CYCLE`) switches to the next plugin in the list and restarts the picker. If the current plugin is not in the list, it starts at the first one.
- The query is kept across the restart, except when switching to `rg` with `FCB_RG_JUMP_CLEAR_QUERY=1` (default).
- `Alt-/` (`FCB_BIND_RG_JUMP`) switches from another plugin to `rg` and uses the current query as the ripgrep pattern, unless `FCB_RG_JUMP_CLEAR_QUERY=1` clears it.

These bindings exist only when `FCB_PLUGINS` is non-empty. The built-in names remain valid even if the list names other plugins.

### Shell recipes

`--shell-init` defines:

```sh
fcb_use_plugin NAME   # export FCB_PLUGIN=NAME
fcb_git               # same as fcb_use_plugin git
```

They print `fzf-complete: plugin NAME`. The exported variable wins over the config file.

## `fs` plugin

The default plugin. It uses a Go directory walk with:

- One or more start roots. Give several directories on the command line (`fcb DIR1 DIR2`) or list them in `FCB_START_ROOTS` (newline-separated). Command-line directories win. Displays use the longest matching root, and duplicate roots are listed once.
- `FCB_MAXDEPTH` / `SUBDIRS_DEPTH`, kind filter, hidden, junk, exclude, and filter sets
- `.gitignore` in each visited directory, including nested files and `!` exceptions, with the same `*`, `?`, `**`, anchoring, and directory-only rules that git uses
- `FCB_SOURCE` for a custom source command
- `FCB_FILTER` pipeline after discovery
- Sorting by `FCB_SORT_MODE`: `mtime` (default) or `alpha`, with directories first when `FCB_DIRS_FIRST=1`
- Runtime `.gitignore` toggle with `Alt-I`
- Cursor memory on descend and ascend

See [Listing and filters](listing.md).

## `git` plugin

Requires `git`. It runs `git ls-files` from each scan root and uses git's repository top level.

- Tracked files are always listed.
- Untracked files are listed when `FCB_GIT_UNTRACKED=1` (default). `Alt-U` (`FCB_BIND_GIT_UNTRACKED`) toggles this in the session.
- `.gitignore` filtering is on by default and follows git's own rules, including nested `.gitignore` files. `Alt-I` toggles it; when off, git shows ignored files with `!!`.
- Directories that contain listed files are added as entries. Their status is aggregated from the files inside: a tracked change wins, then `??`, then `!!`.
- `FCB_GIT_SHOW_STATUS=1` (default) shows a two-character status prefix from `git status --porcelain`, such as ` M`, `??`, or `A `. With `FCB_GIT_SHOW_CLEAN=0`, clean files are hidden.
- `FCB_GIT_SHOW_STATUS=0` hides the status prefix.
- Depth, hidden, prefix, `FCB_FILTER`, and sorting apply. `git` entries always display relative names in the list.

Outside a git repository the list is empty. Selected paths are the absolute file or directory paths.

## `rg` plugin

Requires `rg`. Set a starting pattern in `FCB_RG_PATTERN` or type it with `Alt-/` (`FCB_RG_BIND_PROMPT`). With the default `FCB_RG_PATTERN` empty, the plugin lists no matches until you enter a pattern.

All start roots are searched together (several CLI directories or `FCB_START_ROOTS`). Locations are shown relative to the longest matching root.

Search options:

| Variable                   | Default | Meaning                                                      |
| ---                        | ---     | ---                                                          |
| `FCB_RG_BIN`               | `rg`    | ripgrep binary                                               |
| `FCB_RG_PATTERN`           | empty   | starting pattern                                             |
| `FCB_RG_LIVE`              | `0`     | reload on each query change                                  |
| `FCB_RG_PATH`              | empty   | search this path instead of the default root                 |
| `FCB_RG_CASE`              | `smart` | `smart`, `sensitive`, or `insensitive`                       |
| `FCB_RG_FIXED`             | `0`     | fixed string search (`-F`)                                   |
| `FCB_RG_WORD`              | `0`     | whole word search (`-w`)                                     |
| `FCB_RG_GLOB`              | empty   | space-separated `-g` globs                                   |
| `FCB_RG_TYPE`              | empty   | file type (`-t`)                                             |
| `FCB_RG_HIDDEN`            | `0`     | search hidden files (`--hidden`)                             |
| `FCB_RG_NO_IGNORE`         | `0`     | ignore `.gitignore` (`--no-ignore`)                          |
| `FCB_RG_FOLLOW`            | `0`     | follow symlinks (`-L`)                                       |
| `FCB_RG_MULTILINE`         | `0`     | multiline search (`-U`)                                      |
| `FCB_RG_MAX_LINES`         | `0`     | max matches per file (`-m`)                                  |
| `FCB_RG_ONE_PER_FILE`      | `1`     | show one match per file; `0` shows all matches               |
| `FCB_RG_MAX_COLS`          | `240`   | max columns (0 disables)                                     |
| `FCB_RG_EXTRA_ARGS`        | empty   | extra `rg` arguments                                         |
| `FCB_RG_COLOR`             | `1`     | colour paths and preview text                                |
| `FCB_RG_COLUMN`            | `1`     | include the match column in the row location                 |
| `FCB_RG_RELATIVE`          | `1`     | show locations relative to the scan roots                    |
| `FCB_RG_DEDUPE`            | `1`     | drop duplicate path/line/column matches                      |
| `FCB_RG_PREVIEW_HIGHLIGHT` | `bat`   | use `bat`/`batcat` for syntax colour; another value skips it |
| `FCB_RG_BIND_ONE_PER_FILE` | `alt-o` | flip one match per file                                      |

Runtime keys in the `rg` plugin:

| Key      | Variable                    | Action                                             |
| ---      | ---                         | ---                                                |
| `Ctrl-R` | `FCB_RG_BIND_RELOAD`        | Reload with the current query                      |
| `Alt-/`  | `FCB_RG_BIND_PROMPT`        | Prompt for a new pattern on the terminal           |
| `Alt-V`  | `FCB_RG_BIND_PREVIEW`       | Toggle the preview                                 |
| `Alt-C`  | `FCB_RG_BIND_CONTEXT`       | Cycle preview context: 3, 6, 15, 30, then back     |
| `Alt-O`  | `FCB_RG_BIND_ONE_PER_FILE`  | Show one match per file or all matches, and reload |
| `Alt-I`  | `FCB_BIND_TOGGLE_GITIGNORE` | Toggle `.gitignore` filtering                      |

Rows show `location`, the matching line text, and an internal index. fzf searches the line text (`--nth=2`). The match highlight uses `FCB_MATCH_COLOR`.

On selection, the plugin prints one result per match:

| `FCB_RG_RESULT_FORMAT` | Output                       |
| ---                    | ---                          |
| `path` (default)       | `/abs/file` (no line number) |
| `path-line`            | `/abs/file:line`             |
| `path-line-column`     | `/abs/file:line:column`      |

Selected matches are inserted separated by one space in the Bash widget and printed one per line in CLI mode. The rg list shows one match per file at first; press `Alt-O` to flip between one match per file and all matches during a session.

`FCB_RG_SEPARATOR` changes the `:` separator. The preview shows the file around the match line, centres the match, and uses `bat` or `batcat` with syntax colours and `--highlight-line` when available. Without `bat`, it falls back to a built-in syntax highlighter with a `> ` marker. The context falls back to `FCB_RG_PREVIEW_CONTEXT` lines around the match. `FCB_RG_PREVIEW_WINDOW` defaults to `down:50%:wrap` and `FCB_RG_PREVIEW=0` starts with the preview hidden. `FCB_RG_INFO=0` hides the info command. The prompt reads `rg: <pattern> (<count>)` (plus a status message when `rg` is missing or fails).

`FCB_RG_LIVE=1` disables fzf search and reloads matches on each query change. `FCB_RG_JUMP_CLEAR_QUERY=1` makes `Alt-/` jump without keeping the typed query.

## Named sources with plugins

Named sources work with `fs` and `git`. When a named source is active, it replaces the plugin's normal discovery; use `Alt-O`, `Alt-C`, or `Alt-Shift-C` to switch back to the plugin. The `rg` plugin does not use named sources. See [Named sources, leader keys and project config](sources.md).
