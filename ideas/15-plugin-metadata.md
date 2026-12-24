# Plugin-declared option metadata

## Purpose

Let each plugin describe its options, allowed values, required tools, and hooks in a small metadata file. `fcb-ctl check-config`, `fcb-ctl get`, and plugin validation can use the metadata for better validation and friendlier output without adding plugin knowledge to core.

## Behaviour

- Metadata file lives in the plugin directory as `fcb-<name>.meta` (or `plugin.meta` when the directory has one `fcb-*.conf` with a different base name). Format: line-oriented `key=value` Bash-compatible text with arrays allowed, for example:
  - `PLUGIN_NAME=fs`
  - `PLUGIN_DESCRIPTION='Filesystem picker'`
  - `PLUGIN_BINARIES=(find awk sort lscolors)`
  - `PLUGIN_OPTIONAL_BINARIES=(less)`
  - `PLUGIN_HOOKS=(SOURCE FILTER RESULT BINDINGS)`
  - `PLUGIN_OPTIONS=(FCB_SHOW_HIDDEN FCB_MAXDEPTH FCB_KIND_FILTER)`
  - `PLUGIN_OPTION_FCB_SHOW_HIDDEN_TYPE=bool`
  - `PLUGIN_OPTION_FCB_KIND_FILTER_VALUES='all dirs files'`
  - `PLUGIN_OPTION_FCB_COLOR_TYPE=bool`
  - `PLUGIN_OPTION_FCB_BIND_TOGGLE_HIDDEN_TYPE=key`
- Types: `bool` (`0|1`), `int`, `key` (empty or fzf key name), `enum` (values list), `string`. A missing type means `string`.
- `fcb-ctl plugin validate NAME|DIR` and `fcb-ctl plugin check NAME|DIR` read metadata when present: warn on unknown `FCB_<PLUGIN>_*` options, invalid enum or bool values, missing required hooks, missing required binaries. Without a metadata file, existing checks still run and a note says no metadata was found.
- `fcb-ctl check-config` adds metadata-driven checks for the selected plugin entry and reports `file:line: option=value: expected ...` for bad values.
- `fcb-ctl get` (and later `--json` or grouped output) shows the one-line description from metadata when available; `fcb-ctl get FCB_KIND_FILTER` shows allowed values from metadata.
- Metadata is optional. A plugin without it keeps working with no warning during normal picking.

## Design and touchpoints

- Loader lives in `scripts/lib/fcb-config.bash` (`fcb_plugin_meta_load DIR`), isolated from core. It sources the metadata file in a subshell or parses only `PLUGIN_*` assignments so it cannot run commands or pollute config.
- Bundled plugins get metadata files: `plugins/fs/fcb-fs.meta`, `plugins/git/fcb-git.meta`, `plugins/git-status/fcb-git-status.meta`, `plugins/template/fcb-template.meta`.
- Template plugin ships a commented metadata example and documents the format in `plugins/template/README.md`.
- Docs: `docs/src/plugins.md`, `docs/src/fcb-ctl.md`, `docs/fcb-ctl.1`, `docs/src/helpers.md`.
- No core changes and no option names in core.

## Edge cases

- A metadata syntax error is a validation failure with file and line; it never aborts config loading.
- A metadata option not set in config uses the plugin default; validation must load defaults before checking a variable's value.
- Hooks can be provided by a parent config (`FCB_SOURCE`) rather than the plugin entry; check the effective config, not only the entry file.
- Binary checks use `command -v` and distinguish required from optional binaries.
- Multiple plugins can share option prefixes? Each plugin names only its own `FCB_*` options; a warning names the file that set the unknown option.

## Acceptance checks

- `fcb-ctl get FCB_KIND_FILTER` shows description and allowed values for the fs plugin.
- `check-config` fails on `FCB_SHOW_SIZE=2` (invalid bool) with a clear message.
- Missing metadata is tolerated and reported only by plugin validation.
- Metadata files are covered by static tests for existence and valid Bash syntax.
