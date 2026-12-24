# Installation

## Requirements

To build:

- Go 1.22 or newer.

To run:

- Bash. The custom source, custom filter and preview hooks use `bash -c`.
- `fzf` 0.70 or newer on `PATH`.
- Optional: `lscolors` for name colours in the list, `tree` or `ls` for directory previews, `bat` or `head` for text previews, `file` and `stat` for binary previews, `tmux` for popup mode.
- Optional for plugins: `git` and `rg`. `bat` (or `batcat`) adds syntax colours to `rg` previews.

The binary discovers files itself. It does not need GNU `find`, helper scripts, plugin files, or a separate control program. It creates its own config file on first use.

## Build and install from the source tree

```sh
cd classic-go
make            # builds bin/fcb
make test       # Go tests and fake-fzf integration tests
make check      # test plus go vet
make install    # installs ~/.local/bin/fcb and ~/.local/share/man/man1/fcb.1
```

`PREFIX` changes the install prefix (default `~/.local`). `BIN` changes the installed binary name:

```sh
make install BIN=fcb-go
```

`DESTDIR` is supported for packaging.

## Shell integration

Add these lines to `~/.bashrc`:

```sh
eval "$(fcb --shell-init)"
source <(fcb --completion bash)
```

If you prefer to see what would be added, run:

```sh
fcb --control install --print
```

The generated shell-init code defines `fzf_complete_path` and binds the configured `FCB_BIND_KEY` (default `Ctrl-F`) in interactive shells. It also defines these helper functions:

```sh
fzf_complete_toggle_size
fzf_complete_toggle_subdirs
fzf_complete_toggle_nav
fcb_use_plugin      # export FCB_PLUGIN=$1
fcb_git             # same as fcb_use_plugin git
```

The toggle helpers export the matching `FCB_*` variable for the next picker open. They print `fzf-complete: size ON` and similar messages.

By default only `Ctrl-F` is bound. For direct mode keys, remove plain `Ctrl-F` and bind two-key readline sequences in `~/.bashrc` after shell-init:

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

`Ctrl-F f` starts filesystem mode, `Ctrl-F r` starts rg mode, and `Ctrl-F g` starts git mode. Readline treats `Ctrl-F` as a prefix only when plain `Ctrl-F` is unbound. The install target does not add these bindings.

If you installed the binary as `fcb-go`, use:

```sh
eval "$(fcb-go --shell-init)"
source <(fcb-go --completion bash)
```

The wrapper forwards every `FCB_*` shell variable to the binary, exported or not, so a variable set in the shell wins over the config file even when it is not exported.

## Documentation

```sh
fcb --control mdbook   # build and open the embedded HTML book
make book              # builds classic-go/docs/book/index.html (needs mdbook)
make book-serve        # serves the book with live reload
make book-open         # builds and opens it in a browser
man fcb                # after make install
```

The man page source is `classic-go/man/fcb.1`. The mdBook source is `classic-go/docs/`.

## Run from a clone without installing

```sh
cd classic-go
make
eval "$(./bin/fcb --shell-init)"
source <(./bin/fcb --completion bash)
```

## Uninstall

Remove the installed binary and man page:

```sh
rm -f ~/.local/bin/fcb ~/.local/share/man/man1/fcb.1
```

User files are not removed: the config file and the bookmarks file stay where they are.
