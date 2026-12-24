# Configuration

The config file is Bash. The default path is:

```text
${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config
```

An uninstalled clone uses this same user config path. The clone's `fcb-complete.conf` is only the shipped template; see [Try without installing](try-it.md).

Set `FCB_CONFIG` to use another file. `FCB_CONFIG` can also hold colon-separated files, loaded from left to right. `fcb -c FILE` and `fcb --config FILE` can be repeated to load one or more config files for that picker only. `fcb-ctl -f FILE` and `--config-file FILE` can also be repeated for read commands. Use `fcb-ctl config` to edit the main config and `fcb-ctl get` to print the effective values.

A `FCB_CONFIG` value that names the shipped template is ignored for writes and when the user config exists. `fcb-ctl set`, `plugin`, and `preset` always write the user config unless `-f FILE` is given. No command writes the clone template.

## Load order

Core has no built-in defaults and no config checks. The shipped template `fcb-complete.conf` holds the core defaults. It selects one plugin and sources one entry file for that plugin. It also sources one preset file from the config directory.

The template first loads the preset file selected by `FCB_PRESET_FILE`:

```sh
_fcb_config_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)
FCB_PRESET_FILE=${FCB_PRESET_FILE:-default}
if [[ -n $FCB_PRESET_FILE && -r "$_fcb_config_dir/$FCB_PRESET_FILE" ]]; then
    source "$_fcb_config_dir/$FCB_PRESET_FILE"
elif [[ -n $FCB_PRESET_FILE && -r "$_fcb_config_dir/presets/$FCB_PRESET_FILE" ]]; then
    source "$_fcb_config_dir/presets/$FCB_PRESET_FILE"
fi
unset _fcb_config_dir
```

The preset file name is a file in the config directory. `fcb-ctl preset size-and-dirs` points `FCB_PRESET_FILE` to file `size-and-dirs`. `fcb-ctl preset default` points it back to `default`. `fcb-ctl presets` lists the files.

The template then selects the plugin and sources its entry file:

```sh
FCB_PLUGIN=${FCB_PLUGIN:-fs}

if [[ -n $FCB_BIN && $FCB_BIN == */scripts ]]; then
    _fcb_plugins_dir=${FCB_BIN%/scripts}/plugins
elif [[ -n $FCB_BIN ]]; then
    _fcb_plugins_dir=$FCB_BIN/../plugins
else
    _fcb_plugins_dir=''
fi

if [[ -n $_fcb_plugins_dir && $FCB_PLUGIN =~ ^[A-Za-z0-9_.-]+$ &&
      $FCB_PLUGIN != . && $FCB_PLUGIN != .. &&
      -d "$_fcb_plugins_dir/$FCB_PLUGIN" ]]; then
    _fcb_plugin_dir="$_fcb_plugins_dir/$FCB_PLUGIN"
elif [[ -d $FCB_PLUGIN ]]; then
    _fcb_plugin_dir=$(cd -- "$FCB_PLUGIN" && pwd)
else
    _fcb_plugin_dir="${_fcb_plugins_dir:+$_fcb_plugins_dir/}$FCB_PLUGIN"
fi

_fcb_plugin_entry="$_fcb_plugin_dir/fcb-${_fcb_plugin_dir##*/}.conf"
if [[ ! -f $_fcb_plugin_entry ]]; then
    _fcb_plugin_candidates=("$_fcb_plugin_dir"/fcb-*.conf)
    (( ${#_fcb_plugin_candidates[@]} == 1 )) &&
        _fcb_plugin_entry=${_fcb_plugin_candidates[0]}
fi
source "$_fcb_plugin_entry"
```

A plugin is a name under `$FCB_BIN/../plugins` (or `${FCB_BIN%/scripts}/plugins`) or any directory path. The entry file name is `fcb-<name>.conf`; when a directory has no matching entry, the template uses its single `fcb-*.conf` file. The entry file resolves its own directory with `BASH_SOURCE[0]`, so a plugin works from any directory. It sources the plugin defaults file and any other files it needs, then sets the `FCB_*` variables that core uses.

