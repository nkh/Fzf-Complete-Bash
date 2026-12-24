# Navigation

When navigation is on (`FCB_NAVIGATION=1`), press `Right` on a directory to descend into it and `Left` to go to the parent directory. `Alt-N` toggles navigation for the current session.

Descend and ascend use `fcb-reload` inside `transform(...)`. The helper changes the scan root in `$FCB_SESSION_DIR/fs/state`, clears the prefix, and returns:

```text
reload(<fcb-list>)+clear-query+first
```

The reload command runs the configured source and filter again. If navigation is off, or the focused entry is not a directory, the helper returns `ignore`.

The scan root is shown in the info line. `fcb-info` shortens it with the real fzf width and the space left after the counts, picked count and size, and status messages. `FCB_PATH_WIDTH`, `FCB_PATH_MARGIN`, and `FCB_PATH_TILDE` also apply. Set `FCB_SHOW_TITLE=0` to hide it.

## Cursor memory

Navigation remembers the entry focused in each directory. On ascend the cursor lands on the child directory you left. On descend the cursor lands on the entry you last focused in that directory. The state lives in `$FCB_SESSION_DIR/fs/cursor` and is applied by `plugins/fs/fcb-cursor` on the fzf `load` event. See [Cursor memory](cursor-memory.md).

## Bookmarks

- `Alt-M` bookmarks the current scan root.
- `Alt-'` opens or closes the bookmark list.
- `Alt-R` removes the focused bookmark in bookmark mode, or the current scan root in files mode.

In bookmark mode, `Enter` jumps to the focused bookmark directory and `Esc` returns to the files list. `Alt-'` toggles bookmark mode too. Bookmarks are stored in the file named by `FCB_BOOKMARKS`.

In the git plugin, the ascend key is ignored when the current root contains `.git` (a repository root), so navigation stays inside the repository. In the filesystem plugin, ascend is never blocked by `.git`.
