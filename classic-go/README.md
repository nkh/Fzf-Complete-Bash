# fzf-complete in Go

Type part of a path in Bash, press `Ctrl-F`, pick what you want in fzf, and the paths land on your command line. That is the whole idea.

`fcb` is one self-contained Go executable. The picker, the Bash widget, preview, bookmarks, the built-in plugins, the configuration tool, and its Bash completion all live in that single file. It needs no helper scripts, no plugin files, and no GNU `find`. It even creates its own config file on first use.

## What you get

- A `Ctrl-F` widget for Bash that completes the path under the cursor.
- Multi-select with `Tab`; marks survive changing directories and jumping between bookmarks.
- Navigation with `Right` and `Left`, directory previews, and a file preview using `bat` or `head` when available.
- Cursor memory: when you go back into a directory, the cursor returns to the entry you used last.
- Directory bookmarks you can add, remove, and jump to.
- Built-in plugins: `fs` (the normal file browser), `git`, and `rg` (ripgrep search). Switch plugin during a session with `Alt-Shift-P` or cycle with `Alt-p`. Jump straight into ripgrep with `Alt-/`.
- The `git` plugin shows file status and can toggle untracked files (`Alt-U`). The `rg` plugin has live search, a pattern prompt, context cycling, and configurable result formats.
- Named sources (`FCB_SOURCES_<name>`) with toggle (`Alt-O`), cycle (`Alt-C`), and a picker (`Alt-Shift-C`).
- Leader keys: a prefix key with short actions such as `t=top`, `h=hidden`, `plugin git`, or `source my-src`.
- Runtime `.gitignore` toggle (`Alt-I`) and preview zoom (`Alt-Z`).
- Project config: a `.fcb.conf` file in the directory you open, with optional lookup in parent directories.
- A command line control tool: `fcb --control` does config editing, presets, binding listings, config checks, plugin selection, completion output, and opens the embedded documentation.
- Generated Bash completion for `fcb` itself: `source <(fcb --completion bash)`.

## Build and install

You need Go 1.22 or newer to build. At run time you need Bash and `fzf` 0.70 or newer. `lscolors`, `bat`, `tree`, `tmux`, `file`, and `stat` are optional and make the list and preview nicer. `git` and `rg` are needed only when you use their plugins.

From this directory:

```sh
make            # builds bin/fcb
make install    # installs ~/.local/bin/fcb and the man page
```

Then add these lines to your `~/.bashrc`:

```sh
eval "$(fcb --shell-init)"
source <(fcb --completion bash)
```

Open a new shell, go to a project, type something like `vim src/fi`, and press `Ctrl-F`. The first time `fcb` runs, it creates `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config` for you.

To try it without installing, run `make` and then `eval "$(./bin/fcb --shell-init)"` in the shell.

## Using it

The widget looks at the word before the cursor. `dir/` lists `dir`. `dir/foo` lists entries in `dir` whose names start with `foo`. `~` and `$VAR` expand as you would expect. Command substitution is never run.

Inside fzf:

| Key                         | Action                                                                                      |
| ---                         | ---                                                                                         |
| `Tab` / `Shift-Tab`         | mark or unmark a row, then move down or up                                                  |
| `Alt-A` / `Alt-Shift-A`     | mark all matches / clear all marks                                                          |
| `Alt-.`                     | show or hide hidden files                                                                   |
| `Alt-I`                     | turn `.gitignore` filtering on or off for this session (nested `.gitignore` files included) |
| `Alt-D`                     | toggle deep scan                                                                            |
| `Alt-V`                     | show or hide the preview                                                                    |
| `Alt-S`                     | show or hide the size column                                                                |
| `Alt-Z`                     | zoom the preview window open or closed                                                      |
| `Alt-X`                     | flip the preview between side and bottom                                                    |
| `Alt-K`                     | cycle the kind filter: all, directories, files                                              |
| `Alt-E`                     | cycle named filter sets                                                                     |
| `Alt-N`                     | turn navigation on or off                                                                   |
| `Right` / `Left`            | go into a directory / go up one level                                                       |
| `Alt-M` / `Alt-R`           | bookmark the current directory / remove it                                                  |
| `Alt-L` / `Alt-'`           | open or close the bookmarks list                                                            |
| `Alt-H`                     | pick a directory from session history                                                       |
| `Alt-F`                     | swap between normal height and full height                                                  |
| `Alt-T` / `Alt-B`           | jump to the first / last match                                                              |
| `Alt-U`                     | git plugin: show or hide untracked files                                                    |
| `Alt-/`                     | switch to ripgrep search with the typed query                                               |
| `Alt-p` / `Alt-Shift-P`     | cycle configured plugins / pick a built-in plugin                                           |
| `Alt-O` / `Alt-C` / `Alt-Shift-C` | toggle source / cycle sources / source picker                                       |
| `Alt-?`                     | show the key cheat sheet in the header                                                      |
| `Enter` / `Esc`             | accept / cancel                                                                             |

