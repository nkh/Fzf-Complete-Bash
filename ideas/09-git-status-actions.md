# Quick actions in the git plugin status mode

## Purpose

Let a user act on files from inside the git-status picker: stage, unstage, preview the diff, and filter rows by status. The plugin already writes the porcelain status for each listed file to `$FCB_SESSION_DIR/git/status`, so the actions need no new record fields and no core changes.

## Behaviour

- New bindings, each controlled by a `FCB_BIND_GIT_STATUS_*` variable (empty disables the key):
  - Stage the focused or selected files: `git add --` in the repository root.
  - Unstage: `git restore --staged --` (with a fallback to `git reset HEAD --` when needed).
  - Diff preview toggle: preview shows `git diff -- <path>`; untracked files show `git diff --no-index /dev/null <path>`.
  - Status filter cycle: `all`, `changed`, `modified`, `staged`, `untracked`, `deleted`, `conflicted`. The filter reads the active value from `$FCB_SESSION_DIR/git/state`.
- After stage, unstage, or a status-filter change, the list reloads with `reload(<fcb-list>)` and the existing status column updates.
- Action helpers run `git -C "$repo_root"`, never assume `FCB_CWD` is the repository root, quote paths, and print nothing on stdout unless they are a transform helper.
- A transform helper always prints one valid fzf action and exits 0, even on error (`ignore` on error, message on stderr).

## Design and touchpoints

Files under `plugins/git/`:

- `fcb-git-actions`: handles `stage VALUE...`, `unstage VALUE...`, `preview PATH`, and `filter-cycle`. No core changes.
- `fcb-git-bindings`: new hook that calls `plugins/fs/fcb-bindings-fs` and adds the status keys, the same way `fcb-git-bindings` extends the git plugin. `fcb-git-status.conf` sets `FCB_BINDINGS` to this helper.
- `fcb-git-filter`: reads `filter` from `$FCB_SESSION_DIR/git/state` and drops rows that do not match. The default `all` keeps current output unchanged.
- `fcb-git-preview`: uses `FCB_PREVIEW_COMMAND` override for diff preview when enabled, otherwise keeps `plugins/fs/fcb-preview`.

The status file contract stays `absolute-path<TAB>XY`. Stage/unstage read `{+2}` for the selected field 2 values or `{2}` for the focused value. The helper ignores the literal unexpanded token `{+2}` and prints a status message instead.

## Edge cases

- Deleted files cannot be staged with `git add -- path` on older git; use `git add -A -- path` for a deleted index entry.
- A merge conflict has status `UU`, `AA`, `DD`, and others. The `conflicted` filter matches any `U` in either column.
- Running an action outside a repository or after the repository moved prints a short error and `ignore`.
- Selected rows can include untracked files; stage handles them, unstage treats them as a no-op.
- Paths with spaces, quotes, and leading dashes are safe: every command uses `--` before paths.
- Filtering to a status with no rows shows an empty list and an info hint such as `no staged files`.

## Acceptance checks

- Tests use a temporary git repository and verify index state after stage and unstage.
- The filter cycle keeps record fields 2 and 3 unchanged.
- Preview mode shows a real diff for a modified file and a new-file diff for an untracked file.
- Empty binding variables remove the matching keys from `fcb-git-bindings` output.
