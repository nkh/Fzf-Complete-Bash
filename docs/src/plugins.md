# Plugins

A plugin is a directory with one config entry file and one or more helpers. The entry file sources any other files the plugin needs and sets the `FCB_*` hooks and options the core uses. Core knows only the hooks and the context variables. It does not know the names of the bundled plugins.

The bundled filesystem plugin is in `$FCB_BIN/../plugins/fs/`, the fd plugin is in `$FCB_BIN/../plugins/fd/`, the git plugin is in `$FCB_BIN/../plugins/git/`, the rg plugin is in `$FCB_BIN/../plugins/rg/`, and the template is in `$FCB_BIN/../plugins/template/`. A plugin can also live in any other directory.

## Entry config and selection

Set `FCB_PLUGIN` in the core config. The value is a bundled plugin name under `$FCB_BIN/../plugins`, or a directory path. The config template finds the entry file and sources it:

```sh
FCB_PLUGIN=${FCB_PLUGIN:-fs}

if [[ -n $FCB_BIN && $FCB_BIN == */scripts ]]; then
    _fcb_plugins_dir=${FCB_BIN%/scripts}/plugins
elif [[ -n $FCB_BIN ]]; then
    _fcb_plugins_dir=$FCB_BIN/../plugins
else
    _fcb_plugins_dir=''
fi

if [[ -n $_fcb_plugins_dir && $FCB_PLUGIN =~ ^[A-Za-z0-9_.-]+$ &&
      $FCB_PLUGIN != . && $FCB_PLUGIN != .. &&
      -d "$_fcb_plugins_dir/$FCB_PLUGIN" ]]; then
    _fcb_plugin_dir="$_fcb_plugins_dir/$FCB_PLUGIN"
elif [[ -d $FCB_PLUGIN ]]; then
    _fcb_plugin_dir=$(cd -- "$FCB_PLUGIN" && pwd)
else
    _fcb_plugin_dir="${_fcb_plugins_dir:+$_fcb_plugins_dir/}$FCB_PLUGIN"
fi

_fcb_plugin_entry="$_fcb_plugin_dir/fcb-${_fcb_plugin_dir##*/}.conf"
if [[ ! -f $_fcb_plugin_entry ]]; then
    _fcb_plugin_candidates=("$_fcb_plugin_dir"/fcb-*.conf)
    (( ${#_fcb_plugin_candidates[@]} == 1 )) &&
        _fcb_plugin_entry=${_fcb_plugin_candidates[0]}
fi
source "$_fcb_plugin_entry"
```

The entry file name convention is `fcb-<name>.conf`. For the filesystem plugin it is `$FCB_BIN/../plugins/fs/fcb-fs.conf`. For the git plugin it is `$FCB_BIN/../plugins/git/fcb-git.conf`.

For a plugin in another directory, the directory name does not need to match the entry name. If the directory has no `fcb-<directory name>.conf`, the template uses the single `fcb-*.conf` file in that directory.

The entry file is the only file in the plugin directory that the config template sources. Each entry file resolves its own directory from `BASH_SOURCE[0]`, so the plugin works after copying it anywhere:

```sh
# plugins/fs/fcb-fs.conf
_fcb_fs_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
FCB_FS_DIR=$_fcb_fs_dir

source "$FCB_FS_DIR/fcb-fs-defaults.bash"

FCB_SOURCE="$FCB_FS_DIR/fcb-source-fs"
FCB_FILTER="$FCB_FS_DIR/fcb-filter-fs"
FCB_RESULT="$FCB_FS_DIR/fcb-result-fs"
FCB_BINDINGS="$FCB_FS_DIR/fcb-bindings-fs"
FCB_PREVIEW_COMMAND="--preview \"$FCB_FS_DIR/fcb-preview {1} {2} {3}\""
FCB_INFO_COMMAND="--info-command \"$FCB_FS_DIR/fcb-info\""
FCB_HELP="$FCB_FS_DIR/fcb-help"
```

`FCB_FS_DIR` is set by the filesystem plugin entry so other plugins can find the shared filesystem helpers, even when the plugins are moved.

Select a plugin from the command line:

```sh
fcb-ctl plugin git
fcb-ctl plugin /path/to/my-plugin
fcb-ctl plugin ~/my-plugins/fs
```

`fcb-ctl plugin NAME` writes `FCB_PLUGIN=NAME` into the user config. For a directory, it writes the resolved absolute path. It prints nothing and reports errors only through the exit code. You can also set `FCB_PLUGIN` in the config by hand:

