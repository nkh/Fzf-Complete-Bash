# Configuration

The default config file path is:

```text
${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config
```

If the file is missing, `fcb` creates it from a built-in template. The template lists every setting as a comment, so defaults stay active until you uncomment or edit a line.

`FCB_CONFIG` changes the path. Its value may be a colon-separated list of files; they are read in order and later files override earlier ones. The first file is the one created when missing and the one changed by `--control set`.

`fcb -c FILE` or `fcb --config FILE` uses one file for that CLI run. It does not affect the Bash widget; set `FCB_CONFIG` for the widget.

The config is read again on each picker open, so edits apply on the next `Ctrl-F`. The priority is:

1. `FCB_*` environment variables (and non-exported shell variables set before `Ctrl-F`, through the `--shell-init` wrapper)
2. project config `.fcb.conf` in the target directory
3. user config files
4. built-in defaults

Environment switches for project config are applied before project config is read, then all environment variables are applied again so the environment always wins. `FCB_CONFIG` itself is used only to find files.

## Option names

All settings use the `FCB_*` prefix in the config file, in the environment, and in `--control get/set`: `FCB_PLUGIN`, `FCB_SOURCES_foo`, and so on. The `--control get` output uses the same names.

## Project config

With `FCB_PROJECT_CONFIG=1` (default), `fcb` reads `FCB_PROJECT_CONFIG_FILE` (default `.fcb.conf`) from the target directory. Set `FCB_PROJECT_CONFIG_ROOT=1` to search parent directories too, stopping at the first match. Set `FCB_PROJECT_CONFIG=0` to disable project files. See [Named sources, leader keys and project config](sources.md).

## Config file format

This port reads Bash-style assignments without running shell code. It supports:

- `FCB_KEY=value` and the `export` form
- single quotes, double quotes, and unquoted values without spaces, commas, or globs
- trailing comments after whitespace (`# ...`)
- `~` at the start of a value, `$VAR`, `${VAR}`, `${VAR:-default}`, `${VAR-default}`, and `$((integer arithmetic))`
- `+`, `-`, `*`, `/`, parentheses, and integer variables in arithmetic
- dynamic `FCB_FILTER_SET_<name>` and `FCB_SOURCES_<name>` variables

Blank lines, comment lines, and other lines that are not option assignments are ignored.

The parser does not run commands, subshells, loops, or arbitrary Bash syntax. For logic, use environment variables or a custom source, filter, named source, or preview command.

Legacy unquoted values with spaces, commas, or glob characters are rejected with a `quote it` error that names the file and line. Malformed option assignments and unbalanced parentheses fail with `invalid Bash syntax`. A directory in place of the config file, or an unreadable file, fails with `config is not readable`.

Errors are printed as `fcb: ...` for the CLI and `fzf-complete: failed to load config: ...` for the widget. The CLI exits `1`; the widget exits `0` without changing the command line.

Example config:

```sh
FCB_HEIGHT='15'
FCB_SHOW_SIZE=1
FCB_JUNK='.git node_modules .cache'
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
FCB_FILTER_SETS_ACTIVE='web'
FCB_BOOKMARKS="$HOME/.local/share/fzf-complete/bookmarks"
```

## Variables

### Listing and discovery