- Filesystem plugin entry: `plugins/fs/fcb-fs.conf`. It sources `fcb-fs-defaults.bash`, sets `FCB_FS_DIR`, and sets the hooks, preview option, info option, and help file.
- Git plugin entry: `plugins/git/fcb-git.conf`. It sources the fs entry (sibling `../fs` or `$FCB_BIN/../plugins/fs`) and `fcb-git-defaults.bash`, then replaces `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS`.

Environment variables win over all config files on every load. This includes variables exported before core is sourced, and variables exported or changed later in the shell: core reads them again at the start of each Ctrl-F and each `fcb` run. A leading assignment on the command line (`FCB_COLOR=0 FCB_PALETTE=high-contrast vim file` then Ctrl-F) applies to that one completion only. Among config files, a later assignment wins. In the shipped template, the preset file is sourced first, then the plugin entry, then the core defaults, then any lines you add. The core defaults use `: "${VAR=value}"`, so a value from the preset file or the environment wins.

The core loader `_fcb_load_config` does these things:

1. On the first load, it records the `FCB_*` variables that are set in the shell environment. It skips the context variables `FCB_BIN`, `FCB_CWD`, `FCB_INITIAL_QUERY`, `FCB_LINE`, `FCB_MODE`, `FCB_POINT`, `FCB_SESSION_DIR`, `FCB_WORD`, and `FCB_CONFIG`.
2. Before each widget or CLI run, `_fcb_sync_env_overrides` also records `FCB_*` variables that were exported or changed in the shell since the previous load, and drops overrides that were unset. Leading assignments on the command line are recorded the same way for that completion.
3. On each load, it removes the config variables loaded by the previous load, except the recorded overrides and context variables.
4. It sources each file in the colon-separated `FCB_CONFIG` list from left to right, then the project config file when enabled. The config may use shell syntax.
5. It restores the core context variables, then restores and exports the recorded environment overrides.

Core exports the loaded config and context variables to hooks and helpers during a picker session. Config values are not left exported in the shell environment, so child commands such as `fcb-ctl` read the current config file.

The config is reloaded on every Ctrl-F. Edits apply on the next picker open, unless an exported or command-line `FCB_*` variable overrides that setting. To drop a shell override, use `unset FCB_NAME`; the config value then applies again. Core caches the fzf option string in the shell and rebuilds it when any `FCB_*` value outside the context variables changes. A plugin switch and a config edit that changes an option value both rebuild it.

### Setting variables on the command line

There are three ways to override a setting for one run:

```sh
# 1. Typed on the Bash command line before the command word.
#    Applies to the next Ctrl-F only, then the old value returns.
FCB_COLOR=0 FCB_PALETTE=high-contrast vim src/<Ctrl-F>
FCB_JUNK='.git node_modules build' vim src/fi<Ctrl-F>

# 2. Exported in the current shell. Applies to every Ctrl-F until unset.
export FCB_JUNK='.git node_modules build'
unset FCB_JUNK

# 3. Prefix on a CLI call. Applies to that fcb process only.
FCB_EXCLUDE='*.log build' fcb ~/repo
```

Leading assignments must start at the beginning of the command line and must be `FCB_*` names. They are not run as shell commands by the picker; the widget only reads their values for that completion. If the same name is also exported, the leading assignment wins for that completion. Variables that are not `FCB_*` are ignored by the widget. Use quotes for values with spaces or globs. With `fcb-ctl`, `-v KEY=VALUE` sets the same kind of one-command override (see [fcb-ctl](fcb-ctl.md)).

Because the file is sourced, use shell syntax when it helps:

```sh
FCB_JUNK='.git node_modules .cache'
FCB_SUBDIRS_DEPTH=$((2 + 3))
```

Quote values that contain spaces, commas, or globs:

```sh
FCB_TMUX_OPTS='--tmux=80%,60%'
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
```

## Project config

For one project, put a `.fcb.conf` file in the project directory. It is a normal Bash config file with the same `FCB_*` rules. Core looks for it in `FCB_CWD` (the widget directory or the `fcb` target directory) and reads it after the user config files. Project values override user settings for that project. Environment variables set before core is sourced still win.

| Variable                  | Default     | Meaning                                                     |
| ---                       | ---         | ---                                                         |
| `FCB_PROJECT_CONFIG`      | `1`         | set to `0` to disable project files                         |
| `FCB_PROJECT_CONFIG_FILE` | `.fcb.conf` | project file name to look for                               |
| `FCB_PROJECT_CONFIG_ROOT` | `0`         | set to `1` to walk parent directories until a file is found |