```sh
FCB_PLUGIN=/path/to/my-plugin
```

To use a plugin for one command line without editing the config, put the assignment before the command:

```text
FCB_PLUGIN=git vim src/<Ctrl-F>
```

The widget reads leading `FCB_*` assignments on the current command line and applies them for that completion only. Preset file `git` selects the git plugin in the config.

Config checks live in `scripts/lib/fcb-config.bash`. Run `fcb-ctl check-config` to check the user config, the bundled fs plugin entry, and the selected plugin entry. Core does not run these checks at startup.

## Plugin layout

```text
plugins/
  fs/
    fcb-fs.conf              entry file: sources defaults, sets hooks and help
    fcb-fs-defaults.bash     filesystem plugin option defaults
    fcb-fs-common.bash       filesystem state and path display helpers
    fcb-help                 help text shown in the pager (or inline header)
    fcb-source-fs            hook: FCB_SOURCE
    fcb-filter-fs            hook: FCB_FILTER
    fcb-result-fs            hook: FCB_RESULT
    fcb-bindings-fs          hook: FCB_BINDINGS
    fcb-list                 reload command
    fcb-fs-state             state change helper
    fcb-reload               descend and ascend transform helper
    fcb-pick                 mark storage helper
    fcb-bookmarks            bookmark storage and bookmark mode helper
    fcb-cursor               per-directory cursor memory and load event helper
    fcb-keys                 leader key and multi-key binding helper
    fcb-source-picker        nested fzf picker for named sources
    fcb-preview              preview command
    fcb-info                 info line command
    README.md                plugin README
  fd/
    fcb-fd.conf            entry file: sources fs entry and fd defaults
    fcb-fd-defaults.bash   fd executable and alphabetical sort defaults
    fcb-fd-source          lists entries with fd and one batched stat
    fcb-fd-filter          fs filter with alphabetical sort
    README.md                plugin README
  rg/
    fcb-rg.conf            entry file: sources defaults and sets hooks
    fcb-rg-defaults.bash   ripgrep plugin option defaults
    fcb-rg-source          runs rg and prints match records
    fcb-rg-filter          formats match display lines
    fcb-rg-result          formats selected references
    fcb-rg-bindings        plugin key bindings
    fcb-rg-preview         match preview helper
    fcb-rg-info            match info helper
    fcb-rg-state           plugin state helper
    fcb-rg-pattern         pattern prompt helper
    fcb-rg-jump            filesystem jump helper
    fcb-rg                 standalone CLI
    fcb-rg-completion.bash Bash completion for fcb-rg
    fcb-help                 help text
    README.md                plugin README
  git/
    fcb-git.conf             entry file: sources fs entry and git defaults
    fcb-git-defaults.bash    git plugin option defaults
    fcb-git-source           lists current-dir tracked and untracked files
    fcb-git-filter           fs filter plus optional status column
    fcb-git-bindings         fs bindings plus the untracked toggle
    fcb-git-state            writes the untracked toggle flag
    README.md                plugin README
  template/
    fcb-template.conf        empty plugin entry file with comments
    fcb-template-defaults.bash  sample option defaults
    fcb-template-common.bash sample shared state and record helpers
    fcb-source-template      source hook boilerplate
    fcb-filter-template      filter hook boilerplate
    fcb-result-template      result hook boilerplate
    fcb-bindings-template    bindings hook boilerplate
    fcb-preview-template     preview helper boilerplate
    fcb-info-template        info helper boilerplate
    fcb-template-state       state helper boilerplate
    fcb-list-template        reload command boilerplate
    fcb-help                 sample help text
    README.md                template file guide
scripts/
  lib/
    fcb-common.bash          shared functions: fcb_require, fcb_parse_word, fcb_expand_word, fcb_split_word
    fcb-config.bash          config checks used by fcb-ctl
    fcb-bookmarks.bash       bookmark parsing helpers
  recipes/
    git.bash                 shell recipe: fcb_git
  fcb-plugins                in-session plugin switch helper
  fcb-gitignore              session gitignore toggle helper
  fcb-ctl-completion.bash    Bash completion for fcb-ctl
  fcb                        CLI command
  fcb-ctl                    config and preset command
```

Shared code in `scripts/lib` must not depend on core functions or plugin options. Helpers resolve it from their own script directory:

```sh
script_dir=$(dirname "${BASH_SOURCE[0]}")
source "$script_dir/../../scripts/lib/fcb-common.bash" || exit 1
```

