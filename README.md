# fzf-complete

Path typing does not need to be a chore. In Bash, press `Ctrl-F` and a clean fzf picker opens on your command line. Search with a few letters, preview as you go, mark one file or several, then press Enter. The paths drop into the line at your cursor, ready for the command you were already writing. Need more? Switch to the `rg` plugin for a ripgrep content search, or to the `git` plugin for files tracked by Git. One key, a clear view of your files, and less typing in the way.

![fzf-complete picker](docs/src/screenshot-preview.png)

## Detailed sections

[Overview](docs/src/overview.md) · [Documentation](https://nkh.github.io/Fzf-Complete-Bash/) · [Every key in each mode](BINDINGS.md)

## Install

You need Bash, GNU find, awk, sed, sort, cut, paste, and tee. You also need fzf 0.70 or newer and lscolors for name colour. Optional tools: bat, tree, tmux, mdbook, and git.

From the repository root:

```sh
make install PREFIX="$HOME/.local"
echo 'source ~/.local/share/fzf-complete/fcb-complete.bash' >> ~/.bashrc
```

`make install` checks that the required tools are present. It also creates your config at `~/.config/fzf-complete/config` when it is missing. Open a new terminal, type part of a path, and press `Ctrl-F`:

```text
vim src/fi
         ^ cursor here, press Ctrl-F
```

Pick an entry and press `Enter`. Mark several entries with `Tab`, then press `Enter` to insert all of them separated by one space. Directories get a trailing `/`. Files get a trailing space so you can keep typing.

Man pages are installed too: `man fzf-complete`, `man fcb`, and `man fcb-ctl`. To remove the files later, run `make uninstall`. Add `PURGE=1` to remove your config as well.

## Quick start

### Open the picker with another key

The default key is `Ctrl-F`, set by `FCB_BIND_KEY`. Change it in your config file:

```sh
FCB_BIND_KEY='\C-g'
```

Or write it with the control command:

```sh
fcb-ctl set FCB_BIND_KEY '\C-g'
```

Open a new terminal after the change. For two-key sequences such as `Ctrl-F f`, `Ctrl-F g`, or `Ctrl-F r`, see [Direct mode keys in Bash](docs/src/bindings.md#direct-mode-keys-in-bash).

### Modes

- **fs** is the default. It lists files and directories under the path word.
- **fd** uses fd-find for fast listing, sorted alphabetically.
- **git** lists files tracked by git, untracked files that are not ignored, and the directories that contain them. A status column shows changes.
- **rg** searches file contents with ripgrep and previews the matching file.

Select a mode for the next picker open with `fcb-ctl plugin NAME`, for example `fcb-ctl plugin git`. To use a mode for one command only, put the assignment before the command: `FCB_PLUGIN=git vim src/` and press `Ctrl-F`. The same works with `fcb -p git`.

### Switch modes while the picker is open

Set a list of modes with `fcb-ctl plugin`:

```sh
fcb-ctl plugin fs git rg
```

Or set the list in your config file:

```sh
FCB_PLUGINS='fs git rg'
```

The first mode in the list starts. During a picker session, `Alt-p` moves to the next mode and `Alt-Shift-P` opens a small nested list so you can pick one directly. The switch keeps your marks and session state. It is temporary: the next `Ctrl-F` starts in the configured mode again.

## Try it without installing

You can test the picker from a clone. Nothing is installed and no shell rc file changes. The clone supplies the code, plugins, and presets:

```sh
git clone https://github.com/nkh/Fzf-Complete-Bash.git
cd Fzf-Complete-Bash
source ./fcb-complete.bash
```

In that same shell, go to any project directory and press `Ctrl-F` on a path word:

```sh
cd ~/projects/my-app
# Type part of a path, for example:  vim src/fi
# Press Ctrl-F, then Tab to mark entries and Enter to insert them.
```

Things to try:

- `Alt-.` shows or hides dotfiles. `Alt-I` shows or hides files ignored by `.gitignore`.
- `Alt-V` shows or hides the preview. `Right` and `Left` move into and out of directories.
- `Alt-F` swaps between the normal height and full height. `Alt-?` opens the help.
- Try another plugin for one run: `fcb --plugin git` or `fcb --plugin rg`.
- Try another plugin in the widget: type `FCB_PLUGIN=git vim src/`, then press `Ctrl-F`.
- Try a preset in the clone: `./scripts/fcb-ctl preset size-and-dirs`.
- Build and open the local book: `./scripts/fcb-ctl mdbook`.

While you work from the clone, `fcb` and `./scripts/fcb-ctl` use the clone's plugins and presets. Settings changed with `fcb-ctl set`, `plugin`, or `preset` go to your user config at `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`. They never change the clone's `fcb-complete.conf`. Bookmarks go to `${XDG_DATA_HOME:-~/.local/share}/fzf-complete/bookmarks`. Close the shell or open a new one to drop the local widget, then delete the clone directory (`rm -rf Fzf-Complete-Bash`) to remove the program files. See [Try without installing](docs/src/try-it.md) for details.

## Keys

| Key                     | Action                                                     |
| ---                     | ---                                                        |
| `Ctrl-F`                | open the widget                                            |
| `Tab` / `Shift-Tab`     | mark / unmark a file across directories and move down / up |
| `Alt-A` / `Alt-Shift-A` | mark all matches / clear marks                             |
| `Alt-T` / `Alt-B`       | jump to the first / last match                             |
| `Alt-.`                 | show or hide dotfiles                                      |
| `Alt-I`                 | show or hide files ignored by `.gitignore`                 |
| `Alt-D`                 | toggle deep scan                                           |
| `Alt-K`                 | cycle kind lens: all, dirs, files                          |
| `Alt-S`                 | show or hide the size column                               |
| `Alt-Z`                 | zoom the preview to 85% and back                           |
| `Alt-X`                 | flip the preview between side and bottom                   |
| `Alt-V`                 | show or hide the preview                                   |
| `Alt-F`                 | swap the height with `100%`                                |
| `Alt-N`                 | enable or disable navigation                               |
| `Alt-E`                 | cycle named filter sets                                    |
| `Alt-O`                 | toggle a named source                                      |
| `Alt-C`                 | cycle named sources                                        |
| `Alt-Shift-C`           | pick a source in a nested fzf                              |
| `Alt-p` / `Alt-Shift-P` | cycle / pick a plugin in a session                         |
| `Alt-M` / `Alt-R`       | bookmark add / remove                                      |
| `Alt-L` / `Alt-'`       | open bookmarks                                             |
| `Alt-H`                 | pick a directory from session history                      |
| `Right` / `Left`        | descend into a directory / go to parent                    |
| `Alt-?`                 | show the help file                                         |

For every key in every mode, see [BINDINGS.md](BINDINGS.md).

## Plugins

The filesystem plugin gives filesystem completion. The bundled fd plugin uses fd-find and sorts alphabetically. The git plugin lists tracked and untracked files and their directories in the current directory. It shows the two-character git status by default (`FCB_GIT_SHOW_STATUS=0` hides it); directories show a status glyph when files inside them changed. The rg plugin searches file contents with ripgrep:

```sh
fcb-ctl plugin fd
fcb-ctl plugin git
fcb-ctl plugin rg
```

The default rg result is the file path only; `Alt-O` flips between one match per file and all matches. Marked entries insert separated by one space. The install step binds only `Ctrl-F`; optional `Ctrl-F f`, `Ctrl-F r`, and `Ctrl-F g` readline bindings are shown in [docs/src/bindings.md](docs/src/bindings.md). Set `FCB_SOURCES_<name>` to add named sources with toggle, cycle, and picker keys, and set `FCB_LEADER` for multi-key bindings.

Bundled plugins live under `plugins/`: `fs`, `fd`, `git`, `rg`, and `template`. Each has its own README and tests. The `template` plugin is an empty starting point with every optional file, comments, and boilerplate. See the [Plugins](https://nkh.github.io/Fzf-Complete-Bash/plugins.html) page for details and for how to write your own plugin.

## Configuration

Your config file is Bash. It is reloaded on every `Ctrl-F`, so edits apply at the next picker open. `FCB_CONFIG` can list colon-separated config files. A project file `.fcb.conf` in the current directory overrides user settings for that project; set `FCB_PROJECT_CONFIG=0` to disable it. `fcb-ctl -f FILE` works on another config file, and `fcb-ctl -v KEY=VALUE` sets a variable for one command without editing a file.

`FCB_*` variables that you export in the shell, or set before a command on the same line, win over the config file. For one command line, put the assignments before the command and press `Ctrl-F`:

```sh
FCB_PLUGIN=git FCB_GIT_UNTRACKED=0 vim src/
```

The same assignments work before the `fcb` command, for example `FCB_GIT_UNTRACKED=0 fcb -p git`.

After you source `fcb-complete.bash`, the `fcb_git` shell recipe switches this shell to the git plugin without editing the config file. Use `fcb_use_plugin fs` to switch back.

Presets are files in the config directory. The general config points to one with `FCB_PRESET_FILE` (default: `default`). Shipped presets: `default`, `reset`, `size-and-dirs`, `preview`, `navigation`, `git`, `exclude-junk`, `hide-hidden`, `files-only`, `dirs-only`, `depth-3`, `subdirs`, `full-height`, and `all`. `fcb-ctl preset size-and-dirs` selects one; `fcb-ctl presets` lists them.

## CLI

```sh
fcb                      # pick paths in the current directory, print them raw
fcb ~/projects           # pick paths in another directory
fcb --plugin git ~/repo  # use a plugin for this run only
fcb-ctl get              # show effective settings
fcb-ctl preset size-and-dirs  # load a preset file from the config directory
fcb-ctl -f FILE set FCB_HEIGHT --height=20  # edit another config file
fcb-ctl -f base.conf -f local.conf -v FCB_PLUGIN=git get FCB_SOURCE  # set vars for one command
fcb-ctl version          # 3.0 with the commit SHA1
```

`fcb-ctl completion bash` prints the `fcb-ctl` completion; core loads it when sourced. For more, see [fcb](docs/src/fcb.md), [fcb-ctl](docs/src/fcb-ctl.md), and [Configuration](docs/src/configuration.md).

For contributors, [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) describes the product requirements and [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md) describes how the current code meets them.