A missing project file is not an error. If the file has a syntax error, core prints one warning with the file path and line and keeps the user settings. A project file can run shell code, just like the user config. Do not open the picker in an untrusted directory unless `FCB_PROJECT_CONFIG=0` is set.

```sh
# in <project>/.fcb.conf
FCB_JUNK='.git node_modules build'
FCB_PLUGIN=git
FCB_GIT_SHOW_STATUS=1
```

The picker session keeps the project file from `FCB_CWD`; navigation inside the picker does not reload it.

## Presets

Presets are files in the config directory. Each file contains settings to load. `fcb-ctl preset NAME` changes the `FCB_PRESET_FILE` line in the general config to `NAME`. The next picker open loads that file. See [fcb-ctl](fcb-ctl.md) for the shipped preset list.

```sh
fcb-ctl preset size-and-dirs
```

## Config checks

Core does not check the config at startup. Run:

```sh
fcb-ctl check-config
```

The checker lives in `scripts/lib/fcb-config.bash`. It checks the user config, the bundled `plugins/fs/fcb-fs.conf`, and the selected plugin entry file (by name or directory path) for Bash syntax and unquoted shell metacharacters. It then loads the effective config and checks the required core variables. A missing or empty required core variable is an error. Each error names the file and line or the variable.

`fcb-ctl set KEY VALUE` and `fcb-ctl plugin NAME|DIR...` create the user config from the template when it is missing. With `-f FILE` or `--config-file FILE`, they work on `FILE` instead.

## Core variables

fzf option variables hold complete fzf options in direct fzf option syntax. Core appends each value to the fzf option string as is.

| Variable                 | Default                           | Meaning                                                                               |
| ---                      | ---                               | ---                                                                                   |
| `FCB_PLUGIN`             | `fs`                              | plugin name under `plugins/` or a plugin directory path                               |
| `FCB_PRESET_FILE`        | `default`                         | preset file name in the config directory to load                                      |
| `FCB_BIND_KEY`           | `\C-f`                            | Bash key bound to the widget                                                          |
| `FCB_FZF_OPTS`           | `--ansi --no-sort`                | base fzf options                                                                      |
| `FCB_FZF_OPTS_EXTRA`     | empty                             | extra fzf options set by plugins, for example `--disabled`                            |
| `FCB_MATCH_COLOR`        | `#FE9F14`                         | fzf highlight colour for matched text, for `hl` and `hl+`; empty uses the fzf default |
| `FCB_LAYOUT`             | `--layout=reverse`                | fzf layout option                                                                     |
| `FCB_BORDER`             | empty                             | set to `--border` to draw a border                                                    |
| `FCB_HEIGHT`             | `--height=50%`                    | normal fzf height option                                                              |
| `FCB_TMUX_OPTS`          | empty                             | tmux popup option, for example `--tmux=80%,60%`                                       |
| `FCB_PREVIEW`            | `--preview-window=right:65%:wrap` | preview window option; add `:hidden` to start hidden                                  |
| `FCB_HELP`               | `$FCB_BIN/../plugins/fs/fcb-help` | help file opened by the help key                                                      |
| `FCB_HELP_INLINE`        | `0`                               | set to `1` to also show the help text as an fzf header                                |
| `FCB_HELP_PAGER`         | `less`                            | pager command for the help key                                                        |
| `FCB_BIND_HELP`          | `alt-?`                           | help key                                                                              |
| `FCB_BIND_TOGGLE_HEIGHT` | `alt-h`                           | height toggle key                                                                     |
| `FCB_BIND_FLIP_PREVIEW`  | `alt-X`                           | flip the preview between side and bottom                                              |
| `FCB_PLUGINS`            | empty                             | space-separated plugin names or directories for in-session switching, in switch order |
| `FCB_BIND_PLUGIN_CYCLE`  | `alt-p`                           | cycle through `FCB_PLUGINS`                                                           |
| `FCB_BIND_PLUGIN_PICKER` | `alt-P`                           | pick a plugin from `FCB_PLUGINS`                                                      |

The filesystem plugin entry sets `FCB_HELP`. Leave it empty to disable the help key. By default the help opens in a pager; set `FCB_HELP_INLINE=1` to also show it inline as a header.

