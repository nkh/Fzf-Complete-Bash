# Try without installing

You can test fcb from a clone. Nothing is installed and no shell rc file changes. The clone supplies the code, plugins, and presets. Your settings and bookmarks go to your normal user config and data paths, so the clone's files stay unchanged.

## Quick try

```sh
git clone https://github.com/nkh/Fzf-Complete-Bash.git
cd Fzf-Complete-Bash
source ./fcb-complete.bash
```

In that same shell, go to any project and press `Ctrl-F` on a path word:

```sh
cd ~/projects/my-app
# Type part of a path, for example:  vim src/fi
# Press Ctrl-F, then Tab to mark entries and Enter to insert them.
```

Things to try:

- `Alt-.` shows or hides dotfiles. `Alt-I` shows or hides files ignored by `.gitignore`.
- `Alt-V` toggles the preview. `Alt-H` swaps between half height and full height.
- `Right` and `Left` move into and out of directories. `Alt-?` opens the help.
- `Tab` marks entries across directories. `Enter` inserts all marked paths, or the focused one.
- Run the CLI in the same shell: `fcb ~/projects/my-app` prints the selected paths.
- Try another plugin for one run: `fcb --plugin git` or `fcb --plugin rg`.
- Try another plugin in the widget: type `FCB_PLUGIN=git vim src/`, then press `Ctrl-F`.
- Try another plugin with `./scripts/fcb-ctl plugin git`. This writes your user config, not the clone's `fcb-complete.conf`.
- Try a preset: `./scripts/fcb-ctl preset size-and-dirs`.
- Build and open the local book: `./scripts/fcb-ctl mdbook` (needs `mdbook` and a browser opener).

Go back to the filesystem plugin with `./scripts/fcb-ctl plugin fs`, or use `fcb --plugin fs` for one run.

## Where the files live

The clone supplies the program, plugin, and preset files. The user config and data use the same paths as an installed copy:

| Data          | Location                                                  |
| ---           | ---                                                       |
| Config        | `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`       |
| Plugins       | `plugins/` in the clone root                              |
| Presets       | `presets/` in the clone root                              |
| Bookmarks     | `${XDG_DATA_HOME:-~/.local/share}/fzf-complete/bookmarks` |
| Session files | A temporary directory, removed when the picker closes     |

The clone's `fcb-complete.conf` is the shipped template. The first `fcb-ctl set`, `fcb-ctl plugin`, or `fcb-ctl preset` copies it to your user config when that file is missing, then edits the user config. `fcb-ctl get`, `fcb-ctl bindings`, and `fcb-ctl check-config` read the user config, or the shipped template when the user config does not exist. The clone template and plugin files are never changed. `./scripts/fcb --preset NAME` reads presets from the clone `presets/`.

Nothing is written to the clone directory or to `PATH`.

## Remove the trial

Close the shell that sourced the clone, or open a new shell. Then remove the clone:

```sh
rm -rf Fzf-Complete-Bash
```

The clone directory holds the built docs in `docs/book/`. Deleting it removes the program files. Your user config in `~/.config/fzf-complete/config` and bookmarks in `~/.local/share/fzf-complete/bookmarks` stay until you delete them. An existing installed copy of fzf-complete is not affected.

## Install later

If you like the picker, run `make install PREFIX="$HOME/.local"` from the clone and source the installed core file. See [Installation](installation.md).
