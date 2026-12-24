# More git pickers

## Purpose

Add bundled git pickers for commits, branches, and stashes. They reuse the 3.0 hook model: a source lists records, the filesystem filter formats them, preview shows the object, and the result hook prints the chosen reference or runs the chosen git action.

## Behaviour

- New plugin directories: `plugins/git-log/`, `plugins/git-branch/`, and `plugins/git-stash/`. Each has `fcb-<name>.conf`, `fcb-<name>-defaults.bash`, `fcb-<name>-source`, `fcb-<name>-result`, `fcb-<name>-preview`, `README.md`, and `fcb-help`.
- Each plugin reuses the filesystem filter (`plugins/fs/fcb-filter-fs`) for age, size, kind, sorting, and colour. Source records keep the 3-field shape: empty display, return value, `mtime size kind`.
- Commit picker: return value is the short hash. Display after filtering is the hash; preview shows `git show --stat --patch <hash>`; result prints the chosen hash (configurable to `hash` or `hash subject`).
- Branch picker: return value is the branch name. Local branches show with a marker, remote branches are optional with `FCB_GIT_BRANCH_REMOTE=0|1`. Result prints the branch name; a binding can run `git checkout <branch>` through a transform helper.
- Stash picker: return value is `stash@{N}`. Source runs `git stash list` and prints the stash message in field 3. Result prints `stash@{N}`; a binding can run `git stash apply` or `pop` after explicit confirmation.
- Outside a git repository every source prints nothing and exits 0, as the git plugin does today.

## Design and touchpoints

- Files live under `scripts/{git-log,git-branch,git-stash}/`; tests in `t/22-git-pickers.bash`; docs in `docs/src/plugins.md` and each plugin `README.md`.
- Shared git discovery (repo root, scan root, prefix) moves to `scripts/lib/fcb-git-common.bash` so the new sources do not copy the git plugin code. The existing `plugins/git/fcb-git-source` can adopt it later; this change must not alter its output.
- Preview helper receives `{1} {2} {3}` from the filter and uses field 2 as the git object. Missing objects print nothing and exit 0.
- Action bindings are plugin bindings printed as `key<TAB>action<TAB>label`. Empty key values disable the binding.
- No new core hooks and no plugin names in core. Presets may select `git-log`, `git-branch`, or `git-stash` with `FCB_PLUGIN`.

## Edge cases

- A repository with no commits: `git log` fails; the commit source prints nothing and exits 0.
- Detached HEAD: branch source shows the short hash as the current entry and marks it as detached.
- Worktrees and subdirectories: repo root comes from `git -C "$FCB_CWD" rev-parse --show-toplevel`.
- Stash apply/pop with local changes can fail. The action helper prints an error to stderr and leaves the list unchanged.
- Large histories: `FCB_GIT_LOG_LIMIT` (default `500`) limits the log output. Empty or `0` means no limit.

## Acceptance checks

- Each source prints 3-field records inside a repository and nothing outside one.
- Each result hook prints the expected reference in widget and `cli` mode.
- Each preview helper handles a valid object and a missing object.
- Tests cover option overrides, empty repositories, detached HEAD, and disabled bindings.