Each plugin entry also sets a directory variable for its own files: `FCB_FS_DIR`, `FCB_FD_DIR`, `FCB_RG_DIR`, or `FCB_TEMPLATE_DIR`. The git plugin uses `FCB_FS_DIR` to find the shared filesystem helpers and does not set a directory variable of its own. Other plugins read these variables to find the bundled helpers, so do not unset them in the config.

## Hooks

A hook is a command. Core runs the command directly, with no extra shell wrapper. An empty value disables the hook. The selected plugin entry sets the default values.

| Variable              | Default                                                      | Meaning                                        |
| ---                   | ---                                                          | ---                                            |
| `FCB_SOURCE`          | `$FCB_BIN/../plugins/fs/fcb-source-fs`                       | prints 3-field records                         |
| `FCB_FILTER`          | `$FCB_BIN/../plugins/fs/fcb-filter-fs`                       | transforms records on stdin                    |
| `FCB_RESULT`          | `$FCB_BIN/../plugins/fs/fcb-result-fs`                       | reads field 2 values and prints insertion text |
| `FCB_BINDINGS`        | `$FCB_BIN/../plugins/fs/fcb-bindings-fs`                     | prints `key<TAB>action<TAB>label` lines        |
| `FCB_PREVIEW_COMMAND` | `--preview "$FCB_BIN/../plugins/fs/fcb-preview {1} {2} {3}"` | complete fzf `--preview` option                |
| `FCB_INFO_COMMAND`    | `--info-command "$FCB_BIN/../plugins/fs/fcb-info"`           | complete fzf `--info-command` option           |

A hook value may contain a command path and arguments, for example `$FCB_BIN/../plugins/fs/fcb-preview {1} {2} {3}`. It must be a command, not a shell pipeline or compound statement. Put shell logic in a script.

Use `fcb-ctl plugin <name>` or `fcb-ctl plugin <dir>` to write `FCB_PLUGIN` and `FCB_PLUGINS` into the core config file. Give several plugins to make an ordered switch list, for example `fcb-ctl plugin rg fs`: the first plugin starts, and both can be switched during the picker session with `Alt-p` or `Alt-Shift-P`. With one plugin other than `fs`, `Alt-p` switches between that plugin and `fs`. To use a plugin for one command line, put `FCB_PLUGIN=NAME` before the command:

```sh
FCB_PLUGIN=git vim src/<Ctrl-F>
```

## Filesystem plugin variables

The filesystem plugin defaults live in `plugins/fs/fcb-fs-defaults.bash`. Each helper sources that file, so defaults also work when a helper runs alone. The filesystem entry sets `FCB_FS_DIR` to its own directory; other plugins use it to find the fs helpers.

### Listing

| Variable                 | Default             | Meaning                                                                                       |
| ---                      | ---                 | ---                                                                                           |
| `FCB_SHOW_HIDDEN`        | `1`                 | list dotfiles; `0` prunes them unless the prefix starts with `.` or is a glob                 |
| `FCB_MAXDEPTH`           | `1`                 | depth when deep scan is off                                                                   |
| `FCB_SCAN_SUBDIRS`       | `0`                 | start with deep scan                                                                          |
| `FCB_SUBDIRS_DEPTH`      | `5`                 | depth when deep scan is on                                                                    |
| `FCB_FIND_TYPE`          | `fdl`               | letters `f`, `d`, `l`; `fdl` adds no type predicate                                           |
| `FCB_IGNORE_JUNK`        | `1`                 | prune junk names in find                                                                      |
| `FCB_JUNK`               | `.git node_modules` | space-separated junk name patterns; active when `FCB_IGNORE_JUNK=1`                           |
| `FCB_EXCLUDE`            | empty               | extra space-separated prune patterns; always active                                           |
| `FCB_GITIGNORE`          | `1`                 | honor `.gitignore` in all modes; `0` disables it; `Alt-I` toggles per session; `!` rules kept |
| `FCB_FILTER_SETS_ACTIVE` | empty               | space-separated names of named filter sets active at startup                                  |
| `FCB_FILTER_SET_<name>`  | —                   | comma-separated prune globs for one named filter set                                          |

#### Junk, exclude, and named filter sets

