# Overview

`fzf-complete` is fuzzy path completion for Bash, with a small `Ctrl-F` habit at its heart. Type part of a path, tap `Ctrl-F`, pick one or more entries in fzf, and they land on your command line. That is the short version. This page is the longer one.

The project keeps a deliberately small core and pushes the interesting work into plugins. Records are three tab-separated fields: display text, return value, and user data. Core shows field 1, returns field 2, and stays out of field 3. If you like tiny engines and big toolboxes, this is that kind of project.

## The core idea

- One widget, bound to `Ctrl-F` by default, and one CLI, `fcb`.
- A config file that is just Bash, reloaded on every picker open.
- Hooks for source, filter, result, bindings, preview, and info. Leave a hook empty to turn it off.
- A plugin is a directory with an entry file, `fcb-<name>.conf`, and whichever helpers it needs.
- The core owns the window, hooks, context, word span, and cleanup. Everything else lives in plugins and helpers.

## Pick and insert paths

- Press `Ctrl-F` to open the picker on the word under the cursor.
- The word is split into a directory part and a file prefix. Type `src/fi` and the picker lists matching entries in `src/`.
- `~`, `~/`, and `$NAME` expand in the typed word. Globs in the directory part work too.
- `Tab` marks or unmarks an entry and moves down. `Shift-Tab` does the same and moves up. Marks survive reloads and directory changes.
- `Alt-A` marks all matches, `Alt-Shift-A` clears them, and `Alt-T` / `Alt-B` jump to the first or last match.
- `Enter` accepts. `Esc` closes the picker and leaves the line alone.
- Inserted directories end with `/`; inserted files end with a space so you can keep typing.
- Paths follow what you typed: `~` stays `~`, absolute stays absolute, and relative paths stay relative. Quoting is handled for the command line.
- Open with `fcb [DIR]` instead to print raw absolute paths, one per line. It is handy in scripts and command substitution, and exits `130` when you cancel.

## Find and filter files

- Hide or show dotfiles with `Alt-.`.
- Show or hide files ignored by `.gitignore` with `Alt-I`.
- Toggle deep scanning with `Alt-D`, or start with subdirectories enabled.
- Skip junk such as `.git` and `node_modules` by default, and add your own exclude globs.
- Honour the root `.gitignore`, including `!` exceptions.
- Cycle the kind lens with `Alt-K`: all entries, directories only, or files only.
- Define named filter sets such as `web` or `docs`, then cycle them with `Alt-E`.
- Sort directories first, or by newest first, and show or hide the size column with `Alt-S`.
- Name colours come from `lscolors` when available. Colour applies to the name itself, so directory colours and trailing slashes behave.
- The info line shows the current position, match count, total count, picked count, and total picked size.

## Browse and move around

- With navigation on, `Right` descends into the focused directory and `Left` goes up. `Alt-N` toggles it for the session.
- Cursor memory remembers the entry you focused in each directory, so going up lands on the child you came from and going back down returns to where you were. It stores paths, not row numbers, so sort and filter changes do not break it.
- `Alt-M` bookmarks the current scan root. `Alt-L` (or `Alt-'`) opens or closes the bookmark list, and `Alt-R` removes a bookmark. Bookmarks live in a persistent file.
- The title shows the scan root, shortened to fit, with control over width, margin, and `~` display.

## Preview and read

- Preview is on by default and sits on the right at 65% width. `Alt-V` toggles it.
- Directories preview with `ls` by default (`tree` when set in `FCB_PREVIEW_DIR`). Text files use `bat` or `head`. Binary files show `file` and `stat` details.
- Override preview commands for files, directories, and binaries, or replace the whole preview hook.
- The status line stays readable when the preview is on the right by fitting the title to the left pane.
- `Alt-F` swaps between the normal height and full height without rerunning the source. Your query and list are kept.

## Keys, sources, plugins, and recipes

- Keys are configurable through `FCB_BIND_*` variables. Set one to an empty value to disable that key.
- `Alt-?` opens the help file in a pager. Set `FCB_HELP_INLINE=1` to also show it as a header.
- Named sources let the filesystem plugin switch its listing mid-session. Toggle with `Alt-O`, cycle with `Alt-C`, or pick from a nested fzf with `Alt-Shift-C`.
- Leader keys add multi-key sequences. For example, `Alt-G` then `t` can jump to the top, switch plugins, or change sources.
- Set `FCB_PLUGINS='fs git fd rg'` or run `fcb-ctl plugin rg fs` to list modes in switch order; the first plugin starts. Cycle plugins with `Alt-p` or pick one with `Alt-Shift-P` during a session. The switch is temporary and keeps your picks and navigation state.
- A plugin switch, a source switch, and a height toggle all restart the picker without losing the session.

