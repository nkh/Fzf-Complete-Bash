# Key bindings

Each binding has a `FCB_BIND_*` variable. Set it to an empty string to disable the key. Bindings live in the config files, so the next `Ctrl-F` uses the new keys.

`Alt-?` opens the help file named by `FCB_HELP` in a pager. The default help file is `plugins/fs/fcb-help`. Set `FCB_HELP_INLINE=1` to also show the help text as an fzf header. Set `FCB_HELP_PAGER` to change the pager command (default `less`).

## Core bindings

Core adds these bindings first, before plugin bindings:

| Variable                 | Default | Action                                                    |
| ---                      | ---     | ---                                                       |
| `FCB_BIND_KEY`           | `\C-f`  | Bash key that opens the widget                            |
| `FCB_BIND_TOGGLE_HEIGHT` | `alt-f` | save the query, abort fzf, and reopen at the other height |
| `FCB_BIND_HELP`          | `alt-?` | open the help file in the pager                           |
| `FCB_BIND_FLIP_PREVIEW`  | `alt-x` | flip the preview between side and bottom                  |
| fixed                    | `enter` | accept                                                    |
| fixed                    | `esc`   | abort                                                     |

Core drops a help binding when `FCB_HELP` is unset or not readable. Core drops the height binding when `FCB_BIND_TOGGLE_HEIGHT` is empty.

## Plugin switch bindings

When `FCB_PLUGINS` is a non-empty space-separated list of plugin names or directories, the core adds two bindings. An empty list, or a list with only the default `fs` mode, adds no switch binding. A single entry other than `fs` switches between that plugin and `fs`.

| Variable                 | Default | Action                                           |
| ---                      | ---     | ---                                              |
| `FCB_BIND_PLUGIN_CYCLE`  | `alt-p` | switch to the next plugin in `FCB_PLUGINS`       |
| `FCB_BIND_PLUGIN_PICKER` | `alt-P` | pick a plugin from `FCB_PLUGINS` in a nested fzf |