The filesystem (`fs`) and `fd` sources prune entries while they scan. All three variables below add exclude patterns. They do not change the list after it is built; the effect is the same on the first listing and after `Alt-.` / `Alt-D` / `Alt-I` reloads. The `git` and `rg` plugins use their own file lists and do not read these three variables.

**`FCB_JUNK`** is a space-separated list of names or shell globs. A pattern without `/` matches the entry name (the last path component) and prunes that entry and its subtree. It is active only while `FCB_IGNORE_JUNK=1` (the default). The default value is `.git node_modules`. Set `FCB_IGNORE_JUNK=0` to ignore `FCB_JUNK`; set `FCB_JUNK=''` to keep junk pruning on but define no junk names.

```sh
FCB_JUNK='.git node_modules .cache *.tmp build'
FCB_IGNORE_JUNK=0          # keep everything, including .git and node_modules
```

**`FCB_EXCLUDE`** is also space-separated and is always active, even when `FCB_IGNORE_JUNK=0`. A pattern with `/` is matched against the entry path; a pattern without `/` matches the entry name. Use quotes around the whole value so the shell does not expand the globs.

```sh
FCB_EXCLUDE='*.log *.min.js dist'          # names and globs
FCB_EXCLUDE='src/generated build/*.tmp'    # patterns containing /
```

**Named filter sets** are extra exclude lists that you switch on and off with `Alt-E` (`FCB_BIND_SETS_CYCLE`). Define one variable per set, named `FCB_FILTER_SET_<name>`, in the config file or before the picker opens. The suffix `<name>` must be a valid shell name (letters, digits, underscore). Its value is a comma-separated list of globs; spaces around commas are trimmed. As with `FCB_EXCLUDE`, a pattern containing `/` matches the path and any other pattern matches the entry name.

```sh
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
FCB_FILTER_SET_docs='*.pdf, *.docx, site/'
```

**`FCB_FILTER_SETS_ACTIVE`** lists the set names that start active, separated by spaces. Unknown names are ignored. It sets the state at the start of each picker session; changes made with `Alt-E` last for that session only and do not change the config or the next Ctrl-F.

```sh
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
FCB_FILTER_SET_docs='*.pdf, *.docx, site/'
FCB_FILTER_SETS_ACTIVE='web'      # start with the web list active
```

`Alt-E` (by default) cycles through all defined `FCB_FILTER_SET_*` names in alphabetical order. Active sets add together. Each press adds the next inactive set; after every set is active, the next press clears the list back to none. For example, with sets `docs` and `web`, the states are: none -> `docs` -> `docs web` -> none. If `FCB_FILTER_SETS_ACTIVE='web'` at startup, the first press adds `docs` (all active) and the next clears both. Each press reloads the list and moves to the first entry. Set `FCB_BIND_SETS_CYCLE=''` to disable the key. The binding exists only when at least one `FCB_FILTER_SET_*` variable is defined.

```sh
# start the picker with web and docs active, switching both off with one Alt-E
FCB_FILTER_SETS_ACTIVE='web docs' vim src/<Ctrl-F>

# CLI: exclude build output for this run only
FCB_EXCLUDE='build *.log' fcb ~/project
```

All three settings work as command-line prefixes: `FCB_JUNK=...`, `FCB_EXCLUDE=...`, `FCB_FILTER_SET_web=...`, and `FCB_FILTER_SETS_ACTIVE=web` before a command, or exported in the shell. They also override config values for CLI calls such as `FCB_EXCLUDE='build' fcb DIR`.

### Display and insertion

