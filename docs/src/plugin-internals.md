# Plugin walkthrough

This page explains the bundled plugins in detail, without source code. It describes which file runs, when it runs, and what it produces. Use it with [Plugins](plugins.md), which covers the hook contract, and [Helpers](helpers.md), which lists every helper argument and exit status.

The core library knows nothing about files, git, or any other source. It loads the config, calls the selected plugin through six hooks, shows the records in fzf, and returns the result. Everything else belongs to the plugin.

## How a plugin is called

The core config template selects one plugin when the config loads. The config loads on every Ctrl-F press, every `fcb` run, and every `fcb-ctl` command that reads the config. The template uses the value of `FCB_PLUGIN`. If the value is a directory path, the template uses that directory. Otherwise it looks for a directory with that name under the plugins directory next to scripts (`$FCB_BIN/../plugins`). The template then looks for the entry file named `fcb-<plugin>.conf`. If that file is missing and the directory contains exactly one `fcb-*.conf` file, the template uses that one.

The entry file is ordinary Bash. It resolves its own directory from its own path, so the plugin can live anywhere. It sets the `FCB_*` hook variables to the helper scripts in that directory. It also sources the plugin defaults file. A helper never sources the core library. Each helper sources the shared common library and its own defaults file, so it also works when run alone.

Core runs the hooks in this order during one picker session:

| Step | Trigger                 | Hook                       | What happens                                                                  |
| ---  | ---                     | ---                        | ---                                                                           |
| 1    | Config load (each open) | entry file                 | Sets `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_BINDINGS`, preview, info. |
| 2    | Picker open             | `FCB_BINDINGS`             | Core runs it once. Its lines define extra keys and actions.                   |
| 3    | Picker open             | `FCB_SOURCE`, `FCB_FILTER` | Source output goes through the filter into fzf; a copy is saved as `list`.    |
| 4    | Preview refresh         | `FCB_PREVIEW_COMMAND`      | fzf runs the preview command for the focused record.                          |
| 5    | Status refresh          | `FCB_INFO_COMMAND`         | fzf runs the info command and shows its output.                               |
| 6    | Binding action          | helper commands            | Runs state, reload, pick, or bookmark helpers and reloads fzf.                |
| 7    | Accept                  | `FCB_RESULT`               | Core pipes accepted field 2 values to the result hook.                        |

When a helper reloads the list, the source and filter run again. Reloads do not run the bindings hook again and do not change the config.

## The filesystem plugin

The filesystem plugin is selected by default with `FCB_PLUGIN=fs`. It lives in `plugins/fs/`. It is the largest plugin because it owns discovery, display, navigation, marks, bookmarks, preview, help, and the status bar. The many files are split by job, not by feature layer. One file has one role and one trigger.

### Entry and defaults

`fcb-fs.conf` is the entry file. It runs when the config loads. It resolves its own directory, stores it in `FCB_FS_DIR`, sources the defaults file, and sets all six hooks plus the help file path. It does not scan, format, or change any view state. Other plugins can source this entry to reuse the whole filesystem behavior, and they use `FCB_FS_DIR` to find the helpers.

`fcb-fs-defaults.bash` holds the default values for all filesystem options: listing limits, display switches, preview commands, navigation, bookmarks, and key bindings. The entry file sources it, and every filesystem helper sources it too. A value set in the user config or the environment always wins, and an empty value stays empty.

`fcb-fs-common.bash` is a library, not an executable program. It defines the shared functions used by the other filesystem helpers: state load and save, tilde formatting, info-line path shortening, and writing the title file. Word splitting lives in the shared common library that every plugin helper sources. This file is sourced, never run directly.

### Discovery and display

`fcb-source-fs` is the source hook. It runs when the picker opens and again on every list reload. It reads the current word and directory, loads the view state if one exists, and splits the typed word into scan roots and a name prefix. It then builds one `find` command per scan root with the active rules for depth, hidden entries, junk names, excludes, filter sets, the `.gitignore` in the listing root and in nested directories, file type, and the typed prefix or glob. For each match it prints a raw three-field record: an empty display field, the absolute path, and the file metadata (time, size, and kind). It does no sorting, colouring, or formatting.

`fcb-filter-fs` is the filter hook. It runs directly after the source, both on the first load and on every reload. It reads raw records from standard input and does all display work. It drops entries that do not match the current kind lens. It builds the display column with age, optional size, and the name, and it adds a slash to directories. It colours the bare name with `lscolors`, then sorts the records with directories first or newest first. It writes the current directory text to the title file for the status bar; `fcb-info` shortens it to fit. The result is a stream of three-field records with a formatted display field and the original path and metadata unchanged.

Together, the source and filter are stateless from the user's point of view. They read state and settings, but they never write view state. The only files they write are the session list copy and the status title.

### Result and insertion

