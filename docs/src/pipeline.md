# List pipeline

Each listing uses one `find` process and a short set of stages. When
`FZF_COMPLETE_SOURCE` is set, that command replaces `find` and no `find`
runs.

## Records

The entries file holds one plain record per line:

```text
mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path<TAB>index
```

`kind` is `f`, `d` or `l`. `path` is absolute. `index` is the 1-based line
number in the entries file. The entries file is written once with `tee` and
contains no ANSI colour.

## Find predicates

These concerns are `find` arguments, not later pipe stages:

- `-maxdepth` for the scan depth (default 1).
- `-name 'prefix*'` for the typed basename prefix.
- `-name '.*' -prune` for hidden entries when `SHOW_HIDDEN=0` and the
  prefix does not start with `.`.
- `-name ... -prune` for junk names, user excludes, active
  `FZF_COMPLETE_FILTER_SET_<name>` patterns and root `.gitignore` patterns.
- `! -name` / `! -path` exceptions for `!pattern` lines in the root
  `.gitignore`.
- `-type` only when `FIND_TYPE` is not `fdl`.

Active filter set patterns and `.gitignore` lines go into the same `find`
expression. There is no generated exclude engine script and no second pass.

## Custom source

When `FZF_COMPLETE_SOURCE` is set, the widget runs that shell command and
expects four tab-separated fields per line:

```text
mtime<TAB>size<TAB>kind<TAB>path
```

The command replaces filesystem discovery. `examples/git-source.bash` uses
`git ls-files` to list only git-tracked files. Filter sets and `.gitignore`
pruning are find predicates, so they do not apply to a custom source.

## Stages after find

1. Normalise the find output to four fields.
2. Optional `FZF_COMPLETE_FILTER`. This stage is absent when the variable is
   empty.
3. Sort:
   - default: `sort -t $'\t' -k1,1rn` (newest mtime first)
   - dirs first: `sort -t $'\t' -k3,3 -k1,1rn` (kind column, then mtime)

   No awk priority column is added.
4. Add the index with `awk ... { print $0, NR }`, write the entries file with
   `tee`, and continue with the same stream.
5. Kind lens: `all` passes rows through, `dirs` keeps kind `d`, `files` keeps
   kind other than `d`.
6. Format: `age`, `size`, `name` and `index`.
7. Colour: when on and `lscolors` is installed, `cut` and `paste` put colour
   on the name column only. When off, rows go straight to fzf without a
   buffer.
8. fzf reads the stream.

## Display rows

```text
age<TAB>size<TAB>name<TAB>index
```

fzf uses `--with-nth=1,2,3` when the size column is on, else `1,3`.
`--accept-nth=4` returns the index. The widget reads the path for that
index from the entries file once.

## Reload

`fcb-reload` sources the library and calls the same `_fc_scan` or `_fc_render`
functions. The first open and every reload use one builder. The widget does
not generate scripts on each run. Static helpers read `FZF_COMPLETE_TMP`.
