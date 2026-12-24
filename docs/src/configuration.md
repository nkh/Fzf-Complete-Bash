# Configuration

The config file is Bash. The default path is:

```text
${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config
```

Set `FZF_COMPLETE_CONFIG` to use another file.

The library sets defaults, sources the config file, then restores any
`FZF_COMPLETE_*` variable that was already set before sourcing, exported or
not. So the priority is:

1. variables set before sourcing
2. the config file
3. built-in defaults

Because the file is sourced, you can use shell syntax:

```sh
FZF_COMPLETE_JUNK='.git node_modules .cache'
FZF_COMPLETE_SUBDIRS_DEPTH=$((2 + 3))
```

The config is reloaded on every Ctrl-F. After you edit and save the config
with `fcb-ctl config`, the next Ctrl-F uses the new values. Removed keys return
to their defaults. Config values are not exported into the shell, so only
real environment variables and preset exports override the file.

Use `fcb-ctl config` to edit it and `fcb-ctl get` to print effective values.

The config must be valid Bash. Quote values that contain spaces, commas or
globs, for example `FZF_COMPLETE_TMUX_OPTS='-p 80%,60%'` and
`FZF_COMPLETE_FILTER_SET_web='node_modules, dist'`. Old unquoted values are
not repaired: the loader stops with an error that names the file and line,
and invalid Bash syntax is reported before sourcing.

## Main variables

| Variable | Default | Meaning |
| --- | --- | --- |
| `FZF_COMPLETE_BIND_KEY` | `\C-f` | Bash key bound to the widget |
| `FZF_COMPLETE_HEIGHT` | `12` | fzf height in lines or percent |
| `FZF_COMPLETE_LAYOUT` | `reverse` | fzf layout |
| `FZF_COMPLETE_BORDER` | `0` | draw a border |
| `FZF_COMPLETE_TMUX` | `0` | open an fzf popup when inside tmux |
| `FZF_COMPLETE_TMUX_OPTS` | `-p 80%,60%` | popup size; `-p W,H` or `--tmux=...` |
| `FZF_COMPLETE_SHOW_HIDDEN` | `1` | list dotfiles; `0` prunes them unless the prefix starts with `.` |
| `FZF_COMPLETE_MAXDEPTH` | `1` | depth when deep scan is off |
| `FZF_COMPLETE_SCAN_SUBDIRS` | `0` | start with deep scan |
| `FZF_COMPLETE_SUBDIRS_DEPTH` | `5` | depth when deep scan is on |
| `FZF_COMPLETE_FIND_TYPE` | `fdl` | letters `f`, `d`, `l`; `fdl` adds no type predicate |
| `FZF_COMPLETE_DIRS_FIRST` | `1` | sort directories before files |
| `FZF_COMPLETE_COLOR` | `1` | colour the name column with lscolors |
| `FZF_COMPLETE_FILTER` | empty | optional path filter pipeline |
| `FZF_COMPLETE_IGNORE_JUNK` | `1` | prune junk names in find |
| `FZF_COMPLETE_JUNK` | `.git node_modules` | space-separated prune names |
| `FZF_COMPLETE_EXCLUDE` | empty | extra prune globs, space-separated |
| `FZF_COMPLETE_FILTER_SETS_ACTIVE` | empty | named filter sets added to find at startup |
| `FZF_COMPLETE_FILTER_SET_<name>` | — | comma-separated globs for one named set |
| `FZF_COMPLETE_GITIGNORE` | `1` | prune root `.gitignore` patterns in find, `!` rules honored |
| `FZF_COMPLETE_SOURCE` | empty | shell command that replaces find discovery |
| `FZF_COMPLETE_KIND_FILTER` | `all` | start lens: `all`, `dirs` or `files` |
| `FZF_COMPLETE_SHOW_TITLE` | `1` | show the path in the info line |
| `FZF_COMPLETE_SHOW_FULL_PATH` | `0` | show full paths in the name column |
| `FZF_COMPLETE_INSERT_FULL_PATH` | `0` | always insert absolute paths |
| `FZF_COMPLETE_PATH_WIDTH` | `auto` | title width: `auto` or a number |
| `FZF_COMPLETE_PATH_MARGIN` | `24` | width margin for `auto` |
| `FZF_COMPLETE_PATH_TILDE` | `1` | show `$HOME` as `~` in the title |
| `FZF_COMPLETE_PREVIEW` | `1` | preview visible at start |
| `FZF_COMPLETE_PREVIEW_FILE` | empty | custom text preview, `{}` = path |
| `FZF_COMPLETE_PREVIEW_DIR` | empty | custom directory preview |
| `FZF_COMPLETE_PREVIEW_BINARY` | empty | custom binary preview |
| `FZF_COMPLETE_NAVIGATION` | `1` | enable left/right navigation |
| `FZF_COMPLETE_SELECTION_FEEDBACK` | `1` | selection count and size in the info line |
| `FZF_COMPLETE_SHOW_SIZE` | `0` | show the size column |
| `FZF_COMPLETE_HELP` | empty | extra header text; empty hides it |
| `FZF_COMPLETE_BOOKMARKS` | `~/.local/share/fzf-complete/bookmarks` | bookmark file path |
| `FZF_COMPLETE_BIND_BOOKMARK_ADD` | `alt-m` | add the current directory to bookmarks |
| `FZF_COMPLETE_BIND_BOOKMARK_REMOVE` | `alt-r` | remove the current or focused directory from bookmarks |
| `FZF_COMPLETE_BIND_BOOKMARKS` | `alt-'` | open the saved directories list |

