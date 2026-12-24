# fcb

```sh
fcb [OPTIONS] [DIR...]
```

`fcb` opens the same picker as `Ctrl-F` at one or more `DIR` arguments (default: the current directory). It prints the selected paths to standard output, one absolute path per line. A `DIR` can be a directory path or `NAME:` for a named bookmark from the bookmark file. Duplicate roots are removed while keeping order.

Use it in scripts and command substitutions:

```sh
vim "$(fcb)"
cd "$(fcb ~/projects)"
```

To insert paths into the command line you are typing, press `Ctrl-F` instead.

## Options

| Option                        | Effect                                               |
| ---                           | ---                                                  |
| `-p, --plugin NAME\|DIR`      | use a plugin for this picker only                    |
| `--preset NAME`               | load the preset file `NAME` for this picker only     |
| `-c, --config FILE`           | use `FILE` for this picker; repeat for several files |
| `-q, --query TEXT`            | set the initial fzf query                            |
| `-k, --kind all\|dirs\|files` | set the initial filesystem kind lens                 |
| `-h, --help`                  | print usage                                          |
| `-V, --version`               | print `fcb 3.0 (<commit SHA1>)`                      |
| `--`                          | end of options                                       |

`--plugin` takes a bundled plugin name such as `git`, `fd`, or `rg`, or a plugin directory path. Use `--preset` to try a shipped preset without changing the config file. Use `--config` to run with another config file; repeat it to load several files in order. These options set the matching `FCB_*` variables for this run only.

`--query` passes the initial query through `FCB_INITIAL_QUERY` and adds `--query=TEXT` to fzf. Use `--query=-text` when `TEXT` starts with `-`. `--kind` sets `FCB_KIND_FILTER` to `all`, `dirs`, or `files`. If the selected plugin does not define `FCB_KIND_FILTER`, `fcb` prints an error and exits 2. Multiple `DIR` arguments use `FCB_START_ROOTS`; the filesystem, fd, and rg plugins scan all roots. Navigation from a multi-root list continues from the first root and stores a single root.

Examples:

```sh
fcb --plugin git ~/project
fcb -p rg --preset preview
fcb -c ~/.config/fzf-complete/work-config
fcb -c base.conf -c local.conf ~/project
fcb --query TODO --kind files ~/work ~/notes
fcb work:
```

## Behaviour

`fcb` sets `FCB_MODE=cli`, resolves each `DIR` with `pwd -P`, sets `FCB_CWD` to the first root, sets `FCB_START_ROOTS` when directory arguments are given, and calls the public core entry `fcb_complete_cli`. A named bookmark root `NAME:` is looked up in the bookmark file: `NAME  : directory`. Relative directories are resolved from the caller's current directory. Bad options and non-directory arguments exit 2 before core is sourced. The configured result hook prints the result. The default result handler prints raw absolute paths with no quoting, no directory slash, and no trailing space. Marks made with `Tab` are printed too, in mark order. With no marks, the accepted entry is printed. Core removes `FCB_SESSION_DIR` on exit.

## Completion

Bash completion for `fcb` loads when core is sourced. It completes options, plugin names for `--plugin`, preset names for `--preset`, config files for `--config`, kind values for `--kind`, directory paths, and named bookmarks as `NAME:` for `DIR`.

## Exit status

| Code  | Meaning                                                          |
| ---   | ---                                                              |
| `0`   | Success.                                                         |
| `1`   | Core is missing or setup failed.                                 |
| `2`   | Bad usage, directory, bookmark, plugin, preset, config, or kind. |
| `130` | The picker was cancelled or nothing was selected.                |

See [Selection](selection.md) and [Plugins](plugins.md).
