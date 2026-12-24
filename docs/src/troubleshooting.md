# Troubleshooting

## Error message format

Every tool writes errors to standard error as `program: message`. The message starts with a lowercase word. `fcb:` is used by `fcb` and the picker runtime. `fcb-ctl:` is used by the control command. Plugin helpers use their own command name, for example `fcb-rg:` or `fcb-source-fs:`.

Exit code `0` means success. Exit code `1` means a runtime or config error. Exit code `2` means a usage error, such as an unknown option or a missing argument.


## `make check` fails

`fzf`, `lscolors`, and GNU `find` are required. Add them to `PATH`, then run `make check` again. `make install` runs `check` and fails when `fzf` is missing or older than `FZF_MIN` (default `0.70.0`). `bat` and `tree` are optional; preview falls back to `head` and `ls`.

## The picker fails after a config edit

Core does not validate the config. Run the checker:

```sh
fcb-ctl check-config
```

The config must be valid Bash. Quote values with spaces, commas, or globs:

```sh
FCB_FZF_OPTS='--ansi --no-sort'
FCB_TMUX_OPTS='--tmux=80%,60%'
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
```

The checker names the file and line for invalid Bash syntax or unquoted metacharacters. It also checks the required core variables after loading the effective config.

## A config edit is not used by Ctrl-F

The config is reloaded on every `Ctrl-F`. Exported `FCB_*` variables win over the config, including variables exported before core was sourced and variables exported or changed later in the shell. Check for overrides:

```sh
env | grep '^FCB_'
```

If a setting does not change after a config edit, look for the same name in that list, in a leading assignment on the command line (for example `FCB_PLUGIN=git vim file`), or in a project `.fcb.conf`. Config values are not left exported in the shell, so the list shows only overrides. Use `unset FCB_NAME` to drop a shell override; the config value applies again on the next `Ctrl-F`. Use `fcb-ctl preset size-and-dirs` to load that preset file, and `fcb-ctl get FCB_PRESET_FILE` to check the pointer.

## No colour

Check that `FCB_COLOR=1`, that `lscolors` is in `PATH`, that `--ansi` is in `FCB_FZF_OPTS`, and that `NO_COLOR` is unset or empty. Any non-empty `NO_COLOR` value, including `NO_COLOR=0`, disables colour (for names, rg paths, previews, and the fzf UI). `FCB_FORCE_COLOR=1` forces colour even when `NO_COLOR` or `TERM=dumb` is set; when forcing, core removes `NO_COLOR` from the environment of the fzf process. `FCB_PALETTE=high-contrast` changes the git/fs status colours. These variables work on the command line too: `NO_COLOR=1 fcb DIR`, `FCB_FORCE_COLOR=1 NO_COLOR=1 fcb DIR`, `FCB_COLOR=0 FCB_PALETTE=high-contrast vim file<Ctrl-F>`, or `export FCB_PALETTE=high-contrast` followed by `Ctrl-F`. Without `lscolors`, display rows contain no colour. Colour is applied to the name column before the age prefix, so directories keep their colour and trailing `/` in the first view and after navigation.

## A `.gitignore` rule is ignored

`FCB_GITIGNORE=0` disables `.gitignore` filtering everywhere it is used: fs, fd, rg, and git. `FCB_GITIGNORE=1` is the default. In the picker, `Alt-I` (`FCB_BIND_TOGGLE_GITIGNORE`) flips filtering for the current session across all four plugins, and reloads the list. `fcb-source-fs` reads the `.gitignore` in the listing root and in nested directories reached by deep scan. Lines without a slash prune matching names in that directory and below; lines with a slash are anchored at the directory that owns the `.gitignore` file. `!pattern` lines are kept as exceptions in the same find expression. Put extra patterns in `FCB_EXCLUDE` or a named filter set. The git source uses `git ls-files --exclude-standard` when gitignore filtering is on; when it is off, it lists ignored untracked files too and marks them `!!`.

## `Alt-E` does nothing

No named filter sets are defined, or the binding is empty. Define at least one variable named `FCB_FILTER_SET_<name>` (for example `FCB_FILTER_SET_web='node_modules, dist, *.min.js'`) in the config, in an exported shell variable, or before the command on the same line. The binding is created only when at least one such variable exists when the picker opens. `FCB_FILTER_SETS_ACTIVE='web docs'` starts with those sets active; `Alt-E` adds the next inactive set in alphabetical order and clears all active sets after the last one. `FCB_BIND_SETS_CYCLE=''` disables the key. See [Configuration](configuration.md#junk-exclude-and-named-filter-sets).

## `fcb-ctl mdbook` does not open a browser

Install `mdbook` to build the book when `docs/book/index.html` is missing, and `xdg-open` or `open` to open it. Without an opener the command prints the HTML path.

## The preview is empty

Run the preview helper by hand with the three fields:

```sh
plugins/fs/fcb-preview "" /path/to/file "0 1 f"
```

Check `FCB_PREVIEW_COMMAND` and that the path exists. If you override `FCB_PREVIEW_COMMAND`, include the `--preview` option:

```sh
FCB_PREVIEW_COMMAND='--preview "head -n 40 -- {2}"'
```

## Left/right does nothing

Navigation is on by default. Press `Alt-N`, or set `FCB_NAVIGATION=0`, to turn it off. A non-directory entry returns `ignore`.

## The git plugin shows nothing

Check that the current directory is inside a git repository and that the plugin is selected:

```sh
fcb-ctl get FCB_PLUGIN
fcb-ctl get FCB_SOURCE
```

The source must end in `plugins/git/fcb-git-source`. Run `fcb-ctl check-config` to check the plugin entry config. Outside a repository, the git source prints an empty list and exits 0. Press `Alt-U` to toggle untracked files, and `Alt-I` to show or hide ignored files. Directories with known files are listed, so use right and left to move in and out. If the status glyphs are missing, check `fcb-ctl get FCB_GIT_SHOW_STATUS`; the default is `1`. Command-line assignments such as `FCB_GIT_UNTRACKED=0 fcb -p git` and `FCB_GIT_UNTRACKED=0 <Ctrl-F>` override the config for one run.

## A custom source is not used

Check the hook value with `fcb-ctl get FCB_SOURCE`. The selected plugin entry config sets the hook; an empty value disables it. The source must print 3 tab-separated fields per line: display, return, and user data.

## Run the tests

```sh
make test
```

The suite needs `fzf`, `lscolors`, and `git` in `PATH` for the display and git plugin checks.
