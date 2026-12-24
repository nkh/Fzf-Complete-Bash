# git plugin

List files and directories known to git instead of scanning the filesystem. The plugin keeps the fs plugin's filter, result, preview, info, and help hooks. Inside a git repository it lists tracked files and untracked files that are not ignored, plus the directories that contain them. Directories make the list navigable: descend reloads the source for the new directory. `Alt-U` toggles untracked files on and off. `Alt-I` toggles `.gitignore` filtering for the session (ignored files appear with `!!` status); `FCB_GITIGNORE=0` disables it at startup. Outside a repository it prints an empty list.

The two-character git status column is shown by default (`FCB_GIT_SHOW_STATUS=1`). Set `FCB_GIT_SHOW_STATUS=0` to hide it. `FCB_PALETTE=high-contrast` selects stronger colours. `FCB_STATUS_COLOR_CLEAN`, `FCB_STATUS_COLOR_CHANGED`, `FCB_STATUS_COLOR_ADDED`, `FCB_STATUS_COLOR_DELETED`, and `FCB_STATUS_COLOR_RENAMED` override one status colour each. Directories show the status glyph of the files inside them: a directory with modified files shows ` M`, and a directory with untracked files only shows `??`.

## Files

- `fcb-git.conf`: entry config sourced by the core config template. Sources the fs plugin (sibling `../fs` or `$FCB_BIN/../plugins/fs`) and `fcb-git-defaults.bash`, then sets `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS`.
- `fcb-git-defaults.bash`: plugin option defaults (`FCB_GIT_UNTRACKED`, `FCB_GIT_SHOW_STATUS`, `FCB_GIT_SHOW_CLEAN`, `FCB_GIT_PREVIEW_WINDOW`, `FCB_BIND_GIT_UNTRACKED`). The preview window defaults to `right:65%:wrap`; `FCB_PREVIEW_WINDOW` is the shared fallback.
- `fcb-git-source`: hook for `FCB_SOURCE`. Runs one `git ls-files -z` (plus untracked when enabled), adds the directories that contain the selected files, filters paths in one awk pass, reads metadata with one batched `stat`, and formats records in awk. It has no per-file `stat` loop and no Bash loop over all files. When status is shown, a recursive `git status` runs in parallel and directory status is aggregated from the files inside.
- `fcb-git-filter`: hook for `FCB_FILTER`. Runs the shared fs filter with `FCB_SHOW_FULL_PATH=0`, so entries under ROOT display relative to ROOT.
- `fcb-git-bindings`: prints the fs bindings plus the untracked toggle.
- `fcb-git-state`: flips the untracked flag in `$FCB_SESSION_DIR/git/state`.
- `scripts/fcb-gitignore`: shared session toggle for `.gitignore` filtering.

Display paths are relative to the scan ROOT when an entry is in ROOT or under it. The plugin does not show full paths in the name column.

The plugin directory can be anywhere. Its entry resolves its own directory, and it uses `FCB_FS_DIR` (set by the fs entry) to find the shared fs helpers.

## Use

```sh
fcb-ctl plugin git
fcb-ctl check-config
```

`fcb-ctl plugin git` writes `FCB_PLUGIN=git` into the core config file. The config template then sources `plugins/git/fcb-git.conf`.

## Tests

The plugin has its own tests in `t/13-git.bash` and `t/27-git-dirs.bash`. They cover the entry config, tracked and untracked files, directories, directory glyphs, navigation reloads, prefix and glob matching, the fs filter, the untracked toggle, command-line variables, outside-repository behavior, and the bindings hook.

```sh
bash t/13-git.bash
bash t/27-git-dirs.bash
```

See `docs/src/plugins.md` and `docs/src/helpers.md` in the mdBook.
