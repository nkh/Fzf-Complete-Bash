# Git source

This document covers all git-specific behaviour. Keep git code out of the core library. Put it in a separate script or example with its own tests and documentation.

## Behaviour

- The picker lists one directory at a time, but the user must see whether subdirectories contain changes.
- Git status glyphs are prepended to the path in the display. Files that are not changed get two spaces prepended so the names align.
- The source lists files under the current `ROOT`, not the whole repository.

## Listing files under ROOT

`git ls-files` can be given a directory and only files under that directory are listed:

```sh
git ls-files -- ':(glob)dir/*'
```

Use the current `ROOT` relative to the repository root. Include tracked files, and decide whether to include untracked files with `git ls-files --others --exclude-standard`. Deleted files are in the index but not on disk; skip them or show them with a deleted glyph.

The source contract stays the same as other sources: print `mtime<TAB>size<TAB>kind<TAB>path` per line. The core adds the index, sorts, displays, and inserts as usual.

## Status glyphs

Get the status with `git status --porcelain=v1 -z` from the repository root. Map each path to a short glyph:

| Status | Glyph |
| --- | --- |
| modified | `M` |
| added | `A` |
| deleted | `D` |
| renamed | `R` |
| untracked | `?` |
| conflicted | `U` |
| unchanged | two spaces |

The glyph is a display column, not part of the path field. The entries file keeps the plain path. The display row gets the glyph prefix before the name. Unchanged files get two spaces so all names align.

## Subdirectory changes

A directory row gets a marker when any file in its subtree has a change. Compute this from the status list: for each changed path, mark every parent directory up to the repository root. Show the marker in the directory row, for example a `*` or a coloured dot. This tells the user that a subdirectory has changes without listing its contents.

## Separate script

Put this in `scripts/fcb-git` or in `examples/git-source.bash`. The core only runs the source command and displays the records. The git script handles `ROOT`, `git ls-files`, status glyphs, and directory markers.

The script needs a way to pass the glyph column to the display. Options:

1. Add an optional fifth field to the source record for a display prefix. The core keeps the path field plain and puts the prefix before the name.
2. Let the source print display rows directly. This breaks the single pipeline and is not recommended.

Option 1 keeps the core small and works for any source that wants a prefix.

## Edge cases

- Not inside a git repository: show an error message and fall back to the filesystem source.
- A file is both modified and renamed: choose one glyph and document the priority.
- A path contains spaces or newlines: use `-z` output and NUL-safe parsing.
- Large repositories: `git status` can be slow. Cache the status for the session and refresh on reload.
- Submodules and ignored files: document whether they are listed.
- `ROOT` is above the repository root: clamp to the repository root or show an error.

## Code touchpoints

New script `scripts/fcb-git` or updated `examples/git-source.bash`, an optional display-prefix field in the core pipeline, config for the git source, tests with a temporary git repository, and a new documentation page.
