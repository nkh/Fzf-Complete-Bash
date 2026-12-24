# Richer fcb options

## Purpose

Make one-off picker sessions easy to script without environment prefixes. `fcb` accepts several start directories as separate roots, plus `--query`, `--plugin`, `--preset`, `--config`, and `--kind`. The picker still uses the same hooks and 3-field records.

## Behaviour

- Usage: `fcb [OPTIONS] [DIR...]`. Zero directories mean the current directory; one means today's behaviour; two or more mean multiple scan roots in that order.
- Options:
  - `-p, --plugin NAME|DIR`: existing option.
  - `--preset NAME`: existing option.
  - `-c, --config FILE`: existing option.
  - `-q, --query TEXT`: initial fzf query, passed as `--query=TEXT`.
  - `-k, --kind all|dirs|files`: initial filesystem kind lens (`FCB_KIND_FILTER`), rejected for non-fs plugins only if the plugin does not define the variable.
  - `-h, --help`, `-V, --version`, `--`: existing.
- Multiple roots require a filesystem source change. Today `FCB_ROOTS` is an internal array from word splitting, and `fs/state` stores a single `root=`. Add an optional plugin context variable `FCB_START_ROOTS`: newline-separated absolute directories supplied by `fcb` for the first listing. When non-empty, `fcb-source-fs` uses it instead of `FCB_CWD` (and ignores the typed-word single root), and `fcb-filter-fs` shows each path relative to the root that contains it. Navigation (`descend`/`ascend`) continues from the first root and clears `FCB_START_ROOTS` from state; or the state stores `roots=(...)`. Choose: store `roots` as a Bash array in `fs/state` and keep `root=${roots[0]}` for existing helpers.
- `--query` sets an initial query in both widget and cli mode? For `fcb` CLI only; the widget keeps its typed word and fzf query empty. `fcb` passes it through `FCB_INITIAL_QUERY`; core appends `--query=` when set and no height restart query exists.
- Unknown option or non-directory argument exits 2 with usage. Directory resolution uses `pwd -P`.
- `fcb` prints results one per line and exits 130 on abort, as today.

## Design and touchpoints

- `scripts/fcb` parses repeated positional directories and the new flags, checks each directory, resolves them, exports `FCB_CWD` (first root) and `FCB_START_ROOTS` (newline list, or `FCB_ROOT_LIST`), and options through existing env variables (`FCB_PLUGIN`, `FCB_PRESET_FILE`, `FCB_CONFIG`, `FCB_KIND_FILTER`).
- Core adds one context variable `FCB_INITIAL_QUERY` (or a small append in `_fcb_run_session`); if added, it goes in context list and docs. Keep it as a generic context variable, not a plugin option.
- `plugins/fs/fcb-fs-common.bash` `fcb_state_load` fills `roots` from `FCB_START_ROOTS` when state has no root; `fcb_state_save` writes `roots=(...)` plus `root`. `plugins/fs/fcb-source-fs` loops over `roots`. `plugins/fs/fcb-filter-fs` normalises display names against the longest matching root.
- Docs: `docs/src/fcb.md`, `docs/fcb.1`, `docs/src/usage.md`, `plugins/fs/README.md`; completion for `fcb` in `scripts/fcb-ctl-completion.bash`.
- Presets may set `FCB_START_ROOTS` too, but CLI arguments win.

## Edge cases

- Relative directories are resolved once in `fcb` from the caller's `$PWD` before core changes anything.
- Duplicate roots are removed while keeping order.
- A directory that disappears between parse and source prints the usual source error and exits 1.
- `--kind` for a non-fs plugin: `fcb` checks that `FCB_KIND_FILTER` is set after loading core; if empty/unset, print a clear error and exit 2 rather than silently ignoring.
- `--query` with leading `-` needs `--` or `--query=-text`; both forms work.
- A root that is a prefix of another root: filter picks the longest matching root for relative display.

## Acceptance checks

- `fcb DIR1 DIR2` lists files from both roots with correct relative display names.
- `fcb --query foo --kind dirs DIR` passes the query and lens to the plugin.
- Invalid directory or bad option exits 2 before anything is sourced.
- Navigation from a multi-root listing stores a single root state and reloads normally.
- Static tests still show no plugin option names in core.
