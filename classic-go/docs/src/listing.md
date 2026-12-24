# Listing and filters

## Discovery

The default `fs` plugin walks the target directory itself. It does not start `find`. For each entry it records `mtime`, `size`, `kind`, and the absolute `path`. Kinds are `f` (regular file), `d` (directory), `l` (symlink), and special types `p`, `s`, `c`, `b` when they occur.

- Default depth is one level (`FCB_MAXDEPTH=1`).
- `Alt-D` toggles deep scan. Deep scan uses `FCB_SUBDIRS_DEPTH` (default `5`). `FCB_SCAN_SUBDIRS=1` starts with deep scan on.
- `FCB_FIND_TYPE` limits the kinds to include. Default `fdl` keeps files, directories and symlinks.
- There is no result cap.

The typed name prefix filters the top-level names: an entry is kept when its name matches `<prefix>*` in the current directory. On descend or ascend the prefix is cleared.

Other built-in plugins (`git`, `rg`) replace discovery; see [Built-in plugins](plugins.md).

## Hidden files, junk and excludes

- `Alt-.` toggles hidden files for the session.
- `FCB_SHOW_HIDDEN=0` starts with hidden files pruned, unless the typed prefix starts with `.`.
- `FCB_IGNORE_JUNK=1` prunes the names in `FCB_JUNK` (default `.git node_modules`).
- `FCB_EXCLUDE` adds more prune patterns, separated by spaces.

A prune pattern without `/` matches the entry name. A pattern with `/` matches the entry path. Patterns support `*`, `?`, and `[class]` globs. A pruned directory is not walked, so its contents are hidden too.

## `.gitignore` and the runtime toggle

When `FCB_GITIGNORE=1` (default), the `fs` plugin reads `.gitignore` in every directory it visits. Nested files apply to their own directory and below, and the deepest matching rule wins.

- Blank lines and `#` comments are skipped.
- A line without `/` matches a file or directory name at any depth.
- A line with `/` is anchored at the directory that owns the file.
- A leading `**/` matches any number of parent directories, and `**` matches across directories.
- A trailing `/` matches directories only.
- Lines starting with `!` are exceptions: a later matching exception keeps an entry that another rule matched.

The `git` plugin uses git's own `.gitignore` handling (including nested files), and the `rg` plugin passes ignore handling to ripgrep.

`Alt-I` (`FCB_BIND_TOGGLE_GITIGNORE`) toggles `.gitignore` filtering for the current session in `fs`, `git`, and `rg`. The prompt shows the result after the rescan. To change the starting value, edit `FCB_GITIGNORE` and reopen the picker.

## Named filter sets

Define a set with a variable whose name ends with the set name:

```sh
FCB_FILTER_SET_web='node_modules, dist, *.min.js'
FCB_FILTER_SET_python='__pycache__, *.pyc'
FCB_FILTER_SETS_ACTIVE='web python'
```

Patterns in a set are comma-separated. They become prune rules like `FCB_EXCLUDE` patterns: no `/` matches a name, with `/` matches a path.

`Alt-E` cycles the active sets for the session. Set names are sorted. Each press adds the next set. After the last set, the next press clears all active sets. Once cleared, the sets stay cleared for this session and do not fall back to `FCB_FILTER_SETS_ACTIVE`.

## Kind lens

`Alt-F` cycles the lens:

- `all`: every entry
- `dirs`: only kind `d`
- `files`: everything except kind `d`

The starting lens is `FCB_KIND_FILTER` (`all`, `dirs`, or `files`).

## Sorting and display rows

Entries sort with directories first when `FCB_DIRS_FIRST=1`. `FCB_SORT_MODE` chooses the order:

- `mtime` (default): newest `mtime` first, then path alphabetically
- `alpha`: name alphabetically, then path

Each entry gets a 1-based index. Rows passed to fzf have four tab-separated fields:

```text
age    size    name    index
```

In the `git` plugin with status shown, the name field starts with a two-character status prefix such as ` M ` or `?? `, and the list always uses relative names. fzf shows `age` and `name` by default, or `age`, `size` and `name` when the size column is on. It accepts field 4 (the index). On accept, the port looks up the path from the entries file.

- `name` is relative to the scan root; directories show a trailing `/`.
- `FCB_SHOW_FULL_PATH=1` shows absolute paths instead (not for `git`).
- `name` is coloured with `lscolors` when `FCB_COLOR=1` and the command is on `PATH`.
- The age column is compact (`12s`, `5m`, `3h`, `2d`, `4M`, `1Y`).

## Custom source

`FCB_SOURCE` replaces the built-in walk in the `fs` plugin. It is a shell command run with `bash -c`. It must print one record per line, with tab-separated fields:

```text
mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
```

Lines with fewer than four fields are skipped. The port still sorts the records and assigns indices. The output of the custom source is not passed through `FCB_FILTER`.

Example: list only git-tracked files:

```sh
FCB_SOURCE='git ls-files -z | xargs -0 stat -c "%Y\t%s\tf\t%n"'
```

Named sources (`FCB_SOURCES_<name>`) accept the four-field format or a shorter three-field format, and are selected during a session. See [Named sources, leader keys and project config](sources.md).

## Filter pipeline

`FCB_FILTER` is a shell command run with `bash -c` after discovery. It receives full paths on stdin, one per line, and writes the paths to keep on stdout:

```sh
FCB_FILTER="grep -Ev '/(dist|build)/'"
```

Only entries whose path appears in the output are kept. The pipeline runs before sorting and indexing. Stderr is discarded. It applies to `fs`, `git`, and named sources, but not to the `FCB_SOURCE` command or the `rg` plugin.