`fcb-result-fs` is the result hook. It runs once, after the user accepts a selection. It reads accepted return values from standard input. If the session has marked picks, it uses the picks instead, so marks can be collected across directories before accepting. In command-line mode it prints raw absolute paths, one per line. In widget mode it formats each path relative to the typed word style, keeps a leading tilde unquoted, quotes shell special characters, adds a trailing slash to directories, and adds a trailing space when the last entry is a file. Core inserts that text into the command line.

### Bindings and view state

`fcb-bindings-fs` is the bindings hook. Core runs it once when the picker opens. It prints one line per binding with the key, the fzf action, and a help label. The action text embeds the quoted paths of the state, list, pick, bookmark, and reload helpers. It adds the forms bookmark override only when bookmarks are enabled. Core passes the lines to fzf as bindings. The hook never changes state itself.

`fcb-fs-state` is the state helper. Bindings call it silently to change a switch or cycle the kind lens or filter sets. It loads the state file from the session directory, changes the requested switch, and saves the state file again. It accepts actions to toggle hidden files, deep scan, the size column, navigation, and filter sets; to cycle or set the kind lens; and to set the scan root or prefix. It prints nothing. The binding that calls it also asks fzf to reload the list, unless the switch only affects keys or navigation.

`fcb-list` is the reload command. Bindings call it through fzf's reload action, and the navigation helper also reloads through it. It loads the saved state, writes the title file, exports the config and context, and runs the source and filter pipeline again. It also writes the fresh output to the session list file. This is why the height toggle can restart fzf with the same directory and entries that were on screen, without running the source again.

`fcb-reload` is the transform helper for directory navigation. The right and left arrow bindings call it. It reads the focused directory for descend or the parent of the current root for ascend. It checks that navigation is enabled and that the target is a directory. Then it updates the scan root and clears the prefix in the state file. It prints one fzf action that reloads the list, clears the query, and moves the cursor to the first entry. In the git plugin, ascend is ignored at a root that contains `.git`. When navigation is off or the target is invalid, it tells fzf to ignore the key.

`fcb-pick` is the marks helper. The mark, mark-up, mark-all, and clear bindings call it. It keeps a picks file in the session directory with one line per marked path and its size. A mark action adds or removes one path. Mark-all adds every path passed by the binding. Clear empties the file. In bookmark mode, mark actions do nothing. The picks also feed the picked count and total size that `fcb-info` shows.

`fcb-bookmarks` is the bookmark helper. It supports two modes: the files list and the bookmark list. It stores saved directory paths in the bookmark file named by `FCB_BOOKMARKS`, and it keeps the current mode and the latest status message in the session directory. List prints the saved directories as records and saves them as the session list. Add appends the current directory with an empty name unless it is already saved. Remove deletes the focused bookmark, or the current directory in files mode. Toggle switches between files and bookmarks and asks fzf to reload. Enter from bookmark mode jumps to the chosen saved directory and returns to files mode. Escape returns to files mode without choosing. Add and remove write a short status message for the status bar.

### Preview, status, and help

`fcb-preview` is the preview helper behind the preview hook. fzf runs it for the focused record and passes all three record fields. It uses the second field as the path. It chooses a command by type: the directory preview command for directories, the binary preview command for binary files, and the file preview command for text files. The defaults use `ls` for directories (`tree` when set in `FCB_PREVIEW_DIR`), `file` and `stat` for binary files, and `bat` or `head` for text files. It replaces the `{}` placeholder with the shell-quoted path and runs the chosen command. Missing paths and unreadable entries produce no output.

`fcb-info` is the info helper behind the info hook. fzf runs it whenever the status bar refreshes and provides the current position, match count, and total count in environment variables. The helper reads the saved title, the picks file, and the latest bookmark status message, then prints one status line. It uses the real width from `FZF_COLUMNS` and shortens the title to the room left after the other items. When the preview window is on the right, the left pane width is used, so the counts, picked count, and picked size remain readable next to the preview.

`fcb-help` is the help text file. It is not executed. The core help binding opens it in a pager, or also shows it as an inline header when inline help is enabled. The help text lists the active keys in one line per key.

### Session files used by the filesystem plugin

All files live under the session directory that core creates and removes after each picker session. Core never reads these files. The helpers own them.

| File        | Written by                   | Used by                     | Purpose                                   |
| ---         | ---                          | ---                         | ---                                       |
| `fs/state`  | `fcb-fs-state`, `fcb-reload` | source, filter, list        | Scan root, prefix, and view switches      |
| `fs/title`  | filter, list                 | `fcb-info`                  | Current directory text for the status bar |
| `fs/picks`  | `fcb-pick`                   | result, info                | Marked paths and their sizes              |
| `bm/state`  | `fcb-bookmarks`              | `fcb-bookmarks`, `fcb-pick` | Files mode or bookmark mode               |
| `bm/status` | `fcb-bookmarks`              | `fcb-info`                  | Bookmark message                          |
| `gitignore` | `fcb-gitignore`              | source hooks, git filter    | `0` or `1`: session gitignore switch      |
| `list`      | core, `fcb-list`, bookmarks  | height toggle               | Latest screen records                     |

