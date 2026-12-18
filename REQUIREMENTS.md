# fzf-complete — requirements for a clean implementation

The product is a Bash
Ctrl-F widget: fuzzy multi-select path completion through fzf. The
implementation should stay well under 300 lines of Bash for the core
widget and list builder.

---

## 1. Purpose

- Bind Ctrl-F (or a configurable key) in interactive Bash.
- Complete the path token under the cursor using fzf.
- optionally Support multi-select and insert paths back into `READLINE_LINE`.

---

## 2. User-visible behaviour

### 2.1 Listing

- Scan the directory implied by the token (or `.` / `$PWD`).
- Default depth: **one level** (no recursive subdirectory walk).
- Optional deep scan: user toggles subdirectory scan; depth is
  configurable (`SUBDIRS_DEPTH` / maxdepth).
- **No result cap.** The user stops the scan or disables deep scan.
  Never truncate the list in the pipeline “for safety.”

### 2.2 Records (internal, on disk / in pipes)

Tab-separated, stable:

```text
mtime_epoch    size_bytes    kind    path    index
```

- `kind` is `d`, `f`, or `l`.
- Paths are absolute (or consistently resolved) for lookup.
- **On-disk records stay plain** (no ANSI colours).

on disk record is generated via tee, it may be used if the user wants to change the type filter

on start the type filter takes all types and thus is not run in the normal pipeline

the file filtering, on name, is done directly by 'find'.

the .gitignore filtering is done diretly by 'find'.

### 2.3 Display rows for fzf

Four fields:

```text
age    size    name    index
```

- `name` is what the user sees (relative or basename; directories may
  show a trailing `/`).
- `index` is a **1-based line number into the entries file**, not a
  second copy of the path.
- fzf: `--with-nth` shows age/size/name; `--accept-nth` returns the
  index.
- On accept, **resolve index → path** from the entries file once.

### 2.4 Colour

- `lscolors` on the **visible name column only**.
- `lscolors` is hard dependency checked at install time.
- Use GNU `cut` + `paste` (or stream-safe equivalent).
- Do not colour stored records.
- Do not buffer the entire stream when colour is off (pass through).

### 2.5 fzf UI

- Use fzf’s own `--info=inline-right` (or equivalent) for match/total
  counts. **Do not** invent a parallel “scan count” file for progress.
- Height is a **single** variable (lines or percent). No separate
  “fullscreen” flag. Toggle height by swapping with a saved value
  (e.g. preferred ↔ `100%`).
- `--ansi` when colours are used.

### 2.6 Insert

- Insert selected paths into the command line (quoting as needed).
- Directories keep a trailing `/` and no forced trailing space;
  files may get a trailing space so the user can continue typing.

---

## 3. List pipeline (architecture rules)

### 3.1 One find

- **GNU find only** for discovery (no `fd` dependency).
- **One find process** per listing. Do not run find twice for
  “discover then prefix” or “discover then clean.”

### 3.2 Predicates belong in find

These are **find arguments**, not extra pipe stages:

| Concern                                                        | How                                                                             |
| ---                                                            | ---                                                                             |
| Max depth                                                      | `-maxdepth`                                                                     |
| Hidden entries                                                 | prune `.*` when hidden is off; if the typed prefix starts with `.`, show hidden |
| Prefix                                                         | `-name 'prefix*'` on the basename                                               |
| Ignore junk (`node_modules`, `.git`, …) and user exclude globs | `-name` / `-path` **`-prune`** when ignore is on                                |

### 3.3 After find

Allowed pipeline stages only:

2. Optional external `FZF_COMPLETE_FILTER` **only when set**; if unset,
   **do not** spawn a no-op process.
3. **Sort**: `sort` on the needed columns only.
   - Default: newest first → sort on mtime column.
   - Dirs first: sort on **kind column**, then mtime. 
4. Optional kind lens (`all` / `dirs` / `files`) for display only.
5. Format for fzf (age, size, name, index).
6. Optional colour of the name column.
7. fzf.

### 3.4 Streaming

- Prefer streaming into fzf so the UI can appear as rows arrive.
- Do not fully materialise the list into temp files **before** starting
  fzf unless a stage truly requires it (e.g. colour with cut/paste).
- When colour is disabled, the path to fzf must stream.

### 3.5 Reload

- Reload bindings must **reuse the same list builder** as the first
  open (same find predicates and stages). No second, divergent
  implementation.
- Prefer **one installed reload script** (or a thin wrapper that
  sources the main library), not rewriting a large script body on
  every Ctrl-F.

---

## 4. Coding rules (from product decisions)

1. **Single height control** — no `FULLSCREEN` + `HEIGHT` duality.
2. **No entry cap** in the scanner or pipeline.
3. **Ignore in find**, not a post-pass path filter for default junk.
4. **Prefix in find**, not a second scan.
5. **Index in field 4**, path resolved on accept/preview/navigation.
6. **Colour last**, name column only, optional `lscolors`.
7. **Config is bash** — `source` a config file; environment variables
   set before load win over the file.
8. **No `eval "printf ..."`** for expansion; use shell parameter
   expansion / `printf -v` / safe forms; reject command substitution
   in the token.
9. **Do not probe fzf capabilities at every run.** Fail at
   `make check` / install if fzf is missing. Require a modern enough
   fzf for features you use (e.g. `change-with-nth`).
10. **Do not generate helper scripts on every invocation.** Install
    small helpers once (`info-cmd`, `sel-sync`, reload entrypoint); at
    runtime set `FZF_COMPLETE_TMP` (or similar) and call them.
11. **Do not write set-definition tables** unless named filter sets
    are actually active.
12. **No dead code** from abandoned designs (fd backend, result cap,
    exclude_engine file generator, dual path columns, scan_count
    progress files, session.env fullscreen hacks).
13. **Target size**: core logic should not approach 1800 lines; a
    focused rewrite should stay **near or under ~500 lines**.

---

## 5. What must not be reintroduced

- `exclude_engine.sh` generated into a cache on each open.
- Cap / “max entries” truncation in the pipeline.
- `fd` as a required or dual code path.
- Carrying the full path in the visible fzf line **and** again for
  accept (use index lookup).
- A home-grown live progress counter file; use fzf’s info counts.
- Runtime `fzf --version` probes to branch behaviour.
- `set | grep` over the whole environment to discover config.
- Sort via awk that rewrites every line only to add a dirs-first key.

---

## 6. features run from fzf(keep small)

- Kind cycle (all → dirs → files).
- Navigation (descend/ascend directories) behind a toggle.
- Preview window.
- Multi-select size feedback in the info line (static helper script).

If a feature needs more than a short function and a bind line, justify
it.

---

## 7. Install / check

- `make check` fails if `fzf` is not installed.
- `make install` installs the main script, `fcb` (path picker) and
  `fcb-ctl` (config and presets), man pages, and **static** helper scripts.

---

## 8. Tests

- Discover: depth, hidden, ignore prune, prefix.
- Sort: mtime order; dirs-first without awk priority column.
- Display: four fields; field 4 is index; path_at resolves.
- Colour: pass-through without `lscolors`.
- Config: sourced bash; pre-set env wins.
- Expand: tilde and `$VAR`; reject `$()` / backticks.
- No dependency on removed symbols (`path_ignore`, `exclude_engine`,
  `cap_records`, `count_stream`).
