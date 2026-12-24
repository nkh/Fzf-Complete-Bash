# fcb-ctl

`fcb-ctl` is the configuration, plugin, and preset command line for fzf-complete.

## Options

`fcb-ctl` takes `--config-file FILE` or `-f FILE` before the command. It works on `FILE` instead of the default config file. Repeat `-f` to load several files from left to right for read commands such as `get`, `bindings`, and `check-config`. For example:

```sh
fcb-ctl -f ~/.config/fzf-complete/work set FCB_HEIGHT --height=20
fcb-ctl --config-file=~/configs/notes plugin git
fcb-ctl -f base.conf -f local.conf get FCB_HEIGHT
```

With `-f`, `set` writes only to the last given file. It does not copy the config template.

`--var KEY=VALUE` or `-v KEY=VALUE` sets one config variable for this command only. Repeat `-v` to set several variables. The value wins over the config files and over the environment. The key must start with `FCB_` and cannot be a context variable such as `FCB_CWD` or `FCB_CONFIG`. Use it to try a setting without editing a file:

```sh
fcb-ctl -f base.conf -f local.conf -v FCB_PLUGIN=git get FCB_SOURCE
fcb-ctl -v FCB_BIND_TOGGLE_SIZE=alt-x bindings
fcb-ctl -v FCB_HEIGHT=--height=20 get FCB_HEIGHT
```

## Commands

| Command                              | Purpose                                                |
| ---                                  | ---                                                    |
| `fcb-ctl help`                       | print usage                                            |
| `fcb-ctl config`                     | open the config file in `$EDITOR`                      |
| `fcb-ctl get [KEY]`                  | print effective settings, or one `FCB_*` key           |
| `fcb-ctl set KEY VALUE`              | write `KEY=VALUE` to the config file                   |
| `fcb-ctl bindings`                   | print the effective bindings from the bindings hook    |
| `fcb-ctl check-config [FILE]`        | check config files for errors                          |
| `fcb-ctl plugin NAME\|DIR...`        | select one plugin or an ordered switch list            |
| `fcb-ctl bookmarks [list]`           | list the saved directories                             |
| `fcb-ctl bookmarks path`             | print the bookmark file path                           |
| `fcb-ctl bookmarks edit`             | edit the bookmark file in `$EDITOR`                    |
| `fcb-ctl bookmarks add DIR`          | add `DIR` with an empty name                           |
| `fcb-ctl bookmarks add NAME : DIR`   | add a named bookmark                                   |
| `fcb-ctl bookmarks remove DIR\|NAME` | remove by directory or name                            |
| `fcb-ctl preset [NAME]`              | select a preset file, or print the current preset      |
| `fcb-ctl presets`                    | list preset files (config directory or clone presets/) |
| `fcb-ctl completion bash`            | print a Bash completion script                         |
| `fcb-ctl mdbook`                     | open the built mdBook documentation                    |
| `fcb-ctl install --print`            | print shell rc lines                                   |
| `fcb-ctl version`                    | print `3.0` and the commit SHA1                        |

`plugin NAME|DIR...` checks that each plugin directory and its entry file `fcb-NAME.conf` exist under `$FCB_BIN/../plugins` for a name, or at `DIR` for a directory path. It writes `FCB_PLUGIN=<first>` and `FCB_PLUGINS=<all in order>` into the config file. For example, `fcb-ctl plugin rg fs` writes `FCB_PLUGIN=rg` and `FCB_PLUGINS='rg fs'`; the first plugin starts, and `Alt-p` and `Alt-Shift-P` switch between the listed plugins during a picker session. With one argument, `fcb-ctl plugin rg` writes `FCB_PLUGIN=rg` and `FCB_PLUGINS=rg`; `Alt-p` then switches between rg and the default `fs` mode. It prints nothing and uses the exit code to report errors. `set` and `plugin` create the user config from the shipped template when it is missing. An uninstalled clone also writes the user config and never edits the clone's `fcb-complete.conf`; see [Try without installing](try-it.md).