Each plugin has a defaults file. It sets defaults for unset plugin options once at script start. Every helper calls `fcb_require` once for the variables it needs and exits 1 with a message on stderr when one is missing. After that, helpers use the values directly.

Hooks are commands. Core runs them directly, without an extra `bash -c`. Put a hook in an executable script, or a script path with fixed arguments. Do not put shell syntax such as pipes or `;` in a hook value.

## Filesystem plugin

The `fs` plugin gives filesystem completion. Its entry file is `plugins/fs/fcb-fs.conf`. It sources `fcb-fs-defaults.bash`, sets the six hooks, and sets `FCB_HELP` to `$FCB_FS_DIR/fcb-help`.

- `fcb-source-fs` reads `FCB_WORD`, `FCB_CWD`, `FCB_START_ROOTS`, and `$FCB_SESSION_DIR/fs/state`. It splits the word with `fcb_split_word` and runs find with pruning, type, depth, and prefix or glob rules. It prints 3-field records.
- `fcb-filter-fs` reads those records on stdin. It drops entries by kind, builds the display field (age, optional size, name, ANSI colour), and sorts the result. Colour is applied to the name alone, so directories show their colour and trailing `/` correctly in the first view and after navigation. It keeps field 2 and field 3 unchanged.
- `fcb-result-fs` reads accepted paths on stdin. It uses the picks file when the picks file is non-empty, formats each path, adds `/` for directories, quotes each word, and applies the trailing-space rule. In cli mode it prints raw absolute paths.
- `fcb-bindings-fs` prints the filesystem bindings, reload commands, and help labels. It finds the other helpers from its own directory, so it works in any directory.

Supporting scripts:

- `fcb-list` runs the source and filter again for `reload(...)`.
- `fcb-fs-state` changes view state in `$FCB_SESSION_DIR/fs/state`.
- `fcb-reload` changes the scan root for descend and ascend and prints the fzf action.
- `fcb-pick` keeps marks in `$FCB_SESSION_DIR/fs/picks`.
- `fcb-bookmarks` owns the bookmark file and bookmark mode.
- `fcb-preview` and `fcb-info` implement the preview and info commands.
- `fcb-preview-zoom` toggles the preview window between normal and zoomed layouts.

The help key opens `fcb-help` in a pager. Set `FCB_HELP_INLINE=1` to also show the text as an inline fzf header. Set `FCB_HELP_PAGER` to another pager command when needed.

The plugin README is `plugins/fs/README.md`. The filesystem plugin and core are covered by `t/01-expand.bash`, `t/02-list.bash`, `t/03-sort.bash`, `t/04-display.bash`, `t/05-config.bash`, `t/06-reload.bash`, `t/07-fcb.bash`, `t/08-requirements.bash`, `t/09-bookmarks.bash`, `t/11-fcb-paths.bash`, and `t/12-hooks.bash`.

## Git plugin

The git plugin lists files and directories known to git in the current scan root instead of scanning the filesystem. It reuses the filesystem result handler, preview, info, and help settings, and wraps the filesystem filter with `FCB_SHOW_FULL_PATH=0` so display paths are relative to ROOT. Inside a git repository it lists tracked files, untracked files that are not ignored, and the directories that contain them. Directories make the list navigable; a descend reloads the source for the new directory. A directory shows the status glyph of the files inside it: a directory with modified files shows ` M`, one with untracked files only shows `??`. Outside a repository the list is empty. `Alt-U` toggles untracked files on and off. The two-character git status column is shown by default (`FCB_GIT_SHOW_STATUS=1`); set `FCB_GIT_SHOW_STATUS=0` to hide it.

### Git plugin files

- `fcb-git.conf`: entry config. Sources the sibling `../fs/fcb-fs.conf` when present, else `$FCB_BIN/../plugins/fs/fcb-fs.conf`, plus `fcb-git-defaults.bash`. It then sets `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS`.
- `fcb-git-defaults.bash`: sets `FCB_GIT_UNTRACKED=1`, `FCB_GIT_SHOW_STATUS=1`, `FCB_GIT_SHOW_CLEAN=1`, `FCB_GIT_PREVIEW_WINDOW=right:65%:wrap` (shared `FCB_PREVIEW_WINDOW` fallback), and `FCB_BIND_GIT_UNTRACKED=alt-u`.
- `fcb-git-source`: hook for `FCB_SOURCE`. Runs one scoped `git ls-files -z` (tracked plus optional untracked), adds the containing directories, and runs one batched `stat`. The pathspec uses `:(glob)` for the current scan directory. When status is requested, a scoped recursive `git status --porcelain=v1 -z` runs in parallel in the same pipeline and writes directory status too. It has no per-file `stat` loop.
- `fcb-git-bindings`: prints the fs bindings plus the untracked toggle.
- `fcb-git-state`: flips the untracked flag in `$FCB_SESSION_DIR/git/state`.
- `README.md`: plugin README.

