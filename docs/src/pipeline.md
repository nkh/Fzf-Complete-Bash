# Pipeline

Core runs one pipeline for each picker session:

```text
$FCB_SOURCE | $FCB_FILTER | tee "$FCB_SESSION_DIR/list" | fzf ... > "$FCB_SESSION_DIR/out"
```

Core runs the hooks directly. There is no extra `bash -c` wrapper. Core skips a hook when its variable is empty. If both are empty, fzf gets an empty list.

Source and filter stream straight into `tee` and fzf. The `tee` copies the filtered records to `$FCB_SESSION_DIR/list` at the same time; it does not wait for the full list before fzf starts. A height toggle restarts fzf with that file, so core does not run the source or filter again.

Start time is a primary rule. Core adds no wrapper process to the startup pipeline. The filter uses no loops.

## Source stage

The default source is `$FCB_BIN/../plugins/fs/fcb-source-fs`. It reads `FCB_WORD`, `FCB_CWD`, and any saved state. It splits the word with `fcb_split_word`, then runs one find with all scan roots. find prints the records directly, so the source uses no loop subshell and no awk process.

The find predicates belong in the source:

| Concern             | How                                                                                      |
| ---                 | ---                                                                                      |
| Max depth           | `-maxdepth`                                                                              |
| Hidden entries      | prune `.*` when hidden is off; keep hidden when the prefix starts with `.` or has a glob |
| Junk names          | `-name` prune rules from `FCB_JUNK`                                                      |
| Exclude globs       | `-name` or `-path` prune rules from `FCB_EXCLUDE`                                        |
| Named filter sets   | `-name` or `-path` prune rules from active `FCB_FILTER_SET_*`                            |
| `.gitignore` rules  | prune rules from root and nested `.gitignore` files; `!` rules are kept as exceptions    |
| Type filter         | `-type f`, `-type d`, or `-type l` from `FCB_FIND_TYPE`                                  |
| Name prefix or glob | `-name "$prefix*"` for a literal prefix, `-name "$prefix"` for a glob                    |

The default source prints 3-field records:

```text
<TAB>absolute path<TAB>mtime size kind
```

Display field 1 is empty. Field 2 is the absolute path with the scan root resolved by `pwd -P`. Field 3 holds `mtime` in epoch seconds, `size` in bytes, and `kind` (`f`, `d`, or `l`). Records are plain: no ANSI colour and no index.

The git plugin replaces `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS`. Its source is `$FCB_BIN/../plugins/git/fcb-git-source`. It prints records in the same 3-field format for files known to git, inside the repository and under the current scan roots. Its filter wraps the filesystem filter to show git status.

## Filter stage

The default filter is `$FCB_BIN/../plugins/fs/fcb-filter-fs`. It reads source records on stdin and splits each line at the first two tabs. Tabs in field 3 stay as they are.

The filter does these steps:

1. Drop records that do not match the kind lens (`all`, `dirs`, or `files`).
2. Build the display field: age, size when `FCB_SHOW_SIZE=1`, and name. Add a trailing `/` to directories.
3. Apply name colour with `lscolors` when `FCB_COLOR=1` and `lscolors` exists.
4. Sort with directories first or by newest first.
5. Write 3-field records again with field 2 and field 3 unchanged.

With `FCB_COLOR=0`, or when `lscolors` is not installed, these steps run as one streaming pipeline: `awk` prepares the sort keys, `sort` orders the rows, and a second `awk` builds the display field. With colour on, the pipeline writes one sorted record file, then three process substitutions read it in parallel: the prefix, one `lscolors` call for all names, and the rest (slash, path, data). `lscolors` reads names by redirection and is run with `exec`, so no extra Bash subshell waits for it. `paste` joins the streams and writes the final 3-field records straight to output. The record file is removed before exit.

The display name is relative to the scan root unless `FCB_SHOW_FULL_PATH=1`. Field 1 may contain ANSI colour codes and spaces. Malformed input lines are dropped with one warning on stderr.

## fzf stage

Core calls fzf with:

```text
--multi --delimiter=$'\t' --with-nth=1 --nth=1 --accept-nth=2
```

Core then appends the complete fzf option strings from `FCB_FZF_OPTS`, `FCB_LAYOUT`, `FCB_BORDER`, `FCB_PREVIEW_COMMAND`, `FCB_PREVIEW`, and `FCB_INFO_COMMAND`. It adds the help header and binds, the height toggle bind, the core `enter` and `esc` binds, and then the bindings hook lines. It adds the height or tmux option last, with the saved query after a height restart. The option string is cached in the shell and reused while every `FCB_*` value except the context variables stays the same, so later Ctrl-F presses skip the bindings hook.

The user sees and searches field 1. fzf writes accepted field 2 values to `$FCB_SESSION_DIR/out`.

## Preview and info commands

`FCB_PREVIEW_COMMAND` and `FCB_INFO_COMMAND` are complete fzf option strings. The default preview option runs `fcb-preview {1} {2} {3}`. fzf quotes the placeholders and passes the three record fields to the helper. The default info option runs `fcb-info`; fzf sets `FZF_*` variables for it. Both helpers are outside the source/filter pipeline.

## Result stage

Core checks the fzf exit status and `$FCB_SESSION_DIR/out`.

- If fzf exits non-zero or `$FCB_SESSION_DIR/out` is empty, core returns no result text.
- Otherwise core runs `$FCB_RESULT` with the field 2 values on stdin and writes its stdout to `$FCB_SESSION_DIR/result`.
- If that hook exits non-zero or prints nothing, core returns no result text.
- Otherwise `_fcb_run_session` stores the result in `_FCB_SESSION_RESULT`. The widget puts it into the word span. `fcb_complete_cli` prints it with a newline.

The default result helper turns accepted paths into word-quoted insertion text in widget mode, or raw absolute paths in cli mode. It uses the picks file `$FCB_SESSION_DIR/fs/picks` when that file is not empty.

## Reload

A height toggle does not run the source and filter again. Core restarts fzf with `$FCB_SESSION_DIR/list` and the saved query in `$FCB_SESSION_DIR/query`.

Other reloads happen inside the running fzf:

- List reloads use `reload(<command>)`. The command prints 3-field records. Default bindings call `$FCB_BIN/../plugins/fs/fcb-list`, which runs `$FCB_SOURCE | $FCB_FILTER` again and prints the result.
- State toggles use `execute-silent(...)`. Default bindings call `$FCB_BIN/../plugins/fs/fcb-fs-state`, which updates `$FCB_SESSION_DIR/fs/state`.
- Computed actions use `transform(<command>)`. The command prints one fzf action string. Default bindings call `$FCB_BIN/../plugins/fs/fcb-reload` and `$FCB_BIN/../plugins/fs/fcb-bookmarks`.

The git plugin keeps the default `fcb-list`, so reloads in the git plugin run `$FCB_SOURCE | $FCB_FILTER` with the git source and git filter hooks.
