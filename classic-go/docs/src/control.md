# Control command and completion

`fcb` is one executable. It does not need `fcb-ctl`, helper scripts, plugin files, or a copy of the documentation next to it. The `--control` option replaces the old control script, and `--completion` generates Bash completion for `fcb` itself.

## Self-created config

When the config file does not exist, `fcb` creates it from a template built into the binary. This happens on a normal picker run and on control commands (`get`, `set`, `preset --write`, `plugin`, `config`). The template has comments and every setting commented out, so the defaults stay active until you edit it.

The default path is:

```text
${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config
```

If the path is not writable, the picker still runs with defaults; commands that must write the config report an error.

## `fcb --control COMMAND`

| Command               | Effect                                                                                 |
| ---                   | ---                                                                                    |
| `config`              | Create the config if needed and open it with `$EDITOR` (default `vi`)                  |
| `get`                 | Print every effective setting as `KEY = value`                                         |
| `get KEY`             | Print one effective setting; `FCB_*` names are accepted                                |
| `set KEY VALUE`       | Write `KEY=VALUE` to the config file, replacing an existing line                       |
| `bindings`            | Print the effective `FCB_BIND_*` values without the prefix                             |
| `presets`             | List the preset names and short descriptions                                           |
| `preset NAME`         | Print `export KEY='value'` lines for `eval`                                            |
| `preset NAME --write` | Write the preset values to the config file                                             |
| `preset ?`            | List presets and all effective settings                                                |
| `plugin`              | Print the configured plugin                                                            |
| `plugin NAME...`      | Validate and save `FCB_PLUGIN=<first>` and `FCB_PLUGINS=<all in order>` in the config  |
| `plugins`             | List the built-in plugins                                                              |
| `completion bash`     | Print the Bash completion script                                                       |
| `mdbook`, `docs`      | Build the embedded HTML book and open it; print its path if no browser opener is found |
| `install --print`     | Print the shell lines that load the widget and completion                              |
| `check-config`        | Load the config and print `ok`; on error print the problem and exit `1`                |
| `version`             | Print the version                                                                      |
| `help`                | Print this command list                                                                |

### Settings and binding values

`get KEY` and `set KEY VALUE` use `FCB_*` names. The `set` key must start with `FCB_` and use only letters, digits, and underscore. Values are written with shell quoting when they contain spaces or special characters, so they read back unchanged.

`bindings` lists the fzf key bindings (not the shell widget `BIND_KEY`).

### Presets

The presets are the same numbers as the old control script:

| Name  | Effect                                 |
| ---   | ---                                    |
| `0`   | reset to defaults                      |
| `1`   | size column + directories first        |
| `2`   | preview visible                        |
| `3`   | navigation on                          |
| `4`   | git-tracked source command             |
| `5`   | ignore junk + common build directories |
| `6`   | hide hidden files by default           |
| `7`   | files only                             |
| `8`   | directories only                       |
| `9`   | search depth 3                         |
| `10`  | scan subdirectories                    |
| `11`  | height 100%                            |
| `all` | size + dirs + preview + nav + subdirs  |

Use a preset for one run with:

```sh
eval "$(fcb --control preset 1)"
fcb
```

Or save it:

```sh
fcb --control preset 5 --write
```

### Embedded documentation

`fcb --control mdbook` writes a single HTML book to:

```text
${XDG_CACHE_HOME:-~/.cache}/fzf-complete/book/index.html
```

The pages are embedded from `docs/src/` when the binary is built. The command opens the page with `xdg-open` or `open` when available; otherwise it prints the file path.

### Install lines

`fcb --control install --print` prints the two shell lines with the executable path filled in:

```sh
eval "$(/path/to/fcb --shell-init)"
eval "$(/path/to/fcb --completion bash)"
```

Add them to `~/.bashrc`. The completion line works with `source <(...)` or `eval "$(...)"`.

## Bash completion

Print the completion script with either command:

```sh
fcb --completion bash
fcb --control completion bash
```

Both print the same script. Load it in Bash with:

```sh
eval "$(fcb --completion bash)"
```

The function is `_fcb_completions` and is registered for `fcb`. It completes:

- options: `--help`, `--version`, `--shell-init`, `--completion`, `--control`, `--plugin`
- plugin names after `--plugin`: `fs`, `git`, `rg`
- control subcommands: `help`, `config`, `get`, `set`, `bindings`, `presets`, `preset`, `plugin`, `plugins`, `completion`, `mdbook`, `docs`, `install`, `check-config`, `version`
- setting names after `--control get` or `--control set`
- preset names after `--control preset`
- plugin names after `--control plugin`
- `bash` after `--control completion`
- directory names for normal `fcb [DIR...]` arguments

Only `bash` is supported for the completion argument. Any other value prints a usage error and exits `1`.

## Exit status

| Command result                                                                                           | Exit code |
| ---                                                                                                      | ---       |
| Success                                                                                                  | `0`       |
| Config load or write error, bad key, unknown preset/plugin/control command, unsupported completion shell | `1`       |
| Unknown plugin passed to `fcb --plugin`                                                                  | `2`       |