### Git plugin config

```sh
# plugins/git/fcb-git.conf
_fcb_git_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

if [[ -r $_fcb_git_dir/../fs/fcb-fs.conf ]]; then
    source "$_fcb_git_dir/../fs/fcb-fs.conf"
else
    source "$FCB_BIN/../plugins/fs/fcb-fs.conf"
fi

source "$_fcb_git_dir/fcb-git-defaults.bash"

FCB_SOURCE="$_fcb_git_dir/fcb-git-source"
FCB_FILTER="$_fcb_git_dir/fcb-git-filter"
FCB_BINDINGS="$_fcb_git_dir/fcb-git-bindings"
```

### Git plugin bindings

```bash
#!/usr/bin/env bash
# fcb-git-bindings — fs bindings plus the git untracked toggle.
set -u
script_dir=$(dirname "${BASH_SOURCE[0]}")
source "$script_dir/../../scripts/lib/fcb-common.bash" || exit 1
source "$script_dir/fcb-git-defaults.bash" || exit 1
(( $# == 0 )) || exit 2
fcb_require FCB_BIN || exit 1
fs_dir=${FCB_FS_DIR:-$FCB_BIN/../plugins/fs}
"$fs_dir/fcb-bindings-fs" || exit 1
git_state_command="$script_dir/fcb-git-state"
git_state_command=${git_state_command@Q}
list_command="$fs_dir/fcb-list"
list_command=${list_command@Q}
if [[ -n $FCB_BIND_GIT_UNTRACKED ]]; then
    printf '%s\t%s\t%s\n' "$FCB_BIND_GIT_UNTRACKED" \
        "execute-silent($git_state_command toggle)+reload($list_command)+first" untracked
fi
exit 0
```

The command paths are quoted with `${variable@Q}`. This does not start a subshell.

### Git plugin state and source

`fcb-git-state` toggles `untracked` in `$FCB_SESSION_DIR/git/state`. `fcb-git-source` runs `git ls-files -z`, adds untracked files when enabled, filters paths in awk, then reads metadata with one batched `stat` and formats records in awk. It reads the fs defaults through `$FCB_FS_DIR`.

### Enable and test the git plugin

```sh
fcb-ctl plugin git
fcb-ctl check-config
bash t/13-git.bash
```

`t/13-git.bash` checks the entry config, tracked and untracked listing, prefix and glob matching, fs filter integration, the untracked toggle, behavior outside a repository, the extra binding, and running copied plugins from arbitrary directories. `t/27-git-dirs.bash` checks directories, directory glyphs, navigation reloads, and command-line variables. The plugin README is `plugins/git/README.md`.

### Git status option (formerly git-status)

- **git** lists tracked files plus untracked non-ignored files and the directories that contain them in the current scan root. Directories show a status glyph when files inside them changed. `FCB_GIT_UNTRACKED=0` or `Alt-U` hides untracked files. `FCB_GITIGNORE=0` includes ignored untracked files, and `Alt-I` toggles gitignore filtering for the current session (ignored files appear with `!!` status). The two-character git status column is on by default (`FCB_GIT_SHOW_STATUS=1`); it shows clean, modified, staged, added, deleted, untracked, and unmerged states. Set `FCB_GIT_SHOW_STATUS=0` to hide it. `FCB_GIT_SHOW_CLEAN=0` hides unchanged files. It follows the repository of the navigated scan root, including nested repositories. Outside a repository the list is empty.

The old git-status plugin is merged into the git plugin as `FCB_GIT_SHOW_STATUS`. There is one git plugin with options instead of two similar plugins.

Git status colours: green for added, red for deleted or unmerged, cyan for renamed or copied, yellow for modified or untracked, and dim for unchanged files. Status is coloured only when `FCB_COLOR=1`, `NO_COLOR` is unset or empty, and the terminal is not dumb. `FCB_PALETTE=high-contrast` uses stronger colours and keeps the status letters.

### Git status option files

