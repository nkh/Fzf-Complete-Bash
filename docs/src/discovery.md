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

## Candidate cap (breadth-first)

`FZF_COMPLETE_MAX_ENTRIES` (default 10000, `0` = unlimited) bounds every scan.
While a cap is active the enumeration order is **breadth-first**, so the
visible sample covers the shallowest content of the whole tree instead of one
deep subtree:

- `fd` — BFS natively, the stream is simply cut at the budget;
- `bfs` — used as a breadth-first `find` drop-in when installed (helps most
  on cold caches; on a warm cache it performs like `find`);
- GNU `find` fallback — one pass, each row tagged with its depth (`-printf
  '%d\t…'`), sorted by depth, tag stripped. Depth-1 scans (the default)
  skip this: flat order already is breadth-first, so plain `find` runs
  without the tagging and sorting step.

With `FZF_COMPLETE_MAX_ENTRIES=0` no cap exists at all and none of this
machinery runs — plain `find`/`fd` output the tree directly, which is the
fastest possible scan.

When the cap trips, the info line shows a persistent `[10000+]` chip and
`select-all` is disabled for the session (a truncated list must not be
wholesale-accepted). Type a query to narrow, or raise the cap.

## Custom source

```bash
export FZF_COMPLETE_SOURCE='bash ~/share/fzf-complete/examples/git-source.bash'
```

Must emit `mtime\tsize\tkind\tpath` lines. Kind ∈ `f,d,l`.
