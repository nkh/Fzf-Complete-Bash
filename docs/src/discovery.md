# Discovery (`find` / `fd`)

## Default pipeline

1. Expand the word (`~`, `$VAR`).
2. If it contains glob metacharacters `* ? [`, use `compgen -G` + `find -files0-from`.
3. Otherwise list under the parent directory with prefix filter on the basename.
4. Optional `FZF_COMPLETE_FILTER` pipeline.
5. Sort by mtime (and optionally directories first).

## Depth and subdirectories

| Variable | Default | Role |
|----------|---------|------|
| `FZF_COMPLETE_MAXDEPTH` | `1` | Depth when subdirectory scan is **off** |
| `FZF_COMPLETE_SCAN_SUBDIRS` | `0` | `1` = scan deeper using `SUBDIRS_DEPTH` |
| `FZF_COMPLETE_SUBDIRS_DEPTH` | `5` | Depth when scan is **on** |

Toggle subdirectory scan inside fzf with **alt-d** (rescans the list).

```bash
export FZF_COMPLETE_SCAN_SUBDIRS=1
export FZF_COMPLETE_SUBDIRS_DEPTH=5

# Or a fixed deep walk without the toggle:
export FZF_COMPLETE_MAXDEPTH=4
export FZF_COMPLETE_FIND_TYPE=f
```

## `fd` vs `find`

When `FZF_COMPLETE_USE_FD=auto` and `fd` is on `PATH`, discovery uses `fd` for the walk and GNU `find -files0-from` only to attach mtime/size/kind — same record format either way.

```bash
export FZF_COMPLETE_USE_FD=0                # force find
export FZF_COMPLETE_FIND_TYPE=f             # files only
```

## Custom source

```bash
export FZF_COMPLETE_SOURCE='bash ~/share/fzf-complete/examples/git-source.bash'
```

Must emit `mtime\tsize\tkind\tpath` lines. Kind ∈ `f,d,l`.
