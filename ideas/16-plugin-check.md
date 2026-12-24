# Plugin smoke checker

## Purpose

Give plugin authors a fast feedback loop before running the full suite. `fcb-ctl plugin check NAME|DIR` validates the entry file, required executables, hook output shape, and basic record formatting.

## Behaviour

`fcb-ctl plugin check NAME|DIR` runs these checks and prints one `PASS` or `FAIL` line each, with a final summary `Checked N checks, M errors`:

1. **Resolution.** Find the plugin directory and entry file by the existing name rules. Report missing entry.
2. **Entry config.** Run `fcb-ctl check-config` logic on the entry file: Bash syntax, unquoted metacharacters, then load effective config in a clean `env -i` Bash and check required core variables.
3. **Executables.** Every non-empty hook variable (`FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_BINDINGS`) is an executable path with optional arguments; the first word must resolve with `command -v` or as an executable file. `FCB_PREVIEW_COMMAND` and `FCB_INFO_COMMAND` are option strings and are not executed.
4. **Output shape.** Run each hook in a temp session directory created with `mktemp -d` (removed on exit) and `FCB_MODE=widget`, `FCB_CWD=$PWD`, `FCB_WORD=''`:
   - Source: exit 0 (or document a nonzero "no match" code), every output line has at least 3 tab-separated fields, field 2 non-empty.
   - Filter: feed the source's first 5 records (or a synthetic sample when the source is empty) and check exit 0 and 3-field output with fields 2 and 3 preserved.
   - Bindings: exit 0 and every non-empty line has exactly 3 tab-separated fields; first field non-empty.
   - Result: feed sample field 2 values and check exit 0.
5. **Record formatting.** Reject records with tabs in field 1 or field 2, empty field 2, or CR/LF inside a field. ANSI in field 1 is allowed.
6. **Optional metadata.** When `fcb-<name>.meta` exists, apply the metadata checks from the metadata requirement.
7. **Timeout.** Each hook run is limited with `timeout 5` when available; a timeout is a FAIL with the hook name.

Exit status: `0` when all checks pass, `1` when any check fails, `2` for bad usage or an unknown plugin.

## Design and touchpoints

- Implementation in `scripts/lib/fcb-config.bash` plus the `plugin check` command in `scripts/fcb-ctl`. It sources core only through a clean `env -i` child shell, not into the `fcb-ctl` process.
- Never writes outside the temp session directory and never modifies the user config or bookmark file.
- Completion in `scripts/fcb-ctl-completion.bash` adds `check` and plugin names.
- Docs: `docs/src/fcb-ctl.md`, `docs/src/plugins.md`, `plugins/template/README.md`, `docs/fcb-ctl.1`.

## Edge cases

- Empty source output is valid; filter check then uses a synthetic record `\t/tmp/sample\t0 0 f` and expects it to survive or be dropped according to the plugin's own rules. Print `SKIP` rather than FAIL when the plugin intentionally filters sample data? Choose: check field shape only when output is non-empty.
- A source that needs a git repository or tool: tests create a temp `git init` repo or skip with `SKIP` and a reason when a required tool is missing.
- A bindings line with an empty action is malformed; an empty label is allowed.
- `fcb-ctl plugin check` on the template plugin must pass even though it lists nothing.
- Shell aliases and functions are not available in `env -i`; this is intentional so hooks behave like real picker runs.

## Acceptance checks

- Tests run `plugin check` on `fs`, `git`, `git-status`, and `template` and expect exit 0.
- A fixture plugin with a bad hook (non-executable, missing tab field, tabs in field 2) fails each matching check.
- Summary counts match the printed lines.
- Temp directories are removed after the check.