| Variable               | Default   | Meaning                                                                                                 |
| ---                    | ---       | ---                                                                                                     |
| `FCB_DIRS_FIRST`       | `1`       | sort directories before files                                                                           |
| `FCB_SORT_MODE`        | `mtime`   | `mtime` for the fs plugin; the fd plugin defaults to `alpha`                                            |
| `FCB_COLOR`            | `1`       | colour the name column with lscolors                                                                    |
| `FCB_FORCE_COLOR`      | `0`       | set to `1` to force colour even when `NO_COLOR` or `TERM=dumb` is set (also keeps colour in fzf)        |
| `FCB_PALETTE`          | `default` | `default` or `high-contrast` status colours                                                             |
| `NO_COLOR`             | unset     | any non-empty value (including `0`) disables colour, including fzf colours; unset or empty keeps colour |
| `FCB_ASCII`            | `0`       | set to `1` for ASCII punctuation (`...`, `\|`)                                                          |
| `FCB_FOOTER_SEPARATOR` | empty     | custom info separator; empty uses ` · ` or `\|` with `FCB_ASCII=1`                                      |
| `FCB_KIND_FILTER`      | `all`     | start lens: `all`, `dirs`, or `files`                                                                   |
| `FCB_SHOW_SIZE`        | `0`       | show the size column                                                                                    |
| `FCB_SHOW_TITLE`       | `1`       | show the path in the info line                                                                          |
| `FCB_SHOW_FULL_PATH`   | `0`       | show full paths in the name column                                                                      |
| `FCB_INSERT_FULL_PATH` | `0`       | always insert absolute paths                                                                            |
| `FCB_PATH_WIDTH`       | `auto`    | title max width: `auto` or a number                                                                     |
| `FCB_PATH_MARGIN`      | `24`      | reserved columns when width is auto; auto width also accounts for a right-side preview pane             |
| `FCB_PATH_TILDE`       | `1`       | map `$HOME` to `~` in the title                                                                         |

The info helper uses the real fzf width (`FZF_COLUMNS`) and subtracts the other info items (counts, picked count and size, status) before shortening the title. A long current directory therefore keeps the picked count and size visible inside the left pane.

### Status colours

The git status column uses these five colour variables. The filesystem defaults set them from `FCB_PALETTE`:

| Variable                   | `default`           | `high-contrast`            | Meaning                   |
| ---                        | ---                 | ---                        | ---                       |
| `FCB_STATUS_COLOR_CLEAN`   | dim (`\033[2m`)     | white (`\033[37m`)         | unchanged tracked files   |
| `FCB_STATUS_COLOR_CHANGED` | yellow (`\033[33m`) | bold yellow (`\033[1;93m`) | modified or untracked     |
| `FCB_STATUS_COLOR_ADDED`   | green (`\033[32m`)  | bold green (`\033[1;92m`)  | added or staged files     |
| `FCB_STATUS_COLOR_DELETED` | red (`\033[31m`)    | bold red (`\033[1;91m`)    | deleted or unmerged files |
| `FCB_STATUS_COLOR_RENAMED` | cyan (`\033[36m`)   | bold cyan (`\033[1;96m`)   | renamed or copied files   |

Each value is an ANSI escape sequence. Set one in your config after the plugin entry, or export it, to override that colour. Set `FCB_COLOR=0` or `NO_COLOR` to turn status colour off.

### Preview, navigation, and bookmarks

| Variable                         | Default                  | Meaning                                                  |
| ---                              | ---                      | ---                                                      |
| `FCB_FS_PREVIEW_WINDOW`          | `right:65%:wrap`         | fs preview window; `FCB_PREVIEW_WINDOW` is the fallback  |
| `FCB_PREVIEW_FILE`               | empty                    | custom text preview; `{}` is path                        |
| `FCB_PREVIEW_DIR`                | empty                    | custom dir preview; default `ls -A -t -1 --color=always` |
| `FCB_PREVIEW_BINARY`             | `file -- {}; stat -- {}` | custom binary preview                                    |
| `FCB_BIND_TOGGLE_PREVIEW_ZOOM`   | `alt-Z`                  | preview zoom key                                         |
| `FCB_PREVIEW_ZOOM_WINDOW`        | `right:85%:wrap`         | zoom window spec                                         |
| `FCB_PREVIEW_ZOOM_NORMAL_WINDOW` | empty                    | normal window; derives from `FCB_PREVIEW`                |

Navigation, bookmarks, sources, and leader options:

| Variable                 | Default                                                       | Meaning                                                       |
| ---                      | ---                                                           | ---                                                           |
| `FCB_NAVIGATION`         | `1`                                                           | descend and ascend enabled                                    |
| `FCB_BOOKMARKS`          | `${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks` | bookmark file; one `name : directory` per line; name optional |
| `FCB_SOURCE_TOGGLE`      | empty                                                         | named source used by the source toggle; default first defined |
| `FCB_SOURCES_<name>`     | —                                                             | command path and arguments for one named source               |
| `FCB_BIND_SOURCE_TOGGLE` | `alt-s`                                                       | toggle the default and a named source                         |
| `FCB_BIND_SOURCE_CYCLE`  | `alt-c`                                                       | cycle the default and named sources                           |
| `FCB_BIND_SOURCE_PICKER` | `alt-S`                                                       | pick a source in a nested fzf                                 |
| `FCB_LEADER`             | empty                                                         | leader key for multi-key sequences                            |
| `FCB_LEADER_BINDINGS`    | empty                                                         | `key=action` sequences separated by `;`                       |

