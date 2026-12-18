# Installation

## Dependencies

Required:

- Bash 4.4 or newer
- GNU find, awk, sed, sort, cut, paste, tee
- fzf 0.70 or newer (for `change-with-nth`)
- lscolors (for the name column colour)

Optional: `bat` (text preview), `tree` (directory preview), `tmux` (for
the popup; fzf's built-in `--tmux` is used), `mdbook` (documentation
build), `git` (git source example).

`make check` fails when `fzf` is missing or older than `FZF_MIN` (default
`0.70.0`), or when `lscolors` is missing. `make install` depends on `check`,
so install fails for a missing or too-old fzf instead of installing a broken
setup.

## Install

```sh
make check
make install PREFIX="$HOME/.local"
```

This installs:

- `$PREFIX/share/fzf-complete/fzf-complete.bash`
- `$PREFIX/share/fzf-complete/fzf-complete.conf`
- static helpers under `$PREFIX/share/fzf-complete/scripts/`:
  `fcb`, `fcb-ctl`, `fcb-info`, `fcb-sel-sync`, `fcb-reload`, `fcb-preview`,
  `fcb-pick`, `fcb-bookmarks`
- `$PREFIX/share/fzf-complete/examples/git-source.bash`
- docs under `$PREFIX/share/fzf-complete/docs/`
- man pages: `$PREFIX/share/man/man7/fzf-complete.7`,
  `$PREFIX/share/man/man1/fcb.1`, `$PREFIX/share/man/man1/fcb-ctl.1`
- `$PREFIX/bin/fcb` (path picker) and `$PREFIX/bin/fcb-ctl` (config and presets)

It also creates `~/.config/fzf-complete/config` from the template if the file
does not exist.

Add this line to your `~/.bashrc`:

```sh
source ~/.local/share/fzf-complete/fzf-complete.bash
```

Open a new shell. The default key is `Ctrl-F`.

## Make targets

```sh
make check       # dependency check (fzf version included)
make install     # install files, man pages, helpers, fcb and fcb-ctl
make uninstall   # remove files; PURGE=1 also deletes the user config
make config      # edit the user config
make test        # run the test suite
make book        # build mdbook HTML docs
make book-serve  # serve docs with live reload
make book-open   # build and open docs in a browser
make help        # list targets
```

## Uninstall

```sh
make uninstall PREFIX="$HOME/.local"
make uninstall PURGE=1 PREFIX="$HOME/.local"   # also delete the user config
```

## From the repository

```sh
source /path/to/Fzf-Complete-Bash/fzf-complete.bash
```

The widget finds the helpers in `scripts/` when the library is sourced from
the repository.