Some keys appear only when they apply. For example, `Alt-U` appears in the `git` plugin, and the source keys appear when you define named sources.

Directories are inserted with a trailing `/`. Files get a trailing space, so you can keep typing. Paths under the current directory stay relative; other paths are inserted as absolute paths. Set `FCB_INSERT_FULL_PATH=1` to always insert full paths.

To print picked paths instead of inserting them:

```sh
fcb [DIR...]
vim "$(fcb)"
fcb ~/work ~/notes               # list several roots together
fcb --plugin git ~/project
fcb --plugin rg ~/project
mapfile -t files < <(fcb ~/projects)
```

Set `FCB_START_ROOTS` (newline-separated directories) to start every run with several roots. Command-line directories win over it. The `fs` plugin reads `.gitignore` in every directory it visits, including nested files and `!` exceptions.

## Plugins

Plugins are built in. There are no plugin files to install or load.

| Plugin | What it lists                                                                 |
| ---    | ---                                                                           |
| `fs`   | normal filesystem view (the default)                                          |
| `git`  | tracked and untracked files from git, with a status column and directories    |
| `rg`   | ripgrep matches; pick a match to get its file path (or the format you choose) |

Choose a plugin with `FCB_PLUGIN=git`, `fcb --plugin git`, or `fcb --control plugin git`. `fcb --control plugin rg fs` saves `rg` as the start plugin and `rg fs` as the switch list; during a session, `Alt-Shift-P` opens a small plugin picker and `Alt-p` cycles through that list.

Search with ripgrep:

```sh
fcb --plugin rg ~/project                 # uses FCB_RG_PATTERN
FCB_RG_PATTERN=needle fcb --plugin rg ~/project
```

The default result format is `path`, so an accepted match prints only its file path without a line number. Set `FCB_RG_RESULT_FORMAT` to `path-line` or `path-line-column` to add the line number or the column. By default the rg list shows one match per file; press `Alt-O` to show all matches and press it again to return to one match per file, or set `FCB_RG_ONE_PER_FILE=0`. `FCB_RG_SEPARATOR` changes the separator (default `:`). See the documentation for the other `FCB_RG_*` options.

The shell integration also defines two recipes:

```sh
fcb_use_plugin git      # export FCB_PLUGIN=git
fcb_git                 # same as fcb_use_plugin git
```

## Sources and leader keys

Named sources are shell commands that print entries in the original four-field format (`mtime`, `size`, `kind`, `path`) or the shorter three-field format (`tag`, `path`, `mtime size kind`). Define them in the config file or the environment:

```sh
FCB_SOURCES_tracked='git ls-files -z | xargs -0 stat -c "%Y\t%s\tf\t%n"'
```

Then use `Alt-O` to toggle the first (or `FCB_SOURCE_TOGGLE`) source, `Alt-C` to cycle default and all sources, and `Alt-Shift-C` to pick one from a small fzf list. The prompt shows the active source as `name>`.

A leader key gives you multi-key shortcuts. Set a prefix key and a list of bindings:

```sh
FCB_LEADER=alt-g
FCB_LEADER_BINDINGS='top=top; h=hidden; p=plugin git; s=source tracked'
```

