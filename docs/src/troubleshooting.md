# Troubleshooting

## `make check` fails

`fzf`, `lscolors` and GNU `find` are required. Add them to `PATH`, then
run `make check` again. `make install` runs `check` and fails when `fzf` is
missing or older than `FZF_MIN` (default `0.70.0`). `bat` and `tree` are
optional; preview falls back to `head` and `ls`.

## Sourcing fails with a config error

The config must be Bash. Quote values with spaces, commas or globs:

```sh
FZF_COMPLETE_TMUX_OPTS='-p 80%,60%'
FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js'
```

Old unquoted lines fail with an error that names the file and line. The
loader does not rewrite the file. Fix the quoted values and source again.

## A config edit is not used by Ctrl-F

The config is reloaded on every Ctrl-F. Check that your shell does not have
an exported `FZF_COMPLETE_*` variable with the old value:

```sh
env | grep '^FZF_COMPLETE_'
```

Exported variables and preset exports win over the config file. Open a
fresh shell if an older version exported config values into the current
shell.

## No colour

Check that `FZF_COMPLETE_COLOR=1` and `lscolors` is in `PATH`. Without
`lscolors`, display rows pass through without colour. The entries file is
always plain.

## `Alt-Z` does nothing

The size toggle uses `change-with-nth`. That needs fzf 0.70 or newer. Run
`fzf --version`.

## A `.gitignore` rule is ignored

Only the `.gitignore` in the listing root is read. Lines without a slash
become `-name` prunes; lines with a slash are anchored at the root as
`-path` prunes. `!pattern` lines are kept as exceptions in the same `find`
expression. Nested `.gitignore` files are not read. Put the pattern in
`FZF_COMPLETE_EXCLUDE` or a named filter set if you need it at another level.

## `Alt-E` does nothing

No named filter sets are defined. Define at least one with
`FZF_COMPLETE_FILTER_SET_<name>`; set `FZF_COMPLETE_FILTER_SETS_ACTIVE` to
start with sets already active.

## `fcb-ctl mdbook` does not open a browser

Install `mdbook` to build the book when `docs/book/index.html` is missing,
and `xdg-open` or `open` to open it. Without an opener the command prints
the HTML path.

## The preview is empty

In a tmux popup, check that fzf is 0.70 or newer; the popup uses fzf's
built-in `--tmux`. Run the preview helper by hand:

```sh
FZF_COMPLETE_TMP=/tmp/x scripts/fcb-preview 1
```

The entries file must exist in `$FZF_COMPLETE_TMP`.

## Left/right does nothing

Navigation is on by default. Press `Alt-N`, or set
`FZF_COMPLETE_NAVIGATION=0`, to turn it off.

## Run the tests

```sh
make test
```

The suite needs `fzf` and `lscolors` in `PATH` for the display checks.
