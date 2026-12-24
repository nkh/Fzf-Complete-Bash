# User plugin directory and plugin management

## Purpose

Discover plugins from a user-owned folder in addition to `$FCB_BIN`, and make custom plugins easy to list, validate, and remove. Bundled plugins stay under `$FCB_BIN`.

## Behaviour

- New option `FCB_PLUGIN_DIR` for the user plugin folder. Default: `${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/plugins`. Empty disables the user folder.
- Plugin resolution order for a plugin name: a directory path (contains `/`) resolves directly; then `$FCB_BIN/<name>`; then `$FCB_PLUGIN_DIR/<name>`. The first directory containing an entry file wins. Entry file rules are unchanged: `fcb-<basename>.conf`, or the single `fcb-*.conf` in the directory.
- `fcb-ctl plugin list` prints one line per discovered plugin: name, source (`bundled` or `user`), path, and active marker for `FCB_PLUGIN`. A `--json` mode may be added later.
- `fcb-ctl plugin validate NAME|DIR` checks the entry file and helper files. Checks: entry file exists and is valid Bash; every non-empty hook command points to an existing executable; every helper has a shebang; the plugin directory has a `README.md`; optional executables named by the plugin metadata exist. It prints one `PASS` or `FAIL` line per check and exits 1 on any failure.
- `fcb-ctl plugin remove NAME` removes `$FCB_PLUGIN_DIR/<name>` only (never a bundled plugin). It requires the directory to be under `$FCB_PLUGIN_DIR` after resolution, prints what it would delete unless `--yes` is passed, and refuses when `FCB_PLUGIN` points to it unless `--force` is passed. It never follows a symlink outside `FCB_PLUGIN_DIR`.
- Existing `fcb-ctl plugin NAME|DIR` uses the same resolution and accepts user plugin names.

## Design and touchpoints

- Resolution logic lives in `scripts/lib/fcb-config.bash` so `fcb-ctl` and tests share it. Entry config loading in `fcb-complete.conf` uses the same order; it may call a tiny helper or repeat the short lookup (keep `fcb-complete.conf` simple and sourceable without core).
- `scripts/fcb-ctl` gains `plugin list|remove|validate` and `--json` is left out of this step. Completion in `scripts/fcb-ctl-completion.bash` completes `list`, `remove`, `validate`, and user plugin names.
- Docs: `docs/src/fcb-ctl.md`, `docs/src/plugins.md`, `docs/fcb-ctl.1`, `plugins/template/README.md`.

## Edge cases

- A plugin name containing `/` or `..` is treated as a path, not a user plugin name. `plugin remove` rejects names with `/`, `..`, or a leading `.`.
- Both bundled and user plugin share a name: the bundled one wins; `plugin list --all` shows the shadowed user copy with a note.
- A broken user plugin directory must not break core config loading; print one warning to stderr and keep the current hook values.
- `plugin remove` on an empty or missing directory exits 1 with a clear message.
- Symlinks in `FCB_PLUGIN_DIR` are checked with `realpath`; a link that points outside is refused.

## Acceptance checks

- Tests create a user plugin directory, list it, select it with `plugin`, and validate it.
- `plugin remove` deletes only inside the user folder and requires `--yes`.
- Bundled plugin names resolve before a user plugin with the same name.
- Broken entry files produce warnings, not a sourcing abort.
