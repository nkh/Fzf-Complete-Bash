# Selection

Press `Tab` to mark or unmark the focused entry and move down. Press `Shift-Tab` to mark or unmark and move up. Marks survive reloads and directory changes.

- `Alt-A` marks all matches.
- `Alt-A` with Shift (binding `alt-A`) clears all marks.
- `Alt-T` jumps to the first match.
- `Alt-B` jumps to the last match.

Marks are stored in `$FCB_SESSION_DIR/fs/picks` and disappear when the picker closes. Marks are ignored in bookmark mode.

The info line shows `POS/MATCH (TOTAL)`. When marks exist, it also shows `picked N · SIZE`.

The default result handler uses marks in mark order when they exist. Otherwise it uses the accepted entries in input order.

Press `Enter` to accept:

- In widget mode, the accepted entries are inserted into the command line.
- In `fcb` CLI mode, the raw absolute paths are printed, one per line.

See [Key bindings](bindings.md) for all keys.
