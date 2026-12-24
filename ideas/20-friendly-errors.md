# Friendlier error messages

## Purpose

Replace terse failures with a plain sentence and a next step. A message should name the missing command and how to install it, or the bad variable and the file where it came from, so users can fix problems without reading the source.

## Behaviour

- Message format: `fzf-complete: <what failed>. <next step>.` One or two short sentences, no stack noise. Keep the program name prefix so log lines are identifiable.
- Examples:
  - Missing binary in `make check`: `fzf-complete: required command 'find' is not installed. Install GNU findutils and run make check again.`
  - Bad config value in `fcb-ctl check-config`: `fzf-complete: /home/me/.config/fzf-complete/config:12: FCB_HEIGHT is empty. Set a height such as --height=50% or remove the line.`
  - Hook missing: `fzf-complete: FCB_SOURCE is not set. Source the bundled config or set FCB_SOURCE in /home/me/.config/fzf-complete/config.`
  - Hook not executable: `fzf-complete: FCB_SOURCE points to '/x/fcb-source' which is not executable. Run chmod +x on it or fix the path in <config>.`
  - Plugin entry missing: `fzf-complete: plugin 'git' was not found under /path/scripts or /path/user-plugins. Run 'fcb-ctl plugin list' to see installed plugins.`
  - Preset missing: `fzf-complete: preset 'foo' was not found in /home/me/.config/fzf-complete. Run 'fcb-ctl presets' to list presets.`
  - Temp dir failure: `fzf-complete: cannot create a session directory in /tmp. Check TMPDIR and free disk space.`
  - Bad option: `fcb: unknown option '--bogus'. Run 'fcb --help' for valid options.`
- Track the source of a setting where possible: when a value came from an environment variable, name the variable; when from a file, name the file and line. `fcb-ctl check-config` and config load warnings already know line numbers; extend the helper functions to return the origin.
- Exit codes do not change: `2` for usage, `1` for setup/config/I/O, `130` for user abort.
- Keep quiet success: no new messages on normal runs (Makefile stays quiet; no startup chatter).

## Design and touchpoints

- Add message helper functions in `scripts/lib/fcb-common.bash` (`fcb_error TEXT NEXT`) used by standalone helpers; keep them dependency-light. `fcb-ctl` and `fcb` use their existing stderr writes with the same sentence style. Core has only its own few error paths (temp dir, plugin warning in config template) and stays under 400 lines.
- `scripts/fcb-ctl` error paths: plugin lookup, preset lookup, config missing/unreadable, missing editor, check-config failures, mdbook missing. Review every `echo ... >&2; return/exit` and rewrite to the new pattern.
- `scripts/fcb`, `scripts/fcb-plugins`, `scripts/fcb-fs-state`, `scripts/fcb-source-fs`, `plugins/fs/fcb-bookmarks`, `plugins/fs/fcb-result-fs`, and `scripts/lib/fcb-config.bash` are the main files to update. Keep runtime hot paths silent on success.
- `Makefile` dependency check prints missing tools with install hints (for example `fzf 0.70+ (https://github.com/junegunn/fzf#installation)`), and still exits 1.
- Docs: `docs/src/troubleshooting.md` mirrors the new messages and next steps.
- Tests use `assert_contains` on the readable phrase, not on brittle full wording; tests live in existing per-command files plus `t/26-errors.bash`.

## Edge cases

- Error messages must not include secret values or full environment dumps. Paths are okay; truncate very long paths with the normal short-path helper.
- A missing optional tool (less, bat, tree, lscolors) is not an error: preview/info fall back as today and only hint in validation commands.
- Non-interactive runs (`fcb` CLI, tests) must not wait for input after an error.
- Localization is not in scope; keep messages in English, short and clear.
- Multiple errors in one file: report the first error with line number; `plugin check` can report many check lines.

## Acceptance checks

- Tests assert the new next-step text for each listed error path.
- `make check` missing-tool output names the tool and exits 1.
- `fcb-ctl check-config` names file, line, variable, and a fix hint.
- Normal widget and CLI runs produce no extra stderr text.
