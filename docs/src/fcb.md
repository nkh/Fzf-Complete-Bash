# fcb CLI and presets

`fcb` replaces the old `fcs` script. It works in two modes.

## Sourced mode: presets

```sh
S=0   . fcb   # reset to defaults
S=1   . fcb   # size column + directories first
S=2   . fcb   # preview visible
S=3   . fcb   # navigation on
S=4   . fcb   # git-tracked source (examples/git-source.bash)
S=5   . fcb   # ignore junk + common build directories
S=6   . fcb   # hide hidden files by default
S=7   . fcb   # files only (FIND_TYPE=f)
S=8   . fcb   # directories only (FIND_TYPE=d)
S=9   . fcb   # search depth 3 (MAXDEPTH=3)
S=10  . fcb   # scan subdirectories (SCAN_SUBDIRS=1)
S=11  . fcb   # height 100% (HEIGHT=100%)
S=all . fcb   # size + dirs + preview + nav + subdirs
S=?   . fcb   # list presets and current settings
```

Presets export `FZF_COMPLETE_*` variables in the current shell and print the
active settings. They are short examples: read `scripts/fcb` to see the exact
variables each one sets. `S=4` needs `examples/git-source.bash` and a git
repository. Press `Alt-H` in fzf to return from 100% to the previous height.

## Executed mode: config commands

```text
fcb                    print help
fcb config             open the config file in $EDITOR
fcb get [KEY]          print all effective settings, or one KEY
fcb set KEY VALUE      write KEY=VALUE to the config file
fcb bindings           print effective key bindings
fcb presets            list sourced-mode presets
fcb completion bash    print Bash completion for fcb
fcb mdbook             build (if needed) and open the mdBook documentation
fcb install --print    print the shell lines to load fzf-complete
fcb version            print version
```

`fcb set` keeps comments and other lines in the config file. It replaces an
existing `KEY=` line instead of adding a duplicate. Keys must start with
`FZF_COMPLETE_`.

`fcb get` loads the library, so it shows the same effective values as the
widget: environment wins over the config file, which wins over defaults.

```sh
fcb set FZF_COMPLETE_SHOW_SIZE 1
fcb get FZF_COMPLETE_SHOW_SIZE
```

## Documentation

`fcb mdbook` finds the `docs/book.toml` source, runs `mdbook build` when the
HTML book is missing, then opens `docs/book/index.html` with `xdg-open` or
`open`. Without a browser opener it prints the file path. The same pages are
installed as man pages: `man fzf-complete` and `man fcb`.

## Completion

Load the completion in your shell:

```sh
fcb completion bash > ~/.local/share/bash-completion/completions/fcb
```
