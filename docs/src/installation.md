# Installation

## Requirements

Required:

- Bash
- GNU find, awk, sed, sort, cut, paste, tee
- fzf 0.70 or newer
- lscolors, for name colour

Optional: bat, tree, tmux, mdbook, and git. The preview falls back to `head` and `ls`.

## Install

```sh
make install PREFIX="$HOME/.local"
echo 'source ~/.local/share/fzf-complete/fcb-complete.bash' >> ~/.bashrc
```

`make install` checks that the required tools are installed and that fzf is new enough. It stops with a message when one is missing.

Do you only want to test it first? See [Try without installing](try-it.md).

`make install` creates the user config at `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config` when it does not exist. It also installs the preset files in that config directory when they are missing. It installs:

- the core file `fcb-complete.bash` and the config template `fcb-complete.conf`
- the filesystem, git, fd, rg, and template plugins under `plugins/`
- shared helpers in `scripts/lib/` and the `fcb-gitignore` helper
- the shell recipes in `scripts/recipes/`
- the `fcb` and `fcb-ctl` commands and the `fcb-ctl` Bash completion
- the preset files in `presets/`
- the mdBook sources and the man pages

Bash completion for `fcb-ctl` loads when you source `fcb-complete.bash`. The default widget binding is only `Ctrl-F` (`FCB_BIND_KEY`). If you want `Ctrl-F f`, `Ctrl-F r`, and `Ctrl-F g` to start modes directly, add the optional readline bindings from [Direct mode keys in Bash](bindings.md#direct-mode-keys-in-bash). The install step does not add them.

Man pages: `man fzf-complete`, `man fcb`, and `man fcb-ctl`.

Open a new shell or source your rc file again.

## Select a plugin

The filesystem plugin is active at first. To use the git plugin:

```sh
fcb-ctl plugin git
```

`fcb-ctl plugin` writes `FCB_PLUGIN=git` into the user config. See [Plugins](plugins.md).

## Uninstall

```sh
make uninstall
```

This removes installed files and keeps the user config. Use `make uninstall PURGE=1` to remove the config too.