A switch restarts fzf with the new plugin hooks. The session directory stays, so marks in `$FCB_SESSION_DIR/fs/picks` and navigation state survive the switch. The switch is temporary: the next `Ctrl-F` loads the configured plugin again. Empty binding values disable the keys. `fcb-ctl plugin rg fs` writes `FCB_PLUGIN=rg` and `FCB_PLUGINS='rg fs'`, so the first plugin starts and both are in the switch list. After that, `Alt-p` and `Alt-Shift-P` need no `fcb-ctl` call. See [Plugins](plugins.md#switch-plugins-in-a-session).

## Direct mode keys in Bash

By default, the install step and `fcb-ctl install --print` add only the plain `Ctrl-F` binding. You can add two-key sequences so `Ctrl-F` then `f`, `r`, or `g` starts the filesystem, rg, or git mode directly. Readline treats `Ctrl-F` as a prefix only when the plain `Ctrl-F` binding is removed, so remove it first. The install target does not add these bindings.

Add this after sourcing `fcb-complete.bash` in your shell rc file:

```sh
fcb_complete_mode() {
    fcb_use_plugin "$1" || return 0
    fzf_complete_path
}
fcb_complete_fs() { fcb_complete_mode fs; }
fcb_complete_rg() { fcb_complete_mode rg; }
fcb_complete_git() { fcb_complete_mode git; }

bind -r '\C-f'
bind -x '"\C-ff": fcb_complete_fs'
bind -x '"\C-fr": fcb_complete_rg'
bind -x '"\C-fg": fcb_complete_git'
```

Each sequence selects that plugin for the current shell, like `fcb_use_plugin`, and opens the picker. `Ctrl-F r` starts rg mode directly, `Ctrl-F f` starts filesystem mode, and `Ctrl-F g` starts git mode. The plugin choice stays for the next picker open. The plugin list for `Alt-Shift-P` still comes from `FCB_PLUGINS`, for example from `fcb-ctl plugin rg fs`.

`Alt-F` cannot change the height of a running fzf. The binding saves the query and aborts fzf. Core swaps the normal height with `--height=100%` and opens fzf again with the saved list and query. Core does not run the source or filter again. Press `Alt-F` again to return to the normal height.

## Filesystem plugin bindings

The filesystem plugin sets these keys:

| Variable                       | Default       | Action                                  |
| ---                            | ---           | ---                                     |
| `FCB_BIND_TOGGLE_HIDDEN`       | `alt-.`       | show or hide dotfiles and reload        |
| `FCB_BIND_TOGGLE_GITIGNORE`    | `alt-i,alt-I` | show or hide ignored files and reload   |
| `FCB_BIND_TOGGLE_SUBDIRS`      | `alt-d`       | toggle deep scan and reload             |
| `FCB_BIND_TOGGLE_PREVIEW`      | `alt-v`       | show or hide the preview                |
| `FCB_BIND_TOGGLE_PREVIEW_ZOOM` | `alt-z`       | zoom the preview to 85% and back        |
| `FCB_BIND_TOGGLE_SIZE`         | `alt-s`       | show or hide the size column and reload |
| `FCB_BIND_KIND_FILTER`         | `alt-k`       | cycle the kind lens: all, dirs, files   |
| `FCB_BIND_SETS_CYCLE`          | `alt-e`       | cycle active named filter sets          |
| `FCB_BIND_TOGGLE_NAV`          | `alt-n`       | enable or disable navigation            |
| `FCB_BIND_SELECT_ALL`          | `alt-a`       | mark all matches                        |
| `FCB_BIND_DESELECT_ALL`        | `alt-A`       | clear all marks                         |
| `FCB_BIND_TOP`                 | `alt-t`       | jump to the first match                 |
| `FCB_BIND_BOTTOM`              | `alt-b`       | jump to the last match                  |
| `FCB_BIND_TOGGLE_MARK`         | `tab`         | toggle a mark and move down             |
| `FCB_BIND_TOGGLE_MARK_UP`      | `btab`        | toggle a mark and move up               |
| `FCB_BIND_DESCEND`             | `right`       | enter the focused directory             |
| `FCB_BIND_ASCEND`              | `left`        | go to the parent directory              |
| `FCB_BIND_BOOKMARK_ADD`        | `alt-m`       | bookmark the current directory          |
| `FCB_BIND_BOOKMARK_REMOVE`     | `alt-r`       | remove the current or focused bookmark  |
| `FCB_BIND_BOOKMARKS`           | `alt-l,alt-'` | open or close saved directories         |
| `FCB_BIND_HISTORY`             | `alt-h`       | pick a visited directory from history   |

`alt-b` replaces fzf's default `backward-word` key. Set `FCB_BIND_BOTTOM=''` if you want that word motion back.

`Alt-E` cycles the named filter sets defined with `FCB_FILTER_SET_<name>`: first press adds the first set in alphabetical order, the next adds the next inactive set, and after all sets are active the next press clears them all. `FCB_FILTER_SETS_ACTIVE` chooses the sets that start active. The sets binding appears only when at least one `FCB_FILTER_SET_*` variable is defined. See [Configuration](configuration.md#junk-exclude-and-named-filter-sets).

While bookmark mode is open, `Enter` jumps to the focused bookmark directory and `Esc` returns to the files list without choosing. `Alt-L` and `Alt-'` toggle back too. In files mode, `Enter` accepts and `Esc` closes the picker. The filesystem plugin adds the `Enter` and `Esc` overrides only when `FCB_BIND_BOOKMARKS` is not empty.

The fd and git plugins keep the filesystem bindings, including `Alt-I`. The git plugin also adds `Alt-U` for the untracked toggle. See [Plugins](plugins.md).

The git plugin with status mode uses the filesystem bindings. See [Plugins](plugins.md).

The rg plugin sets `FCB_BIND_TOGGLE_GITIGNORE` (default `alt-i,alt-I`) too. Its binding calls `$FCB_BIN/fcb-gitignore toggle` and reloads the rg source. The rg plugin also sets `FCB_RG_BIND_ONE_PER_FILE` (default `alt-o`) to show one match per file or all matches, and reload the list. The other rg keys are `Ctrl-R` reload, `Alt-/` pattern prompt, `Alt-V` preview toggle, and `Alt-C` preview context. See [rg plugin](rg-plugin.md).

### Source and leader keys

These filesystem keys activate when named sources or a leader are configured:

| Variable                 | Default | Action                                          |
| ---                      | ---     | ---                                             |
| `FCB_BIND_SOURCE_TOGGLE` | `alt-o` | toggle the default find and `FCB_SOURCE_TOGGLE` |
| `FCB_BIND_SOURCE_CYCLE`  | `alt-c` | cycle the default source and named sources      |
| `FCB_BIND_SOURCE_PICKER` | `alt-C` | pick a source in a nested fzf                   |
| `FCB_LEADER`             | empty   | leader key; empty disables leader mode          |
| `FCB_LEADER_BINDINGS`    | empty   | `key=action` entries separated by `;`           |

The source keys appear only when at least one `FCB_SOURCES_*` variable is defined. See [Source switching](source-switching.md) and [Leader keys](leader-keys.md).

## Bindings hook

The `FCB_BINDINGS` hook prints one line per binding:

```text
key<TAB>fzf-action<TAB>help label
```

Core uses key and action. It ignores the label. Core passes its own bindings first, then each hook line as `--bind key:action`. fzf accepts several `--bind` options; a later binding for the same key replaces an earlier one. Lines with an empty key or action are skipped.

A plugin can add or replace bindings by setting `FCB_BINDINGS` in its config entry file. For example, the git plugin adds `Alt-U`. If two plugins or hooks define the same key, the later line in the hook output wins.

## Help file

The help text comes from the file named by `FCB_HELP`. By default the help key runs the pager on that file with `execute(...)`, so the text takes no space in the picker. With `FCB_HELP_INLINE=1`, core also adds the file text as an fzf header. The pager command comes from `FCB_HELP_PAGER`.

## Preview keys

`FCB_PREVIEW_COMMAND` sets the preview command. `FCB_PREVIEW` sets the fzf preview window option. Add `:hidden` to start with the preview hidden. `Alt-Z` toggles the zoom layout (default 85%); `Alt-X` flips the preview between side and bottom; see [Preview](preview.md).
