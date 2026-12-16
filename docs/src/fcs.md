# `fcs` — presets and configuration command

`scripts/fcs` is one file with two modes: **sourced** it applies presets to
your current shell; **executed** it operates on the persistent configuration
file. `make install` puts a runnable copy on your `PATH`
(`$PREFIX/bin/fcs`) — no sourcing, no make needed to configure.

## Sourced mode (presets)

```bash
S=1 . /path/to/share/fzf-complete/scripts/fcs
```

| `S=` | Effect |
|------|--------|
| `0` | Reset to built-in defaults |
| `1` | Size column + directories first |
| `2` | Preview on |
| `3` | Navigation (left/right) |
| `4` | Git-tracked source |
| `5` | Filter node_modules/build/… |
| `6` | Hide hidden files by default |
| `7` | Files only (`FIND_TYPE=f`) |
| `8` | Directories only (`FIND_TYPE=d`) |
| `9` | `MAXDEPTH=3` |
| `10` | Scan subdirectories (`SCAN_SUBDIRS=1`) |
| `11` | Height 100% (`FULLSCREEN=1`) |
| `all` | Size + dirs-first + preview + navigation + subdirs |
| `?` | Help + sorted list of **all** current options and bindings |

```bash
S=? . scripts/fcs
S=0 . scripts/fcs                 # clean slate
S=7 . scripts/fcs                 # files only for this shell
S=10 . scripts/fcs                # subdirectory scan
```

`S=?` prints every known `FZF_COMPLETE_*` key (including runtime binds such as
`alt-d` / `alt-p` / `alt-z` / `alt-f` (kind lens) / `alt-s` (height) / `alt-n` / `alt-.`).

## Standalone mode (subcommands)

Not everyone wants to source a file or run make to change configuration.
Executed, `fcs` reads and writes the persistent config file instead:

| Command | Effect |
|---------|--------|
| `fcs config [--key KEY]` | Open the config in `$EDITOR` (jump to `KEY`) |
| `fcs get [KEY]` | Effective values — env > config > default, tagged by source |
| `fcs set KEY VALUE` | Write a key to the config file (other lines preserved) |
| `fcs bindings` | The effective bindings table (your configured keys) |
| `fcs doc` | Build/open the mdbook documentation |
| `fcs sets [edit]` | List the named filter sets / edit them |
| `fcs presets` | List the sourced-mode presets |
| `fcs completion bash` | Print a bash completion script for `fcs` |
| `fcs version` | Version string |
| `fcs install --print` | Manual-install lines for your shell rc |

```bash
fcs set FZF_COMPLETE_MAX_ENTRIES 5000   # persistent, no editor trip
fcs get FZF_COMPLETE_BIND_TOGGLE_SIZE    # debugging: env, config, or default?
fcs bindings                             # your key map, at a glance
fcs completion bash > ~/.local/share/bash-completion/completions/fcs
```

`fcs` with no arguments (or `--help`) prints the subcommand list. All output
is plain text and composes with `grep` and pipes.

See **fcs(1)** for the full manual.
