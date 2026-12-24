# Preset snapshots and inspection

## Purpose

Let a user capture current settings into a new preset and see what a preset changes before switching to it. Presets stay Bash files in `${XDG_CONFIG_HOME:-~/.config}/fzf-complete`, selected by `FCB_PRESET_FILE`.

## Behaviour

- `fcb-ctl preset save NAME` writes a new preset file `NAME` in the config directory. It refuses to overwrite an existing preset unless `--force` is passed. `NAME` follows the existing preset name rules (`^[A-Za-z0-9_.-]+$`, no `.` or `..`).
- What is captured: every `FCB_*` variable that differs from the defaults loaded from the shipped config template and the selected plugin entry. Context variables (`FCB_SESSION_DIR`, `FCB_BIN`, `FCB_MODE`, `FCB_LINE`, `FCB_POINT`, `FCB_WORD`, `FCB_CWD`, `FCB_CONFIG`, `FCB_PRESET_FILE`) are never written. Each value is written as a quoted Bash assignment with `printf '%q'`; a leading comment states that the file was saved by `fcb-ctl preset save` and when. Hooks and plugin paths may be written as they resolve.
- `fcb-ctl preset show NAME` prints a two-column diff between the current effective settings and the settings after loading `NAME`: variable, current value, and value with the preset. Only differing variables are shown, sorted by name. Missing variables show as empty with a marker.
- `fcb-ctl preset save --print NAME` prints the file content instead of writing it; `fcb-ctl preset show` works without changing `FCB_PRESET_FILE`.
- Existing `preset NAME`, `presets`, and `preset` (current name) keep working.

## Design and touchpoints

- `scripts/fcb-ctl` adds `save` and `show` under the `preset` command. It uses a temporary config file under `${TMPDIR:-/tmp}` (or a `mktemp -d`) that sources the user config with each preset to compute effective values, then removes it. It never calls core internals.
- Defaults come from running the same lookup with an empty config in a temp `FCB_CONFIG` pointing at `$FCB_BIN/../fcb-complete.conf` (or the installed template), so `get` and `show` agree.
- Configuration file edits use the existing write helper in `scripts/fcb-ctl`. `save --force` replaces the file through a temp file and rename.
- Completion in `scripts/fcb-ctl-completion.bash` completes `save`, `show`, `--force`, and `--print`.
- Docs: `docs/src/fcb-ctl.md`, `docs/fcb-ctl.1`, `docs/src/configuration.md`, `README.md`.

## Edge cases

- A preset that sets a variable to empty keeps that line in the snapshot; empty can mean "disabled" on purpose.
- A preset with a syntax error makes `show` print the file, line, and error, and exit 1.
- Values with newlines or single quotes are written safely with `%q`.
- `save NAME` while `NAME` is the active preset and content is identical still requires `--force` to write; without it print "preset exists" and exit 1.
- The config directory does not exist: `save` creates it.

## Acceptance checks

- Tests save a preset after changing options, verify the file content and that selecting it reproduces the values.
- `show` lists only differing variables in sorted order.
- `save` refuses overwrite without `--force` and succeeds with it.
- Context variables never appear in a saved preset.
