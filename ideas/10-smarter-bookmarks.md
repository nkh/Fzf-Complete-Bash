# Smarter bookmarks

## Purpose

Keep the current bookmark picker behaviour, and make the bookmark file easy to manage from `fcb-ctl`. The plain-text file stays one absolute directory path per line, so existing bookmark files work as they are.

## Behaviour

- `plugins/fs/fcb-bookmarks` keeps its current actions: `list`, `add`, `remove`, `toggle`, `enter`, `escape`. `add` still adds the scan root, `list` prints 3-field records, and bookmark mode works as today.
- New `fcb-ctl bookmarks` command group:
  - `fcb-ctl bookmarks` lists the bookmark file path and the saved directories, one per line.
  - `fcb-ctl bookmarks edit` opens the bookmark file in `$EDITOR` (fallback `vi`). It creates the parent directory and an empty file first when needed. It validates after the editor closes and reports duplicate or relative lines without deleting user data.
  - `fcb-ctl bookmarks add DIR` resolves `DIR` with `pwd -P` and appends it when missing. `fcb-ctl bookmarks remove DIR` removes one exact matching line using a temporary file and rename. Both print a short result message.
  - `fcb-ctl bookmarks path` prints the resolved bookmark file path for scripts.
- All commands honour `-f FILE`/`--config-file FILE` for the config file and `FCB_BOOKMARKS` for the bookmark file. `FCB_BOOKMARKS` default stays `${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks`.
- Optional future format: names and tags are out of scope for this step. If added later, the first field stays the path, and legacy lines with only a path keep working. The migration rule is documented before any format change.

## Design and touchpoints

- `scripts/fcb-ctl` adds the `bookmarks` command and one help block. The bookmark file read/write helpers live in `scripts/lib/fcb-bookmarks.bash` so `fcb-ctl` can be tested without core.
- `plugins/fs/fcb-bookmarks` keeps ownership of picker state. No core changes.
- Bash completion in `scripts/fcb-ctl-completion.bash` completes the `bookmarks` subcommands and bookmark paths for `remove`.
- Docs: `docs/src/fcb-ctl.md`, `docs/fcb-ctl.1`, `docs/src/helpers.md`, and `plugins/fs/README.md`.

## Edge cases

- The bookmark file does not exist: `list` prints nothing and exits 0; `edit` creates it; `add` creates parent directories.
- A line with surrounding spaces is not equal to the resolved path; `remove` matches exact lines only and reports a miss.
- Symlinked paths are stored as resolved `pwd -P` paths, as the picker does today.
- Concurrent picker and CLI edits: `remove` rewrites through a temporary file in the same directory and renames it, so a picker reading the old file still gets a complete file.
- An empty or unreadable file is reported with a clear error and exit 1 for write commands.

## Acceptance checks

- Existing `t/09-bookmarks.bash` tests pass unchanged.
- New tests cover `fcb-ctl bookmarks` list, add, remove, path, edit with a stub `EDITOR`, and a missing file.
- Completion tests cover the new subcommands.
