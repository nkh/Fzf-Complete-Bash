# Introduction

`classic-go` is the Go implementation of `fzf-complete`. It puts the picker, the Bash widget, the preview, the info line, directory bookmarks, persistent picks, built-in plugins, the configuration helper, and the Bash completion into one executable named `fcb`.

The project has three implementations. This book covers the Go implementation and compares it with the other two:

| Name       | Branch    | What it is                                                                                                   |
| ---        | ---       | ---                                                                                                          |
| classic    | `main`    | The original Bash picker: `fzf-complete.bash`, small helper scripts, `fcb` and `fcb-ctl`.                    |
| plugins    | `plugins` | The Bash core with hooks, a plugin system (`fs`, `fd`, `git`, `rg`), cursor memory, sources and leader keys. |
| classic-go | `go`      | This single Go executable with classic behavior, built-in plugins, and `FCB_*` settings.                     |

See [Comparison of implementations](comparison.md) for the full feature table.

## Goals

- One self-contained executable. No helper scripts, plugin files, or runtime data files are needed.
- Create the config file automatically from a built-in template when it is missing.
- Follow the plugin implementation: built-in `fs`, `git`, and `rg` plugins, multiple start roots, plugin switching, cursor memory, named sources, leader keys, project config, nested `.gitignore` filtering, runtime `.gitignore` toggle, and preview zoom.
- Provide `--control` for config editing, presets, bindings, checks, plugin selection, embedded documentation, and install hints. It replaces the separate `fcb-ctl` script.
- Generate Bash completion for `fcb` itself with `--completion bash`.
- Read the Bash-style config file without executing arbitrary shell code.
- Keep every file of this implementation and all of its documentation in the `classic-go/` directory on its own branch.

## Documentation

- This mdBook: `classic-go/docs/`. Build it with `make book`, or build and open the embedded copy with `fcb --control mdbook`.
- Man page: `classic-go/man/fcb.1`. Install it with `make install` and read it with `man fcb`.
- Short overview: `classic-go/README.md`.
