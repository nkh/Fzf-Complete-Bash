# template plugin

The `template` plugin is an empty starting point for a new plugin. It has every file a plugin can use, with comments that say what each file gets, when it runs, what it must print, and what it must return. It selects and runs cleanly, but it lists no entries until you add discovery code.

## Files

- `fcb-template.conf`: entry config. Runs when the core config loads. Resolves this directory, sources the defaults file, and sets the six hooks and the help file.
- `fcb-template-defaults.bash`: option defaults, including `FCB_TEMPLATE_PREVIEW_WINDOW` (default `right:65%:wrap`; `FCB_PREVIEW_WINDOW` is the shared fallback). Sourced by the entry file and by every helper. Add your `FCB_TEMPLATE_*` options here.
- `fcb-template-common.bash`: shared library for state load and save, record printing, and a sample title. Sourced, never run directly.
- `fcb-source-template`: `FCB_SOURCE` hook. Runs when the picker opens and on each reload. Prints 3-field records: display, return value, user data.
- `fcb-filter-template`: `FCB_FILTER` hook. Runs after the source. Formats, colours, filters, and sorts records. The sample passes valid records through.
- `fcb-result-template`: `FCB_RESULT` hook. Runs once after accept. Prints the exact insertion text in widget mode, or raw values in cli mode.
- `fcb-bindings-template`: `FCB_BINDINGS` hook. Runs once when the picker opens. Prints `key<TAB>action<TAB>label` lines. The sample binding is disabled while `FCB_BIND_TEMPLATE_ACTION` is empty.
- `fcb-preview-template`: `FCB_PREVIEW_COMMAND` helper. Runs when fzf needs a preview for the focused record. Gets the three record fields as arguments.
- `fcb-info-template`: `FCB_INFO_COMMAND` helper. Runs when fzf refreshes the status line. Prints one short line.
- `fcb-template-state`: state helper. Bindings call it silently to change view state in `$FCB_SESSION_DIR/template/state`.
- `fcb-list-template`: reload command. Bindings call it through fzf's reload action. Runs the source and filter again and saves the session list.
- `fcb-help`: help text file, opened by the help key in a pager.
- `README.md`: this guide.

## Start a plugin from the template

1. Copy this directory anywhere, for example to `~/my-plugins/mytool`.
2. Rename the entry file to `fcb-mytool.conf`. The other file names can stay, or you can rename them to match your plugin; update the entry file and the helper `script_dir` comments if you do.
3. Set the variable names in `fcb-template.conf` and defaults to your own `FCB_` names. Keep the prefix rule: all config, option, and context names start with `FCB_`.
4. Fill in `fcb-source-template` with discovery code. Print records with the shared `template_record` function, or with `printf` using two literal tab characters and a newline. Field 1 is shown in fzf and searched. Field 2 is returned. Field 3 is yours and is never read by core.
5. Update `fcb-filter-template` if you want to format or colour field 1. Keep field 2 and field 3 unchanged for the result helper.
6. Update `fcb-result-template` to turn accepted field 2 values into the exact text to insert. Check `FCB_MODE`: `widget` inserts into the command line, `cli` prints raw output.
7. Add keys in `fcb-bindings-template` and state changes in `fcb-template-state` as needed. Quote helper paths with `${var@Q}` inside fzf actions, never with `$(printf '%q' ...)`.
8. Select the plugin with `fcb-ctl plugin /path/to/mytool` or set `FCB_PLUGIN` to its directory path. Run `fcb-ctl check-config`.
9. Run the picker and test each helper by hand as described in `docs/src/plugin-internals.md`.

## Options

The defaults live in `fcb-template-defaults.bash`. The `FCB_TEMPLATE_*` names are examples; rename them for your own plugin.

| Variable                      | Default          | Meaning                                                     |
| ---                           | ---              | ---                                                         |
| `FCB_TEMPLATE_DIR`            | plugin directory | directory of the template plugin; set by the entry file     |
| `FCB_TEMPLATE_PREVIEW_WINDOW` | `right:65%:wrap` | preview window; `FCB_PREVIEW_WINDOW` is the shared fallback |
| `FCB_TEMPLATE_MODE`           | `default`        | sample option; the template source does not read it         |
| `FCB_TEMPLATE_LIMIT`          | `100`            | sample option; the template source does not read it         |
| `FCB_TEMPLATE_TOGGLE`         | `0`              | sample state flag; `0` or `1`                               |
| `FCB_BIND_TEMPLATE_ACTION`    | empty            | sample key; empty disables the sample binding               |

## Use the template as a plugin

The template is a bundled plugin. Select it with `fcb-ctl plugin template` or with `FCB_PLUGIN=template`. The picker opens with an empty list and no error. The status line shows the current word or directory and the counts.

## Tests

The template and the shell recipe are covered by `t/15-template.bash`. Run it with `bash t/15-template.bash`, or run the full suite with `bash t/run.bash`.
