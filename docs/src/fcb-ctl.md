# fcb-ctl CLI and presets

`fcb-ctl` replaces the old `fcs` script. It works in two modes.

## Sourced mode: presets

```sh
S=0   . fcb-ctl   # reset to defaults
S=1   . fcb-ctl   # size column + directories first
S=2   . fcb-ctl   # preview visible
S=3   . fcb-ctl   # navigation on
S=4   . fcb-ctl   # git-tracked source (examples/git-source.bash)
S=5   . fcb-ctl   # ignore junk + common build directories
S=6   . fcb-ctl   # hide hidden files by default
S=7   . fcb-ctl   # files only (FIND_TYPE=f)
S=8   . fcb-ctl   # directories only (FIND_TYPE=d)
S=9   . fcb-ctl   # search depth 3 (MAXDEPTH=3)
S=10  . fcb-ctl   # scan subdirectories (SCAN_SUBDIRS=1)
S=11  . fcb-ctl   # height 100% (HEIGHT=100%)
S=all . fcb-ctl   # size + dirs + preview + nav + subdirs
S=?   . fcb-ctl   # list presets and current settings
```

Presets export `FZF_COMPLETE_*` variables in the current shell and print the
active settings. They are short examples: read `scripts/fcb-ctl` to see the
exact variables each one sets. `S=4` needs `examples/git-source.bash` and a
git repository. Press `Alt-H` in fzf to return from 100% to the previous
height.

## Executed mode: config commands

```text
fcb-ctl                    print help
fcb-ctl config             open the config file in $EDITOR
fcb-ctl get [KEY]          print all effective settings, or one KEY
fcb-ctl set KEY VALUE      write KEY=VALUE to the config file
fcb-ctl bindings           print effective key bindings
fcb-ctl presets            list sourced-mode presets
fcb-ctl completion bash    print Bash completion for fcb-ctl
fcb-ctl mdbook             build (if needed) and open the mdBook documentation
fcb-ctl install --print    print the shell lines to load fzf-complete
fcb-ctl version            print version
```

`fcb-ctl set` keeps comments and other lines in the config file. It replaces
an existing `KEY=` line instead of adding a duplicate. Keys must start with
`FZF_COMPLETE_`.

`fcb-ctl get` loads the library, so it shows the same effective values as the
widget: environment wins over the config file, which wins over defaults.

```sh
fcb-ctl set FZF_COMPLETE_SHOW_SIZE 1
fcb-ctl get FZF_COMPLETE_SHOW_SIZE
```

## Documentation

`fcb-ctl mdbook` finds the `docs/book.toml` source, runs `mdbook build` when
the HTML book is missing, then opens `docs/book/index.html` with `xdg-open`
or `open`. Without a browser opener it prints the file path. The same pages
are installed as man pages: `man fzf-complete`, `man fcb` and `man fcb-ctl`.

## Completion

Load the completion in your shell:

```sh
fcb-ctl completion bash > ~/.local/share/bash-completion/completions/fcb-ctl
```

The path picker command is [`fcb`](fcb.md).