- `fcb-git-defaults.bash`: sets `FCB_GIT_UNTRACKED=1`, `FCB_GIT_SHOW_STATUS=1`, `FCB_GIT_SHOW_CLEAN=1`, `FCB_GIT_PREVIEW_WINDOW=right:65%:wrap` (shared `FCB_PREVIEW_WINDOW` fallback), and `FCB_BIND_GIT_UNTRACKED=alt-u`.
- `fcb-git-source`: runs one scoped recursive `git ls-files -z` (tracked plus optional untracked), adds the directories that contain the selected entries, and runs one batched `stat`. The pathspec uses `:(glob)`. When status is requested, a scoped recursive `git status --porcelain=v1 -z` runs in parallel in the same pipeline and writes `path<TAB>XY` to `$FCB_SESSION_DIR/git/status`, including one entry per directory with the aggregated status of its files. There is no per-file `stat` loop and no Bash loop over all files. Deleted tracked files stay in the list with their `D` status. A descend reloads the source for the new directory.
- `fcb-git-filter`: runs `fcb-filter-fs` with paths relative to the current scan root. With `FCB_GIT_SHOW_STATUS=1` it prepends the coloured status pair to field 1. Field 2 and field 3 stay unchanged.
- `README.md`: plugin README.

### Enable and test the git plugin with status

```sh
fcb-ctl plugin git
fcb-ctl set FCB_GIT_SHOW_STATUS 1
fcb-ctl check-config
bash t/20-git-status.bash
```

`t/20-git-status.bash` checks the status option, status map, clean and deleted files, untracked and ignored rules, coloured display, the clean-file option, root-aware listing after navigation, plugin selection, and a copied plugin in another directory.

## fd plugin

The fd plugins `fd-find` (`fd` or `fdfind`) for faster filesystem listing. It keeps the fs plugin bindings, navigation, preview, info, help, bookmarks, and result hooks. It replaces the source and filter hooks. Files are sorted alphabetically, not by mtime. Directories come first when `FCB_DIRS_FIRST=1` (the default). The fd plugin supports the same depth, hidden, junk, exclude, gitignore, type, and prefix options as the fs plugin, including the `Alt-I` gitignore toggle, and adds `FCB_FD_BIN` to choose the executable. See [fd plugin](fd-plugin.md) and `plugins/fd/README.md`.

## rg plugin

The rg plugin searches file contents with ripgrep and shows matching lines in the fzf picker. By default (`FCB_RG_LIVE=0`), `rg` runs once for all lines of all files and fzf fuzzy matches the lines. Set `FCB_RG_LIVE=1` to run `rg` for each query typed in the fzf query line with fuzzy filtering off. `Alt-I` toggles gitignore filtering for the session. The filesystem plugin has a key (`FCB_RG_JUMP_BIND`, default `Alt-/`) that switches the current picker session to the rg plugin. See [rg plugin](rg-plugin.md) and `plugins/rg/README.md`.

## Switch plugins in a session

Set `FCB_PLUGINS` to a space-separated list of plugin names or directories, in the order you want to switch. The first entry is the mode that starts when `FCB_PLUGIN` is not set separately:

```sh
FCB_PLUGINS='fs git fd rg'
```

The core adds `Alt-p` to cycle the list and `Alt-Shift-P` (`alt-P`) to pick a plugin in a nested fzf list. When `FCB_PLUGINS` is empty or has only the default `fs` mode, the core adds no switch binding, so `Alt-p` does not reload the same plugin. A list with one other plugin, such as `FCB_PLUGINS=rg`, switches between that plugin and `fs`. The nested picker can also be turned off with an empty `FCB_BIND_PLUGIN_PICKER`, and `FCB_BIND_PLUGIN_CYCLE=''` disables cycling. A leader mapping such as `g=plugin git` switches to one plugin directly.

You can also configure the list with `fcb-ctl`:

```sh
fcb-ctl plugin rg fs
```

This writes `FCB_PLUGIN=rg` and `FCB_PLUGINS='rg fs'`. The first plugin starts the picker, and both can be switched while the picker is open. `fcb-ctl plugin rg` writes only that one plugin (`FCB_PLUGIN=rg` and `FCB_PLUGINS=rg`); `Alt-p` then switches from rg to the default `fs` mode and back. After the config is saved, switching with `Alt-p` and `Alt-Shift-P` needs no `fcb-ctl` call.