The active source and previous source are stored in the filesystem state and shown in the info line. See [Source switching](source-switching.md) and [Leader keys](leader-keys.md).

Bindings are listed in [Key bindings](bindings.md).

## Git plugin variables

The git plugin defaults live in `plugins/git/fcb-git-defaults.bash`.

| Variable                 | Default          | Meaning                                                         |
| ---                      | ---              | ---                                                             |
| `FCB_GIT_PREVIEW_WINDOW` | `right:65%:wrap` | git preview window; `FCB_PREVIEW_WINDOW` is the fallback        |
| `FCB_GIT_UNTRACKED`      | `1`              | include untracked files; `0` shows tracked files only           |
| `FCB_GIT_SHOW_STATUS`    | `1`              | show the two-character git status column; set to `0` to hide it |
| `FCB_GIT_SHOW_CLEAN`     | `1`              | keep unchanged tracked files when the status column is shown    |
| `FCB_BIND_GIT_UNTRACKED` | `alt-u`          | toggle tracked files and tracked plus untracked files           |

The git plugin keeps the filesystem result, preview, info, and help settings. It sets `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS`. It uses the repository that contains the active scan root, including nested repositories. The source lists tracked and untracked files plus the directories that contain them, scoped with a recursive glob pathspec, and runs one batched `stat`. Directories make navigation possible and show a status glyph when files inside them changed. With `FCB_GIT_SHOW_STATUS=1` (the default) it runs a recursive `git status` in parallel and writes the status map, including directory status, to `$FCB_SESSION_DIR/git/status`. Rows start with the two-character status, coloured when colour is enabled. `FCB_PALETTE=high-contrast` selects stronger status colours.

## fd plugin variables

The fd plugin defaults live in `plugins/fd/fcb-fd-defaults.bash`.

| Variable                | Default          | Meaning                                                            |
| ---                     | ---              | ---                                                                |
| `FCB_FD_BIN`            | `fd`             | fd executable name or path; `fdfind` is used when `fd` is missing  |
| `FCB_FD_DIR`            | plugin directory | directory of the fd plugin; set by its entry file                  |
| `FCB_FD_PREVIEW_WINDOW` | `right:65%:wrap` | fd preview window; `FCB_PREVIEW_WINDOW` is the fallback            |
| `FCB_SORT_MODE`         | `alpha`          | alphabetical sort; `FCB_DIRS_FIRST=1` still puts directories first |

All other options come from the fs plugin. See [fd plugin](fd-plugin.md).

## rg plugin variables

The rg plugin options all start with `FCB_RG_`. They live in `plugins/rg/fcb-rg-defaults.bash` and are documented in [rg plugin](rg-plugin.md). The rg entry file sets `FCB_RG_DIR` to the plugin directory.

## template plugin variables

The template plugin is an empty starting point for a new plugin. Its defaults live in `plugins/template/fcb-template-defaults.bash`. The option names below are examples that you rename when you start your own plugin.

| Variable                      | Default          | Meaning                                                       |
| ---                           | ---              | ---                                                           |
| `FCB_TEMPLATE_DIR`            | plugin directory | directory of the template plugin; set by its entry file       |
| `FCB_TEMPLATE_PREVIEW_WINDOW` | `right:65%:wrap` | template preview window; `FCB_PREVIEW_WINDOW` is the fallback |
| `FCB_TEMPLATE_MODE`           | `default`        | sample option; the template source does not read it           |
| `FCB_TEMPLATE_LIMIT`          | `100`            | sample option; the template source does not read it           |
| `FCB_TEMPLATE_TOGGLE`         | `0`              | sample state flag; `0` or `1`                                 |
| `FCB_BIND_TEMPLATE_ACTION`    | empty            | sample key; empty disables the sample binding                 |

See [template plugin README](../../plugins/template/README.md) for the file guide.