## Bundled plugins

- **`fs`** is the filesystem plugin and the default. It provides discovery, filtering, display, preview, info, navigation, bookmarks, cursor memory, and the leader helper.
- **`fd`** uses fd-find for fast listing, sorted alphabetically with directories first. The rest works like the fs plugin.
- **`git`** lists tracked files plus untracked files that are not ignored, and the directories that contain them, in the current directory. `Alt-U` toggles untracked files, and `Alt-I` toggles `.gitignore` filtering (`FCB_GITIGNORE=0` disables it at startup). Outside a repository it shows an empty list. The two-character status column such as ` M`, `A `, `??`, or `UU` is shown by default (`FCB_GIT_SHOW_STATUS=0` hides it), and `FCB_GIT_SHOW_CLEAN=0` hides unchanged files. Directories show a status glyph when files inside them changed. A descend reloads the source for the new directory. It follows the repository of the navigated scan root, including nested repositories.
- **`rg`** searches file contents with ripgrep and shows matching lines. See [rg plugin](rg-plugin.md).
- **`template`** is a clean starting point with every optional file, comments, and boilerplate. Copy it, rename the entry file, and you have a plugin.

## Configuration and presets

- The config file is Bash. The default path is `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`, and `FCB_CONFIG` can point somewhere else. An uninstalled clone uses the same user config and takes its plugins and presets from the clone; see [Try without installing](try-it.md).
- Configuration reloads on every `Ctrl-F`, so edits apply on the next picker open.
- Environment variables set before sourcing core win over the config on every load.
- Put `FCB_*` assignments before a command to apply them to one completion only: `FCB_PLUGIN=git vim src/<Ctrl-F>`.
- Config values stay out of your interactive shell environment, so child commands such as `fcb-ctl` read the current config file.
- Presets are files in the config directory. The general config points at one with `FCB_PRESET_FILE`, and the default is `default`.
- Shipped presets: `default`, `reset`, `size-and-dirs`, `preview`, `navigation`, `git`, `exclude-junk`, `hide-hidden`, `files-only`, `dirs-only`, `depth-3`, `subdirs`, `full-height`, and `all`. They cover size and sorting, preview, navigation, the git plugin, junk pruning, hidden files, files only, directories only, depth, deep scan, full height, and a combined setup.
- Select a preset with `fcb-ctl preset size-and-dirs`. Run `fcb-ctl presets` to list them, or `fcb-ctl preset` to see the current one.
- Presets load before the plugin entry and core defaults, so preset values win.

## Commands and tooling

- `fcb [DIR]` opens the picker in CLI mode and prints the selected paths. It also takes options such as `--plugin`. See the [fcb](fcb.md) page for the full list.
- `fcb-ctl` edits the config, shows effective settings, prints bindings, checks configs, selects plugins and presets, prints its Bash completion, opens the docs, and reports version `3.0` with the commit SHA1.
- `fcb-ctl -f FILE` or `--config-file FILE` works on another config file. With `-f`, `set` writes only to that file and does not copy a template.
- `fcb-ctl get [KEY]` prints all effective `FCB_*` values or one value. `fcb-ctl set KEY VALUE` writes a value to the right config file.
- `fcb-ctl plugin NAME|DIR...` selects a bundled plugin by name or any plugin by directory path. Give several to set the first plugin and the in-session switch list; for example `fcb-ctl plugin rg fs` starts rg and keeps fs in the list. The install step binds only `Ctrl-F`; optional two-key readline bindings are in [Key bindings](bindings.md#direct-mode-keys-in-bash).
- `fcb-ctl check-config` checks the user config, the filesystem plugin entry, and the selected plugin entry for Bash syntax, quoting, and required core variables.
- Bash completion for `fcb-ctl` and `fcb` loads when core is sourced. It completes commands, variable names, plugin names, presets, and file paths for config options.
- Shell recipes load with core. The bundled `fcb_git` recipe switches the current shell to the git plugin; `fcb_use_plugin fs` switches back.
- Install with `make install` (it checks the required tools), run the suite with `make test`, and remove files with `make uninstall` or `make uninstall PURGE=1`.
- Documentation ships as an mdBook and man pages for `fzf-complete`, `fcb`, and `fcb-ctl`. `fcb-ctl mdbook` opens the built book.