## tmux popup

Set `FZF_COMPLETE_TMUX=1` to open the widget in a popup when inside tmux.
The popup uses fzf's built-in `--tmux` support, so `fzf-tmux` is not
needed. Set `FZF_COMPLETE_TMUX_OPTS` to `-p WIDTH,HEIGHT` (the default
`-p 80%,60%`) or to a native fzf value such as `--tmux=80%,60%`.

## Named filter sets

A named set is a variable with comma-separated globs:

```sh
FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js'
FZF_COMPLETE_FILTER_SET_python='__pycache__, *.pyc'
FZF_COMPLETE_FILTER_SETS_ACTIVE='web python'
```

When a set is active, its patterns become `find -name` prune rules. A pattern
with a slash becomes a `find -path` prune rule. A matching directory is pruned
with all of its contents. `Alt-E` cycles the active sets for the current
session when at least one set is defined. There is no separate filter table
or generated script: the patterns go straight into the single `find` call.

## Root `.gitignore`

The `.gitignore` at the listing root is read when `FZF_COMPLETE_GITIGNORE=1`.
Lines without a slash become `-name` prunes. Lines with a slash become
`-path` prunes anchored at the root. Negation lines (`!pattern`) are kept as
exceptions in the same `find` expression, so `*.log` plus `!keep.log` prunes
other log files and keeps `keep.log`. Nested `.gitignore` files are not read.

## Custom source

`FZF_COMPLETE_SOURCE` replaces `find` discovery. It is a shell command that
prints one record per line:

```text
mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
```

`kind` is `f`, `d` or `l`. The widget adds the index, sorts, displays and
inserts as usual. Use `examples/git-source.bash` to list only git-tracked
files:

```sh
FZF_COMPLETE_SOURCE='bash ~/.local/share/fzf-complete/examples/git-source.bash'
```

## Title path shortening

When the path is wider than `FZF_COMPLETE_PATH_WIDTH`, the title keeps 25%
from the start, then `…`, then 75% from the end. For example, width 20 keeps
4 leading characters, `…`, and the last 15 characters.

## Filter pipeline

`FZF_COMPLETE_FILTER` is a shell pipeline that reads full paths on stdin and
writes the paths to keep on stdout. It runs only when the variable is set.
It is applied after find/source and before sort.

```sh
FZF_COMPLETE_FILTER="grep -Ev '/(dist|build)/'"
```