Press `Alt-G`, then type the short key. The prompt changes to `Leader> ` while the leader is active; `Esc` leaves it. Actions include `top`, `bottom`, `hidden`, `gitignore`, `subdirs`, `preview`, `zoom`, `size`, `kind`, `sets`, `nav`, `untracked`, `bookmarks`, `plugin NAME`, `source NAME`, or any fzf action string.

## Configuration

The config file is `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`. If it does not exist, `fcb` creates it from a built-in template with comments and all settings. Set `FCB_CONFIG` to use another file. You can give a colon-separated list; later files override earlier ones. `-c FILE` or `--config FILE` uses one file for that CLI run.

The config is read again every time you open the picker, so changes apply on the next `Ctrl-F`. The priority is:

1. environment variables
2. project config (`.fcb.conf` in the target directory)
3. user config files
4. built-in defaults

Exported `FCB_*` variables win over files. With `--shell-init`, plain shell variables that are not exported also win.

A small example:

```sh
FCB_HEIGHT=15
FCB_SHOW_SIZE=1
FCB_JUNK='.git node_modules .cache'
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
FCB_FILTER_SETS_ACTIVE=web
FCB_BOOKMARKS="$HOME/.local/share/fzf-complete/bookmarks"
```

The config reader accepts simple assignments: quotes, comments, `~`, `$VAR`, `${VAR:-default}`, and small `$((...))` arithmetic. It does not run shell code. Values with spaces, commas, or globs must be quoted; an unquoted one stops the picker with a `quote it` error.

Put a `.fcb.conf` file in a project to change settings there. It uses the same format. Set `FCB_PROJECT_CONFIG=0` to ignore project files, or `FCB_PROJECT_CONFIG_ROOT=1` to search parent directories too.

## Control command and completion

`fcb --control` is a full command line tool for settings and helpers:

```sh
fcb --control config                     # create and edit the config file
fcb --control get FCB_HEIGHT    # read one setting
fcb --control set FCB_SHOW_SIZE 1
fcb --control bindings                   # list key bindings
fcb --control presets                    # list presets
fcb --control preset 1                   # print export lines for eval
fcb --control preset 5 --write           # save a preset to the config
fcb --control plugin git                 # choose the default plugin
fcb --control plugins                    # list built-in plugins
fcb --control check-config               # check the config file
fcb --control completion bash            # same as --completion bash
fcb --control mdbook                     # build and open the embedded book
fcb --control install --print            # print shell setup lines
```

`fcb --completion bash` prints the Bash completion function for all subcommands, options, plugins, presets, and setting names.

## Preview, bookmarks, and tmux

The preview opens on the right. Directories use `tree` or `ls`, text files use `bat` or `head`, and binary files show `file` and `stat` details. The `rg` preview centres the matching line and uses `bat` (or `batcat`) for syntax highlighting with the match line highlighted. Without `bat`, it falls back to a built-in highlighter and the `> ` marker. Set `FCB_RG_PREVIEW_HIGHLIGHT` to another value to turn off `bat`. Override any of them with `FCB_PREVIEW_DIR`, `FCB_PREVIEW_FILE`, or `FCB_PREVIEW_BINARY`. Use `{}` or `$1` for the selected path. `Alt-Z` expands the preview to `FCB_PREVIEW_ZOOM_WINDOW` (default `right:85%:wrap`).

Bookmarks are saved in one plain file, by default `~/.local/share/fzf-complete/bookmarks`. `Alt-M` saves the directory you are looking at. `Alt-R` removes the current directory, or the focused bookmark when the bookmark list is open. `Alt-'` opens the list: press `Enter` to jump there, or `Esc` to come back without choosing.

Inside tmux, set `FCB_TMUX=1` to open the picker in a popup. `FCB_TMUX_OPTS` controls its size (default `-p 80%,60%`).

## Documentation and tests

- Full guide: [`docs/src/`](docs/src/), or run `fcb --control mdbook` to build and open the embedded HTML book, or `make book` for an mdBook copy.
- Man page: [`man/fcb.1`](man/fcb.1), installed by `make install`.
- Tests: `make test` runs the Go tests and shell tests with a fake `fzf`. `make check` also runs `go vet`.
