# Path display & insertion

## List vs insert

These are independent.

| `SHOW_FULL_PATH` | `INSERT_FULL_PATH` | List shows | Inserted on the command line |
|------------------|--------------------|------------|------------------------------|
| `0` (default) | `0` (default) | Relative to listing dir | Relative to `$PWD` if under `$PWD`, else absolute |
| `0` | `1` | Relative | Always absolute |
| `1` | `0` | Absolute | Relative to `$PWD` if under `$PWD`, else absolute |
| `1` | `1` | Absolute | Always absolute |

## Directories

- In the **list**, directories are shown with a trailing `/`.
- On the **command line**, directories keep `/` and get **no trailing space** (so you can continue typing).
- **Files** get a trailing space after insertion.

## Multi-select

Selections are separated by a single space. Example:

```bash
subdir/ file.txt 
```

## Title line

With `SHOW_TITLE=1` (default):

```text
> query                                              ~/proj  3/10 (25)
```

| Piece | Meaning |
|-------|---------|
| `~/proj` | Current listing directory (shortened) |
| `3` | Index of the highlighted row among filtered matches |
| `10` | Filtered match count |
| `(25)` | Total entries fed to fzf |

Requires fzf ≥ 0.48 for the numeric fields.
