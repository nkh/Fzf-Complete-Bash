# fzf-complete

Fuzzy, multi-select path completion for Bash. Press `Ctrl-F` to pick files or
directories with fzf and insert them into the command line.

Documentation: <https://nkh.github.io/Fzf-Complete-Bash/>

The core library is under 400 lines. It uses one GNU `find` for each listing,
no result cap and no `fd` backend. Records stay plain in an entries file.
fzf shows `age size name index` and accepts the index; the path is looked up
from the entries file once.

## Requirements

- Bash, GNU find, awk, sed, sort, cut, paste, tee
- fzf 0.70 or newer (required; `make install` fails without it or when too old)
- lscolors (required for the name column colour)
- optional: bat, tree, tmux, mdbook, git

## Install

```sh
make check
make install PREFIX="$HOME/.local"
echo 'source ~/.local/share/fzf-complete/fzf-complete.bash' >> ~/.bashrc
```

Man pages are installed too: `man fzf-complete`, `man fcb` and `man fcb-ctl`.

## Keys

| Key | Action |
| --- | --- |
| `Ctrl-F` | open the widget |
| `Tab` / `Shift-Tab` | mark / unmark a file across directories (moves up on Shift) |
| `Alt-A` / `Alt-Shift-A` | mark all matches / clear all marks |
| `Alt-M` | bookmark the current directory |
| `Alt-R` | remove the current directory from bookmarks (in the bookmarks list: remove the focused bookmark) |
| `Alt-'` | open bookmarks; `Enter` jumps to the chosen directory, `Escape` returns to files |
| `Alt-.` | toggle hidden files |
| `Alt-D` | toggle deep scan |
| `Alt-V` | toggle preview |
| `Alt-Z` | toggle size column |
| `Alt-H` | swap height with 100%; press again to return |
| `Alt-F` | cycle kind lens: all, dirs, files |
| `Alt-E` | cycle active named filter sets |
| `Alt-N` | enable/disable navigation |
| `Alt-?` | toggle help header |
| `Right` / `Left` | descend / ascend (navigation on) |

`Tab` marks stay active when you change directory with navigation or with a
bookmark. Press `Enter` to insert all marked paths, or the focused path when
nothing is marked. Marked rows use fzf's default selection marker.

## Path picker command

`fcb [DIR]` opens the same picker and prints the selected paths to stdout,
one absolute path per line. Use it in scripts and command substitutions:

```sh
vim "$(fcb)"
mapfile -t files < <(fcb ~/projects)
```

`fcb` prints paths. It cannot insert them into the command line that started
it. Press `Ctrl-F` to insert paths into the line you are typing.

## Directory bookmarks

Saved directories live in one file (`FZF_COMPLETE_BOOKMARKS`, default
`~/.local/share/fzf-complete/bookmarks`). `Alt-M` adds the directory you are
currently browsing. `Alt-R` removes it. `Alt-'` replaces the list with the
saved directories. While selecting a directory, press `Enter` on one to jump
there and continue choosing files, or press `Escape` to return to the files
list without choosing. `Alt-R` in this list removes the focused bookmark.
`Alt-'` also toggles back to the files list. Marks from earlier directories
stay in the selection.

## Config

The config is Bash, at `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`.
Environment variables set before sourcing win over the file. The config is
reloaded on every Ctrl-F, so edits apply on the next open. Set
`FZF_COMPLETE_TMUX=1` to open the widget in an fzf popup when inside tmux;
this uses fzf's built-in popup, so `fzf-tmux` is not needed. See
`fzf-complete.conf` for all options and the mdBook docs in `docs/`.

```sh
fcb-ctl set FZF_COMPLETE_SHOW_SIZE 1
fcb-ctl get FZF_COMPLETE_JUNK
fcb-ctl bindings
fcb-ctl mdbook
fcb-ctl --help
```

## Filter sets, gitignore and git source

```sh
FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js'
FZF_COMPLETE_FILTER_SETS_ACTIVE='web'       # added to find as prune rules
FZF_COMPLETE_SOURCE='bash examples/git-source.bash'  # git-tracked files only
```

Bookmarks file and keys:

```sh
FZF_COMPLETE_BOOKMARKS="$HOME/.local/share/fzf-complete/bookmarks"
FZF_COMPLETE_BIND_BOOKMARK_ADD=alt-m
FZF_COMPLETE_BIND_BOOKMARK_REMOVE=alt-r
FZF_COMPLETE_BIND_BOOKMARKS="alt-'"
```

The root `.gitignore` is read in `find`; `!pattern` lines are honored as
exceptions.

## Presets

All old `fcs` presets are kept in `fcb-ctl` as examples:

```sh
S=0 . scripts/fcb-ctl    # reset defaults
S=4 . scripts/fcb-ctl    # git-tracked source
S=5 . scripts/fcb-ctl    # ignore junk/build dirs
S=11 . scripts/fcb-ctl   # height 100%
S=all . scripts/fcb-ctl  # size + dirs + preview + nav + subdirs
S=? . scripts/fcb-ctl    # list all presets and settings
```

## Docs and tests

The online documentation is at
<https://nkh.github.io/Fzf-Complete-Bash/>. Build it locally with
`make book`. The source is in `docs/`.

```sh
make test       # test suite
make book       # mdbook build (needs mdbook)
make book-open  # build and open docs
```

Requirements for this implementation are in [REQUIREMENTS.md](REQUIREMENTS.md).
