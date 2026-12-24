# Usage

## Pick and insert paths with Ctrl-F

Type a full or partial path in Bash, then press `Ctrl-F`.

| Typed word  | What is listed                               |
| ---         | ---                                          |
| *(empty)*   | current directory, one level                 |
| `dir/`      | entries in `dir`                             |
| `dir/foo`   | entries in `dir` whose name matches `foo*`   |
| `~/doc`     | `~` is expanded to `$HOME` before the scan   |
| `$HOME/doc` | `$VAR` is expanded before the scan           |
| `dir/*.txt` | entries in `dir` whose name matches `*.txt*` |

The widget splits the typed word at the last `/` into a directory and a name prefix. It expands `~`, `~/`, and `$NAME`. An unset variable stays literal. Command substitution (`$(...)` and backticks) is not expanded and not executed.

The widget replaces the typed prefix with the selected paths and keeps the text after the cursor. With the multi-select list:

- `Tab` marks or unmarks a row and moves down.
- `Shift-Tab` marks or unmarks a row and moves up.
- `Alt-A` marks all matches. `Alt-Shift-A` clears all marks.
- `Enter` inserts all marked paths, or the focused entry when nothing is marked.
- `Esc` closes the picker and leaves the command line alone.

Insertion rules:

- A directory gets a trailing `/`, with no trailing space.
- A file gets a trailing space, so you can keep typing.
- Directories and files in one selection are separated by one space.
- Each path is quoted for Bash with backslash escapes.
- A path under the current directory is inserted relative to `$PWD`. Otherwise the absolute path is inserted.
- Set `FCB_INSERT_FULL_PATH=1` to always insert absolute paths.

Example: with the cursor after `src/fi`, select `file.go` and `dir/`. The line becomes `src/file.go src/dir/` (with a trailing space after the last file only when the last selected item is a file).

## Print paths with the fcb command

`fcb [DIR...]` opens the same picker for one or more directories (default: current directory) and prints selected absolute paths to stdout, one per line. Pass several directories to list them together; duplicate roots are listed once, and display names are relative to the longest matching root. Set `FCB_START_ROOTS` (newline-separated) to start with several roots when no directory is given on the command line:

```sh
vim "$(fcb)"
cd "$(fcb ~/projects)"
fcb ~/work ~/notes
mapfile -t files < <(fcb)
```

Marked paths are printed too. Without marks, the accepted row is printed. The CLI prints raw absolute paths; it cannot edit the command line that started it. Use `Ctrl-F` for insertion into the current command line.

## Plugins

Choose a built-in plugin for one run:

```sh
fcb --plugin git ~/project
FCB_RG_PATTERN=needle fcb --plugin rg ~/project
```

Or set it for all runs with `fcb --control plugin git`, or `FCB_PLUGIN=git` in the environment. `fcb --control plugin rg fs` sets `rg` as the first plugin and saves both in `FCB_PLUGINS`, so `Alt-p` and `Alt-Shift-P` can switch during a session without another `--control` call. See [Built-in plugins](plugins.md). For optional two-key readline bindings that start fs, rg, or git directly, see [Installation](installation.md#shell-integration).

## Command line options

```text
fcb [DIR...]          choose paths below the DIRs and print them
fcb --plugin NAME     use a built-in plugin for this run
fcb -c, --config FILE use FILE instead of the usual config file
fcb --shell-init      print the Bash widget and helper functions
fcb --completion bash print Bash completion for fcb
fcb --control COMMAND configuration and helper commands
fcb --help, -h        show usage
fcb --version, -V     show version
```

Each target directory is checked before the config load. A missing or non-directory target exits `2` with `fcb: not a directory: ...`. An unknown option exits `2` with `fcb: usage: fcb [OPTIONS] [DIR...]`. An unknown plugin exits `2` with `fcb: unknown plugin: NAME`.

## Exit status

| Code  | Meaning                                                                                               |
| ---   | ---                                                                                                   |
| `0`   | The picker closed normally. Selected paths are printed; if nothing was selected, the output is empty. |
| `1`   | The config could not be loaded, or the picker failed to start.                                        |
| `2`   | Invalid command line arguments or an unknown plugin.                                                  |
| `130` | The picker was cancelled (non-zero exit from `fzf`).                                                  |

## Height toggle

`Alt-H` closes the picker and opens it again at `100%` height. Press `Alt-H` again to return to `FCB_HEIGHT`. The query is kept, and the list is not rescanned in a new session.