## The git plugin

The git plugin lives in `plugins/git/` and has far fewer files than the filesystem plugin. It does not duplicate the filesystem work. It reuses the filesystem entry, defaults, result, preview, info, help, and navigation helpers. It replaces how file names are found, wraps the filter for git status display, and adds one extra key.

The entry file `fcb-git.conf` runs when the config loads. It resolves its own directory. It sources the filesystem entry from a sibling `../fs` directory when present, or from the bundled filesystem plugin through `FCB_BIN` otherwise. That gives it every filesystem hook and the `FCB_FS_DIR` path. It then sources `fcb-git-defaults.bash` and replaces `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS` with its own helpers.

`fcb-git-defaults.bash` holds the git-only key option, the untracked toggle key, which defaults to Alt-U.

`fcb-git-source` is the git source hook. It runs when the picker opens and on every list reload. It finds the repository root for the current directory with git. Outside a repository it prints nothing and succeeds. It splits the typed word into scan roots and a prefix using the same shared helper as the filesystem source. It lists tracked files, and also untracked files when the untracked switch is on. Ignored files stay hidden unless gitignore filtering is off (`FCB_GITIGNORE=0` or the session `Alt-I` toggle). It keeps the files that sit under the active scan roots, match the typed prefix or glob, and agree with the hidden-file setting. It stats each file and prints records in the same three- field format as the filesystem source. The filesystem filter then formats and colours them in the usual way.

`fcb-git-bindings` is the git bindings hook. It runs the filesystem bindings hook first, so every filesystem key stays active. Then it adds one line for the untracked toggle key. That binding silently calls `fcb-git-state` and reloads through the filesystem list command.

`fcb-git-state` is the git view state helper. It reads and flips the untracked flag in `git/state` under the session directory. It prints nothing. The next reload runs the git source with the new flag.

`README.md` gives a short overview, the file list, and the test command.

### Testing the git plugin

Use `fcb-ctl plugin git`, then `fcb-ctl check-config`, to select the plugin and verify the config. The core config now contains `FCB_PLUGIN=git`, so the next Ctrl-F or `fcb` run in a git repository lists repository files. Press Alt-U to toggle untracked files. Run the picker outside a repository to check that it shows an empty list without an error.

The automated git tests are in `t/13-git.bash`. They do not need an interactive terminal. They create temporary repositories and check that the entry file sets the git source and bindings while keeping the filesystem filter and result hooks, that environment values beat the git defaults, that tracked files and untracked files appear according to the toggle, that prefix and glob matching work, that the filesystem filter formats the output, that outside-repository runs are safe, and that the extra binding is printed. The script also copies the filesystem and git plugins to arbitrary temporary directories and checks that they still resolve their entry files and shared helpers. Run that test script with Bash, or run the full test suite to include it.

## The template plugin and shell recipes

The template plugin in `plugins/template/` is an empty plugin with the same file roles as the filesystem plugin, reduced to one file per hook plus the config entry, defaults, shared helpers, state helper, reload helper, help text, and README. Its entry file sets all six hooks. Its source prints no records, its filter passes valid records through, its result prints nothing, and its sample binding stays disabled until `FCB_BIND_TEMPLATE_ACTION` is set. Each file starts with comments that state when it runs, what it receives, what it must print, and what it must return. The README explains how to copy the directory and rename the files for a new plugin.

When the core is sourced, it defines `fcb_use_plugin` and loads the shell recipes from `scripts/recipes/`. A recipe adds shell functions, not plugin hooks. The bundled git recipe defines `fcb_git`, which calls `fcb_use_plugin git` and reloads the config. The git plugin is then selected for this shell as an environment override, so later config reloads keep it. Use `fcb_use_plugin fs` to switch back. The template and the git recipe are covered by `t/15-template.bash`, along with a template copied to another directory.

## Testing the filesystem plugin

The filesystem plugin tests cover the whole range from word splitting to bookmarks. The earlier scripts test word expansion, listing, sorting, display and colour, configuration, reloads, the `fcb` command, requirements, and key bindings. The later scripts test bookmarks, reload paths, hooks, and the real fzf option checks. Run the full suite with the test runner script. For a manual check, open the picker in a directory with subdirectories and files. Press the right arrow to descend, Alt-F to toggle height, Alt-V to toggle the preview, and Tab to mark entries. Confirm that the status bar shows the current directory and counts, that the preview stays on the right, and that the height toggle keeps the directory you navigated to.