A plugin switch aborts fzf, reloads the config for the chosen plugin, and starts the picker again in the same session directory. Marks in `$FCB_SESSION_DIR/fs/picks`, the filesystem scan root, cursor memory, and source state remain. The switch is temporary: the next `Ctrl-F` uses the configured `FCB_PLUGIN` again. `scripts/fcb-plugins` implements `cycle`, `picker`, `check`, and `select`; see `t/19-plugins.bash`.

## Template plugin

The `template` plugin in `plugins/template/` is an empty plugin that selects and runs cleanly. It has every file a plugin can use: entry config, defaults, shared helpers, all six hook helpers, state and reload helpers, help text, and a README. Each file starts with comments that state when the helper runs, what it gets, what it prints, and what it returns. The source prints no records by default, the filter passes valid records through unchanged, the result prints nothing, and the sample binding is disabled by default.

Copy the directory to start a new plugin. Rename the entry file to `fcb-<name>.conf`, update the `FCB_*` names, fill the source and result hooks, and select it with `fcb-ctl plugin <dir>`. `plugins/template/README.md` gives the step list and the file contract. `t/15-template.bash` tests the template, a copied template, and the shell recipe.

## Shell recipes

When `fcb-complete.bash` is sourced, it defines `fcb_use_plugin NAME|DIR` and sources every file in `$FCB_BIN/recipes/`. A recipe defines shell functions that change the current shell without editing the user config. The bundled `scripts/recipes/git.bash` defines `fcb_git`, which selects the git plugin for Ctrl-F and `fcb` in this shell. The choice is kept as an environment override across config reloads. Use `fcb_use_plugin fs` to switch back, or open a new shell to return to the config file value.

## Write a plugin from scratch

1. Create a directory anywhere, for example `~/my-plugins/mytool/`, and a README.
2. Create the entry file `fcb-mytool.conf`. Resolve its directory from `BASH_SOURCE[0]`.
3. Source `$FCB_BIN/../plugins/fs/fcb-fs.conf` to keep the filesystem behavior, or source only the parts you need.
4. Set the hooks your plugin changes: `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_BINDINGS`, `FCB_PREVIEW_COMMAND`, or `FCB_INFO_COMMAND`. Set a hook to an empty value to disable it.
5. Put plugin defaults in a file such as `fcb-mytool-defaults.bash` and source it from the entry file. Use `: "${VAR=default}"` so a value set by the user or the environment wins.
6. Write helpers as standalone Bash scripts. Read the context variables from the environment: `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_MODE`, `FCB_LINE`, `FCB_POINT`, `FCB_WORD`, `FCB_CWD`, `FCB_INITIAL_QUERY`, and all loaded `FCB_*` options. Do not source `fcb-complete.bash` and do not call `_fcb_*` functions.
7. Print only contract output on stdout. Send diagnostics to stderr. Put session files under `FCB_SESSION_DIR`.
8. Quote command paths in fzf actions with `${var@Q}`, not with `$(printf '%q' ...)`. The command substitution starts an extra subshell.
9. Select the plugin with `FCB_PLUGIN=/path/to/mytool` or `fcb-ctl plugin /path/to/mytool`.
10. Run `fcb-ctl check-config` and your tests.

A source prints one record per line with three tab-separated fields: display, return, and user data. Core displays field 1, returns field 2, and never reads field 3. A result hook reads field 2 values on stdin and prints the replacement text. A bindings hook prints `key<TAB>fzf-action<TAB>label` lines. Core uses the first two fields; the label is for tools such as `fcb-ctl bindings`.

The filesystem plugin also supports named sources `FCB_SOURCES_<name>` with toggle, cycle, and picker bindings; see [Source switching](source-switching.md). Leader sequences come from `FCB_LEADER` and `FCB_LEADER_BINDINGS` in `plugins/fs/fcb-keys`; see [Leader keys](leader-keys.md). Cursor memory uses `plugins/fs/fcb-cursor` and the fzf `load` event; see [Cursor memory](cursor-memory.md).

See [Examples](examples.md) for short hook examples. The plugin ideas document is kept outside the mdBook at `ideas/plugin-ideas.md`.

## Test a plugin

Add a test file under `t/`. Source `t/helpers.bash` for the assertion helpers. Test the entry config by sourcing the core with `FCB_PLUGIN` set to your plugin. Test each helper as a standalone script with a temporary `FCB_SESSION_DIR`, then test the full source and filter pipeline. Run one test directly during development:

```sh
bash t/13-git.bash
```

Run the full suite before you finish:

```sh
bash t/run.bash
```

Every plugin must have a README and tests. Add the README and test to the plugin directory list in `Makefile` if you add a new bundled plugin.