| Variable                 | Default             | Meaning                                                                                            |
| ---                      | ---                 | ---                                                                                                |
| `FCB_HEIGHT`             | `--height=50%`      | fzf height in lines or percent, with or without `--height=`                                        |
| `FCB_LAYOUT`             | `reverse`           | fzf layout                                                                                         |
| `FCB_BORDER`             | `0`                 | draw a border                                                                                      |
| `FCB_TMUX`               | `0`                 | open an fzf popup when inside tmux                                                                 |
| `FCB_TMUX_OPTS`          | `-p 80%,60%`        | popup size; `-p W,H` or `--tmux=...`                                                               |
| `FCB_SHOW_HIDDEN`        | `1`                 | list dotfiles; `0` prunes them unless the typed prefix starts with `.`                             |
| `FCB_MAXDEPTH`           | `1`                 | scan depth when deep scan is off                                                                   |
| `FCB_SCAN_SUBDIRS`       | `0`                 | start with deep scan on                                                                            |
| `FCB_SUBDIRS_DEPTH`      | `5`                 | scan depth when deep scan is on                                                                    |
| `FCB_FIND_TYPE`          | `fdl`               | letters to keep: `f` file, `d` directory, `l` symlink, `p`, `s`, `c`, `b`; `fdl` keeps those three |
| `FCB_DIRS_FIRST`         | `1`                 | sort directories before other entries                                                              |
| `FCB_SORT_MODE`          | `mtime`             | sort mode for `fs` and `git`: `mtime` (newest first) or `alpha`                                    |
| `FCB_COLOR`              | `1`                 | colour the name column with `lscolors` when present                                                |
| `FCB_MATCH_COLOR`        | `#FE9F14`           | fzf match highlight colour                                                                         |
| `FCB_IGNORE_JUNK`        | `1`                 | prune junk names                                                                                   |
| `FCB_JUNK`               | `.git node_modules` | space-separated junk names                                                                         |
| `FCB_EXCLUDE`            | empty               | extra prune globs, space-separated                                                                 |
| `FCB_GITIGNORE`          | `1`                 | prune by `.gitignore` in every dir, with `**`, anchors, `!`; `Alt-I` toggles                       |
| `FCB_FILTER`             | empty               | shell command that filters paths from stdin to stdout                                              |
| `FCB_SOURCE`             | empty               | shell command that replaces discovery in `fs`                                                      |
| `FCB_SOURCE_TOGGLE`      | empty               | source toggled by `Alt-s`; empty means the first named source                                      |
| `FCB_SOURCES_<name>`     | —                   | named source shell command                                                                         |
| `FCB_FILTER_SETS_ACTIVE` | empty               | active named filter sets at start                                                                  |
| `FCB_FILTER_SET_<name>`  | —                   | comma-separated globs for a named set                                                              |
| `FCB_KIND_FILTER`        | `all`               | starting lens: `all`, `dirs`, or `files`                                                           |

### Plugins

| Variable                   | Default         | Meaning                                                                         |
| ---                        | ---             | ---                                                                             |
| `FCB_PLUGIN`               | `fs`            | `fs`, `git`, or `rg`                                                            |
| `FCB_PLUGINS`              | empty           | space-separated plugins for `Alt-p` and `Alt-Shift-P`; `plugin rg fs` sets both |
| `FCB_START_ROOTS`          | empty           | newline-separated directories to scan when no CLI directory is given            |
| `FCB_BIND_PLUGIN_CYCLE`    | `alt-p`         | cycle plugins                                                                   |
| `FCB_BIND_PLUGIN_PICKER`   | `alt-P`         | plugin picker                                                                   |
| `FCB_BIND_RG_JUMP`         | `alt-/`         | jump to `rg` with the current query                                             |
| `FCB_GIT_UNTRACKED`        | `1`             | list untracked files; `Alt-U` toggles                                           |
| `FCB_GIT_SHOW_STATUS`      | `1`             | show git status prefixes                                                        |
| `FCB_GIT_SHOW_CLEAN`       | `1`             | show clean files in git status mode                                             |
| `FCB_RG_PATTERN`           | empty           | starting ripgrep pattern                                                        |
| `FCB_RG_LIVE`              | `0`             | reload on query change                                                          |
| `FCB_RG_PATH`              | empty           | search path override                                                            |
| `FCB_RG_CASE`              | `smart`         | `smart`, `sensitive`, or `insensitive`                                          |
| `FCB_RG_FIXED`             | `0`             | fixed string search                                                             |
| `FCB_RG_WORD`              | `0`             | whole word search                                                               |
| `FCB_RG_GLOB`              | empty           | space-separated `-g` globs                                                      |
| `FCB_RG_TYPE`              | empty           | file type filter                                                                |
| `FCB_RG_HIDDEN`            | `0`             | include hidden files                                                            |
| `FCB_RG_NO_IGNORE`         | `0`             | ignore `.gitignore`                                                             |
| `FCB_RG_FOLLOW`            | `0`             | follow symlinks                                                                 |
| `FCB_RG_MULTILINE`         | `0`             | multiline search                                                                |
| `FCB_RG_MAX_LINES`         | `0`             | max matches per file; 0 means no limit                                          |
| `FCB_RG_ONE_PER_FILE`      | `1`             | show one match per file; `0` shows all; `Alt-O` flips during a session          |
| `FCB_RG_MAX_COLS`          | `240`           | max columns; 0 disables                                                         |
| `FCB_RG_EXTRA_ARGS`        | empty           | extra arguments for `rg`                                                        |
| `FCB_RG_BIN`               | `rg`            | ripgrep binary                                                                  |
| `FCB_RG_COLOR`             | `1`             | accepted for compatibility                                                      |
| `FCB_RG_COLUMN`            | `1`             | include match column in the row location                                        |
| `FCB_RG_RELATIVE`          | `1`             | show relative locations                                                         |
| `FCB_RG_RESULT_FORMAT`     | `path`          | `path` (file path only), `path-line`, or `path-line-column`                     |
| `FCB_RG_SEPARATOR`         | `:`             | separator for result formatting                                                 |
| `FCB_RG_DEDUPE`            | `1`             | drop duplicate matches                                                          |
| `FCB_RG_PREVIEW`           | `1`             | preview visible at start                                                        |
| `FCB_RG_PREVIEW_WINDOW`    | `down:50%:wrap` | preview window                                                                  |
| `FCB_RG_PREVIEW_CONTEXT`   | `10`            | initial preview context lines; `Alt-C` cycles                                   |
| `FCB_RG_PREVIEW_HIGHLIGHT` | `bat`           | use `bat`/`batcat` for syntax colour in the preview; another value skips it     |
| `FCB_RG_INFO`              | `1`             | show the info command                                                           |
| `FCB_RG_JUMP_CLEAR_QUERY`  | `1`             | clear the query when jumping to `rg`                                            |
| `FCB_RG_BIND_RELOAD`       | `ctrl-r`        | reload binding                                                                  |
| `FCB_RG_BIND_PROMPT`       | `alt-/`         | pattern prompt binding                                                          |
| `FCB_RG_BIND_PREVIEW`      | `alt-v`         | toggle preview binding                                                          |
| `FCB_RG_BIND_CONTEXT`      | `alt-c`         | cycle context binding                                                           |
| `FCB_RG_BIND_ONE_PER_FILE` | `alt-o`         | show one match per file or all matches and reload                               |

