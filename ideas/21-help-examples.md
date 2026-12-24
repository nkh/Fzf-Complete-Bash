# Per-command help examples

## Purpose

Support short help pages per `fcb-ctl` command so users see two or three real examples instead of scanning one long usage block. Examples should cover the most common tasks and mention the exact config file or preset when relevant.

## Behaviour

- New syntax: `fcb-ctl help [COMMAND]` and `fcb-ctl COMMAND --help` (also `-h`) for every command:
  - `help` alone prints the existing general usage, plus a one-line hint to run `fcb-ctl help COMMAND`.
  - `help set`, `help get`, `help bindings`, `help preset`, `help presets`, `help plugin`, `help check-config`, `help config`, `help mdbook`, `help completion`, `help install`, `help bookmarks`, `help version` print a short page: usage line, one-sentence description, two or three examples with a comment line, and related commands.
- Example pages (content must match real commands):
  - `help preset`: `fcb-ctl preset size-and-dirs` (turn on size and dirs first), `fcb-ctl preset all` (turn on every option), `fcb-ctl presets` (list presets).
  - `help set`: `fcb-ctl set FCB_HEIGHT '--height=40%'` (change height), `fcb-ctl set FCB_SHOW_HIDDEN 0` (hide dotfiles), `fcb-ctl -f ./test.conf set FCB_COLOR 0` (edit another file).
  - `help plugin`: `fcb-ctl plugin git` (select git), `fcb-ctl plugin /path/to/myplugin` (choose by directory), `fcb-ctl plugin list` (list installed). Include `plugin check NAME` once that feature lands.
- Unknown command to `help` prints `unknown command: X` and the command list, exits 2.
- `--help` handling is shared with top-level parsing so `fcb-ctl -f FILE COMMAND --help` works and shows the same page as `help COMMAND`.
- Man page `docs/fcb-ctl.1` and mdBook `docs/src/fcb-ctl.md` remain the long reference; they link to the examples rather than duplicating everything.

## Design and touchpoints

- Help text lives in one data structure/function in `scripts/fcb-ctl` (`show_help [command]`) so the main command parser and `help` command use the same output. Keep each page under 20 lines.
- Option parsing currently rejects `--help` after the command; add an early scan of arguments for `-h|--help` before the subcommand runs (but after extracting `-f FILE` so `-f` is not treated as a command).
- Completion in `scripts/fcb-ctl-completion.bash` completes `help` with the command list.
- Docs: `docs/src/fcb-ctl.md`, `docs/fcb-ctl.1`; tests in `t/07-fcb.bash` or a new `t/27-help.bash`.
- No core changes.

## Edge cases

- `fcb-ctl -f FILE --help` prints general help, not an error for missing FILE.
- `fcb-ctl help -f FILE set` should either work or print a clear usage error; choose: global options come before the command only (`fcb-ctl -f FILE help set`).
- Commands that need arguments still print their per-command help and exit 0.
- The `completion bash` help page shows the exact completion registration lines? Keep it short: how to print completion and source it.
- Help output must not contain private `_fcb_*` function names.
- If a command is added later, add its page in the same change; a test checks that every command in the top-level list has a help page.

## Acceptance checks

- `fcb-ctl help set` prints usage, description, and at least two examples containing `fcb-ctl`.
- `fcb-ctl preset --help` matches `fcb-ctl help preset`.
- `fcb-ctl help nosuch` exits 2 with a list of commands.
- Every command shown in general help has a help page (test loops the command list).
