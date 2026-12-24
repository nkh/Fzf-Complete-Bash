# Examples

Hooks are commands. Core runs them directly, without `bash -c`. Put each example in its own executable file and point the matching `FCB_*` variable at that file.

## Custom source

A source prints three tab-separated fields: display, return, and user data. It reads the context from the environment: `FCB_WORD`, `FCB_CWD`, `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_MODE`, and the loaded configuration.

```bash
#!/usr/bin/env bash
# List the two newest backup files with a display label.
set -u
[[ -d $FCB_CWD ]] || exit 0
cd -- "$FCB_CWD" || exit 0
for file in $(ls -t ./*.bak 2>/dev/null | head -2); do
    path=$FCB_CWD/${file#./}
    printf '%s\t%s\t%s\n' "newest ${file#./}" "$path" "0 $(stat -c %s -- "$path") f"
done
```

Enable it:

```sh
FCB_SOURCE=/path/to/my-source
```

Keep the default filter and result hook. The default filter reads the `mtime size kind` data in field 3. Set `FCB_FILTER=` when your source prints field 1 ready for display and you do not want the default filter to reformat it.

## Custom filter

A filter reads records on stdin and writes records to stdout. Keep field 2 and field 3 unchanged:

```bash
#!/usr/bin/env bash
# Show file names in upper-case letters in the display field.
set -u
awk -F'\t' -v OFS='\t' 'NF >= 3 { print toupper($2), $2, $3; next } { print }'
```

Enable it:

```sh
FCB_FILTER=/path/to/my-filter
```

The source still does discovery. The filter must not run find again or change the return path.

## Custom result hook

The result hook reads accepted field 2 values on stdin, one per line. It prints the exact text to insert into the command line, or raw paths in cli mode. Check `FCB_MODE` when both modes need different output.

```bash
#!/usr/bin/env bash
# Quote every accepted path for the command line.
set -u
while IFS= read -r path; do
    [[ -n $path ]] || continue
    printf '%s ' "${path@Q}"
done
```

Enable it:

```sh
FCB_RESULT=/path/to/my-result
```

If the hook exits non-zero or prints nothing, core leaves the command line unchanged.

## Custom bindings hook

A bindings hook prints `key<TAB>fzf-action<TAB>label` lines. Call the default bindings first to keep the default keys. Quote command paths with `${variable@Q}`:

```bash
#!/usr/bin/env bash
# Keep the default bindings and add one preview toggle.
set -u
source "$FCB_BIN/lib/fcb-common.bash" || exit 1
fcb_require FCB_BIN || exit 1
"$FCB_BIN/../plugins/fs/fcb-bindings-fs" || exit 1
state_command="$FCB_BIN/../plugins/fs/fcb-fs-state"
state_command=${state_command@Q}
list_command="$FCB_BIN/../plugins/fs/fcb-list"
list_command=${list_command@Q}
printf '%s\t%s\t%s\n' 'alt-g' "execute-silent($state_command set-kind files)+reload($list_command)+first" files-only
```

The label is for tools such as `fcb-ctl bindings`. Core uses only the key and the action. A later binding for the same key replaces an earlier binding.

## Config for a custom plugin

Put the hooks in one plugin entry file. Core reads only that entry file from the plugin directory:

```sh
# ~/my-plugins/mytool/fcb-mytool.conf
source "$FCB_BIN/../plugins/fs/fcb-fs.conf"
FCB_SOURCE="$HOME/my-plugins/mytool/fcb-mytool-source"
FCB_RESULT="$HOME/my-plugins/mytool/fcb-mytool-result"
```

Select it:

```sh
fcb-ctl plugin "$HOME/my-plugins/mytool"
fcb-ctl check-config
```

Bundled plugin names are looked up under `$FCB_BIN/../plugins`. A plugin in another directory is selected by its directory path.

## Git plugin

The git plugin is a complete bundled example with an entry config, a source, a bindings hook, defaults, a state helper, a README, and tests:

```sh
fcb-ctl plugin git
bash t/13-git.bash
```

Read [Plugins](plugins.md) for the full file list and code.