### Leader keys and project config

| Variable                  | Default     | Meaning                                |
| ---                       | ---         | ---                                    |
| `FCB_LEADER`              | empty       | leader prefix key, for example `alt-g` |
| `FCB_LEADER_BINDINGS`     | empty       | `key=action; key=action` list          |
| `FCB_PROJECT_CONFIG`      | `1`         | read the project config file           |
| `FCB_PROJECT_CONFIG_FILE` | `.fcb.conf` | project config file name               |
| `FCB_PROJECT_CONFIG_ROOT` | `0`         | search parent directories              |

### Display and insertion

| Variable                 | Default | Meaning                                                                          |
| ---                      | ---     | ---                                                                              |
| `FCB_SHOW_SIZE`          | `0`     | show the size column                                                             |
| `FCB_SHOW_TITLE`         | `1`     | show the current path in the info line                                           |
| `FCB_SHOW_FULL_PATH`     | `0`     | show full paths in the name column                                               |
| `FCB_INSERT_FULL_PATH`   | `0`     | always insert absolute paths                                                     |
| `FCB_PATH_WIDTH`         | `auto`  | title width: `auto` or a number                                                  |
| `FCB_PATH_MARGIN`        | `24`    | width margin for `auto`                                                          |
| `FCB_PATH_TILDE`         | `1`     | show `$HOME` as `~` in the title                                                 |
| `FCB_SELECTION_FEEDBACK` | `1`     | accepted for compatibility; the picker always shows the selection count and size |
| `FCB_HELP`               | empty   | extra header text; empty hides it                                                |

### Preview, navigation and bookmarks

| Variable                  | Default                                                   | Meaning                                       |
| ---                       | ---                                                       | ---                                           |
| `FCB_PREVIEW`             | `1`                                                       | preview visible at start                      |
| `FCB_PREVIEW_FILE`        | empty                                                     | custom text preview, `{}` or `$1` is the path |
| `FCB_PREVIEW_DIR`         | empty                                                     | custom directory preview                      |
| `FCB_PREVIEW_BINARY`      | empty                                                     | custom binary preview                         |
| `FCB_PREVIEW_ZOOM_WINDOW` | `right:85%:wrap`                                          | preview window when zoomed                    |
| `FCB_BIND_FLIP_PREVIEW`   | `alt-X`                                                   | flip the preview between side and bottom      |
| `FCB_NAVIGATION`          | `1`                                                       | enable `Right`/`Left` navigation              |
| `FCB_BOOKMARKS`           | `${XDG_DATA_HOME:-~/.local/share}/fzf-complete/bookmarks` | bookmark file path                            |

### Bindings

All `FCB_BIND_*` and `FCB_RG_BIND_*` variables are listed in [Keys and bindings](keys.md). Set one to an empty value to disable that binding.

## Environment and shell variables

Exported `FCB_*` variables override the config file. With the `--shell-init` wrapper, shell variables that are not exported also override the file: the wrapper collects every `FCB_*` shell variable with `compgen -v` and passes it to the binary with `env`.
