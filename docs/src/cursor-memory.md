# Cursor memory

Navigation remembers the cursor per directory. When you go up from a child directory, the cursor lands on that child in the parent. When you go down into a directory you visited before, the cursor lands on the entry you last focused there.

The helper is `plugins/fs/fcb-cursor`. It writes a small map to `$FCB_SESSION_DIR/fs/cursor` with one line per directory:

```text
directory<TAB>remembered-entry-path
```

The map stores paths, not row numbers. Paths stay valid when the sort order, filters, hidden setting, or kind lens change.

## Navigation flow

- On descend, `fcb-reload` saves the focused child in the directory being left and looks up the remembered entry for the child.
- On ascend, the focused entry in the child is saved, and the child directory becomes the target in the parent.
- The target is written to `$FCB_SESSION_DIR/fs/cursor-target`. After the `reload(...)` completes, the fzf `load` event runs `fcb-cursor load`.
- The helper finds the target path in `$FCB_SESSION_DIR/list` and prints `pos(N)`. It removes the target after use, so it moves the cursor once.
- When the target is missing or to the first visit of a directory, the helper prints `first`.

The helper reads the same session list and state as the filesystem plugin. The core is not changed for cursor memory.

## Query and edge cases

- Navigation clears the query, so the target entry is visible. A typed prefix is lost on navigation.
- A hidden target with `FCB_SHOW_HIDDEN=0` is absent; the cursor goes to the first row.
- A target removed by a filter set or `.gitignore` is absent; the cursor goes to the first row.
- `FCB_DIRS_FIRST=1` does not affect lookup because lookup uses field 2.
- Bookmarks mode reloads without a target, so the cursor does nothing.
- Marks (picks) are independent of cursor memory.
- Paths with tabs or newlines cannot be stored in the map. The helper ignores an entry that contains a tab or newline.

## Tests

`t/16-cursor.bash` checks cursor saving, descend, ascend, consumed targets, missing targets, tab rejection, and the `load` event binding.