Write commands (`set`, `plugin`, `preset`, `config`) use the user config, or the file given with `-f`, even when `FCB_CONFIG` names the clone template. They never edit the clone's `fcb-complete.conf`.

`get` and `bindings` use the shipped template when the user config does not exist yet. `get KEY` accepts keys that start with `FCB_`. `-v` values are included in these commands and in `check-config`.

`check-config` checks the user config, `plugins/fs/fcb-fs.conf`, and the selected plugin entry config. It checks Bash syntax, quoted values, and the required core variables after loading the effective config. Core does not run these checks at startup.

## Bookmarks

The bookmark file has one entry per line in the form `name : directory`. The name can be empty: ` : directory`. Existing plain path lines keep working. `fcb-ctl bookmarks` lists the saved entries without the file path. `fcb-ctl bookmarks edit` creates the file and opens it in `$EDITOR` (fallback `vi`); after the editor closes it reports relative, duplicate, or malformed lines without changing the file. `fcb-ctl bookmarks add DIR` resolves and appends `DIR` with an empty name when it is missing. `fcb-ctl bookmarks add NAME : DIR` appends a named bookmark. `fcb-ctl bookmarks remove DIR|NAME` removes one matching entry by directory or by name through a temporary file and rename. All bookmark commands honor `-f`/`--config-file` and `FCB_BOOKMARKS`.

The bookmark file path defaults to `${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks`, in a clone too. The `Alt-M` and `Alt-R` picker keys keep adding and removing bookmarks. Named entries are shown in bookmark mode as `name  : directory`; the saved path is still the directory.

## Presets

A preset is a Bash file in the config directory (`${XDG_CONFIG_HOME:-~/.config}/fzf-complete`), or in `presets/` in an uninstalled clone. The general config points to one preset file with `FCB_PRESET_FILE`. The default pointer is `default`. Select another preset file with:

```sh
fcb-ctl preset size-and-dirs
```

This changes `FCB_PRESET_FILE` in the config to `size-and-dirs`. The next picker open loads the settings in the file `size-and-dirs` from the config directory (or from `presets/` in a clone). `fcb-ctl preset` with no name prints the current preset. `fcb-ctl presets` lists the available preset files. `make install` copies the shipped preset files into the config directory when they are missing.

Shipped presets:

| File            | Effect                                             |
| ---             | ---                                                |
| `default`       | no extra settings                                  |
| `reset`         | reset to defaults and select the filesystem plugin |
| `size-and-dirs` | size column + directories first                    |
| `preview`       | preview visible                                    |
| `navigation`    | navigation on                                      |
| `git`           | git plugin (files and directories)                 |
| `exclude-junk`  | ignore junk and build directories                  |
| `hide-hidden`   | hide dotfiles by default                           |
| `files-only`    | files only (`FCB_FIND_TYPE=f`)                     |
| `dirs-only`     | directories only (`FCB_FIND_TYPE=d`)               |
| `depth-3`       | search depth 3 (`FCB_MAXDEPTH=3`)                  |
| `subdirs`       | scan subdirectories (`FCB_SCAN_SUBDIRS=1`)         |
| `full-height`   | height 100%                                        |
| `all`           | size + dirs + preview + nav + subdirs              |

Preset files set only variables owned by scripts. The general config loads the preset file before the plugin entry and core defaults, so preset values win.

## Completion

Bash completion for `fcb-ctl` and `fcb` is loaded when you source `fcb-complete.bash`. `fcb-ctl completion bash` prints the same script for other shell setups. It completes `fcb-ctl` commands, `set` and `get` variable names, `--var` variable names, `plugin` names, `bookmarks` subcommands and saved directories and names for `bookmarks remove`, preset names, and file paths for `-f`. It also completes `fcb` options, plugin names, preset names, config files, and directory paths.

See [Configuration](configuration.md) and [fcb](fcb.md).
