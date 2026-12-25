# Manual test list

Use this list to test the Bash implementation and the Go port by hand. Test each plugin on its own. Put an `x` in a box when a check passes.

The repository has two implementations:

- Bash: `fcb-complete.bash`, `scripts/fcb`, `scripts/fcb-ctl`, and `plugins/`.
- Go: `classic-go/` and its single binary `classic-go/bin/fcb`.

## Test data

Create one sample project for both implementations:

```sh
mkdir -p ~/fcb-test/repo/src/deep ~/fcb-test/repo/build ~/fcb-test/other
cd ~/fcb-test/repo
git init -q
printf 'ignored.log\nbuild/\nsecret/\n' > .gitignore
mkdir -p secret
printf 'hello needle\nsecond line\n' > src/main.go
printf 'needle in deep file\n' > src/deep/deep.txt
printf 'tracked text\n' > README.md
printf 'ignored data needle\n' > ignored.log
printf 'secret data needle\n' > secret/hidden.txt
printf 'build data needle\n' > build/out.txt
git add README.md src/main.go .gitignore
printf 'changed tracked\n' > README.md
printf 'untracked\n' > untracked.txt
```

Expected fixture:

- `README.md` is tracked and modified (` M`).
- `src/main.go` and `src/deep/deep.txt` exist.
- `untracked.txt` is untracked (`??`).
- `ignored.log`, `build/`, and `secret/` are ignored by `.gitignore`.

---

# A. Bash implementation

## A0. Setup

```sh
cd Fzf-Complete-Bash
source ./fcb-complete.bash
```

Use the scripts from the clone:

```sh
export PATH="$PWD/scripts:$PATH"
fcb --version
fcb-ctl version
```

- [ ] `fcb --version` prints `fcb 3.0 (<commit SHA1>)`.
- [ ] `fcb-ctl version` prints `fcb-ctl 3.0 (<commit SHA1>)`.
- [ ] The config is `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`; the clone's `fcb-complete.conf` is not changed.

## A1. Core widget and insertion

Run interactive tests in `~/fcb-test/repo`.

- [ ] Type `vim src/fi` and press `Ctrl-F`. The picker lists entries in `src/` whose names start with `fi`.
- [ ] Type `vim src/` and press `Ctrl-F`. The picker lists all entries in `src/`.
- [ ] Type `vim ` and press `Ctrl-F`. The picker lists the current directory.
- [ ] Type `vim ~/fcb-test/repo/sr` and press `Ctrl-F`. `~` expands; the inserted path starts with `~`.
- [ ] Type `vim $PWD/sr` and press `Ctrl-F`. `$PWD` expands.
- [ ] Type `echo $(pwd)` and press `Ctrl-F` on the word. Command substitution is not run.
- [ ] Select a directory. The inserted path ends with `/` and has no trailing space.
- [ ] Select a file. The inserted path ends with one space.
- [ ] Mark two files with `Tab` and press `Enter`. Both paths are inserted with one space between them.
- [ ] Type a path with `/` and accept. The path is absolute.
- [ ] Set `FCB_INSERT_FULL_PATH=1` and accept a file in the current directory. The full absolute path is inserted.
- [ ] Press `Esc` in the picker. The command line does not change.
- [ ] Type `FCB_PLUGIN=git vim src/` and press `Ctrl-F`. The git plugin opens for this completion only. The next `Ctrl-F` uses `fs` again.
- [ ] Type `FCB_PLUGIN=git FCB_GIT_UNTRACKED=0 vim ` and press `Ctrl-F`. Leading `FCB_*` assignments apply to that completion only.
- [ ] Put text after the cursor, e.g. `echo src/fi| tail`. Accept an entry. The text after the cursor is kept.
- [ ] Use a word after each break character (`"`, `'`, `@`, `>`, `<`, `=`, `;`, `|`, `&`, `(`, `:`). The word is split at the break.

## A2. Core picker keys and display

- [ ] `Tab` marks a row and moves down. `Shift-Tab` marks a row and moves up.
- [ ] `Alt-A` marks all matches. `Alt-Shift-A` clears all marks.
- [ ] `Alt-T` jumps to the first match. `Alt-B` jumps to the last match.
- [ ] `Alt-.` hides and shows dotfiles and reloads the list.
- [ ] `Alt-D` toggles deep scan and reloads the list.
- [ ] `Alt-V` shows and hides the preview.
- [ ] `Alt-Z` zooms the preview to 85% and back. The info line shows `zoom` while zoomed.
- [ ] `Alt-z` shows and hides the size column and reloads.
- [ ] `Alt-K` cycles the kind lens: all, dirs, files.
- [ ] `Alt-E` cycles named filter sets in alphabetical order: none -> first set -> all sets -> none (when sets are defined).
- [ ] `Alt-N` turns navigation on and off.
- [ ] `Alt-F` closes and reopens the picker at full height. The query is kept. Press again to return.
- [ ] `Alt-?` opens the help file in the pager. With `FCB_HELP_INLINE=1`, help also shows as a header.
- [ ] `Right` enters the focused directory. `Left` goes to the parent directory.
- [ ] With navigation off, `Right` and `Left` do nothing.
- [ ] `Alt-M` adds the current directory as a bookmark. Press again; no duplicate is added.
- [ ] `Alt-R` removes the current directory bookmark.
- [ ] `Alt-L` (or `Alt-'`) opens the bookmark list. `Enter` jumps to the bookmark. `Esc` returns to the files list.
- [ ] In bookmark mode, `Alt-R` removes the focused bookmark. `Tab` does not mark bookmark rows.
- [ ] The info line shows `POS/MATCH (TOTAL)` and `picked N · SIZE` when marks exist.
- [ ] Leave a directory and return. The cursor returns to the entry used before (cursor memory).

## A3. Core config, CLI, and docs

Use `./scripts/fcb` and `./scripts/fcb-ctl` in the clone.

- [ ] `./scripts/fcb --help` prints usage.
- [ ] `./scripts/fcb ~/fcb-test/repo` prints selected absolute paths, one per line.
- [ ] `./scripts/fcb ~/fcb-test/repo ~/fcb-test/other` lists both roots together. Duplicate roots are listed once.
- [ ] `./scripts/fcb --query TODO ~/fcb-test/repo` starts with query `TODO`.
- [ ] `./scripts/fcb --kind files ~/fcb-test/repo` starts with files only.
- [ ] `./scripts/fcb --kind dirs ~/fcb-test/repo` starts with directories only.
- [ ] `./scripts/fcb --plugin git ~/fcb-test/repo` uses git for one run.
- [ ] `./scripts/fcb --preset size-and-dirs ~/fcb-test/repo` uses the preset for one run.
- [ ] `./scripts/fcb -c FILE ~/fcb-test/repo` loads another config file for one run.
- [ ] `./scripts/fcb` with a non-directory argument exits `2`.
- [ ] `./scripts/fcb --bad-option` exits `2`.
- [ ] Cancel `./scripts/fcb`: it exits `130`.
- [ ] `./scripts/fcb-ctl get` prints effective settings.
- [ ] `./scripts/fcb-ctl get FCB_PLUGIN` prints the current plugin.
- [ ] `./scripts/fcb-ctl set FCB_HEIGHT --height=20` edits the user config, not the clone's `fcb-complete.conf`.
- [ ] `./scripts/fcb-ctl -f FILE set FCB_HEIGHT --height=20` edits `FILE` only.
- [ ] `./scripts/fcb-ctl -f base.conf -f local.conf get FCB_HEIGHT` reads both files in order.
- [ ] `./scripts/fcb-ctl -v FCB_PLUGIN=git get FCB_SOURCE` applies the variable for one command.
- [ ] `./scripts/fcb-ctl bindings` prints the effective bindings.
- [ ] `./scripts/fcb-ctl check-config` prints no error for a valid config.
- [ ] A bad config (unquoted value with spaces) makes `check-config` fail.
- [ ] `./scripts/fcb-ctl presets` lists shipped presets.
- [ ] `./scripts/fcb-ctl preset size-and-dirs` selects the preset. `preset` with no name prints it.
- [ ] `./scripts/fcb-ctl preset reset` resets defaults and selects the `fs` plugin.
- [ ] `./scripts/fcb-ctl completion bash` prints a completion script.
- [ ] `./scripts/fcb-ctl mdbook` opens or prints the built documentation (needs `mdbook`).
- [ ] `./scripts/fcb-ctl install --print` prints shell setup lines.
- [ ] `fcb-ctl bookmarks list`, `path`, `add DIR`, `add NAME : DIR`, and `remove` work.
- [ ] `./scripts/fcb` with `NAME:` opens the named bookmark.
- [ ] Project config: create `.fcb.conf` in `~/fcb-test/repo` with `FCB_SHOW_SIZE=1`. Open `fcb ~/fcb-test/repo`; size is shown.
- [ ] `FCB_PROJECT_CONFIG=0` ignores `.fcb.conf`.
- [ ] A `.fcb.conf` in a parent directory applies when `FCB_PROJECT_CONFIG_ROOT=1`.
- [ ] `FCB_CONFIG=file1:file2` loads both files left to right.
- [ ] Edit the config and press `Ctrl-F` again. The new setting applies.
- [ ] `FCB_PLUGINS='fs git'` adds plugin switching keys. `Alt-p` cycles plugins and keeps the session. `Alt-Shift-P` opens the plugin picker.
- [ ] `fcb-ctl plugin rg fs` writes `FCB_PLUGIN=rg` and `FCB_PLUGINS='rg fs'`. The next picker starts in rg mode, and `Alt-p` switches to fs and back without another `fcb-ctl` call. `fcb-ctl plugin rg` writes `FCB_PLUGINS=rg`; `Alt-p` switches between rg and fs.
- [ ] Optional readline keys: remove plain `Ctrl-F` and bind `Ctrl-F f`, `Ctrl-F r`, and `Ctrl-F g` as shown in the key bindings documentation. Each sequence opens the picker in that mode directly. `make install` still installs only plain `Ctrl-F`.
- [ ] Mark several files with `Tab` and press `Enter`. The widget inserts them separated by one space.
- [ ] In the rg plugin, selected matches are inserted separated by one space. The default result is the file path only, without a line number.

## A4. Panel: preview, color, and named sources

- [ ] Preview shows file content for a text file.
- [ ] Preview shows directory content for a directory.
- [ ] Preview shows `file` and `stat` details for a binary file.
- [ ] `FCB_PREVIEW_FILE='head -n 5 -- {}'` changes the file preview.
- [ ] `FCB_PREVIEW_DIR='ls -lh -- {}'` changes the directory preview.
- [ ] `FCB_PREVIEW_BINARY='file -- {}'` changes the binary preview.
- [ ] `FCB_PREVIEW='--preview-window=right:65%:wrap:hidden'` starts with the preview hidden.
- [ ] `Alt-V` shows and hides a hidden preview.
- [ ] `Alt-X` flips the preview between the right side and the bottom. The size and hidden state stay the same.
- [ ] Switch from `rg` (preview at the bottom) to `fs` with `Alt-p`. The preview moves back to the right side with `right:65%:wrap`.
- [ ] `FCB_PREVIEW_COMMAND=` disables the preview. `Alt-Z` does nothing.
- [ ] `FCB_COLOR=0` turns off name colors.
- [ ] Any non-empty `NO_COLOR` (including `NO_COLOR=0`) turns off colors, including fzf colors. `NO_COLOR=0 <Ctrl-F>` shows no colors.
- [ ] `NO_COLOR=1 FCB_FORCE_COLOR=1 fcb ~/fcb-test/repo` shows colors, including fzf colors.
- [ ] `NO_COLOR=0 FCB_FORCE_COLOR=1 fcb ~/fcb-test/repo` shows colors, including fzf colors.
- [ ] `FCB_PALETTE=high-contrast` changes status colors.
- [ ] Type `FCB_COLOR=0 FCB_PALETTE=high-contrast vim a` and press `Ctrl-F`. That picker has no name colors and uses the high-contrast palette; the next `Ctrl-F` returns to the configured values.
- [ ] Run `export FCB_COLOR=0 FCB_PALETTE=high-contrast`, press `Ctrl-F`, then `unset FCB_COLOR FCB_PALETTE`. The exported values apply on the next `Ctrl-F`; after `unset` the config values return.
- [ ] `FCB_ASCII=1` uses ASCII punctuation.
- [ ] `FCB_SORT_MODE=alpha` sorts alphabetically; `mtime` sorts newest first.
- [ ] `FCB_DIRS_FIRST=0` shows files and directories in one order.
- [ ] Define two named sources:

```sh
FCB_SOURCES_git="./plugins/git/fcb-git-source"
FCB_SOURCES_txt="bash -c 'printf \"0\\t0\\tf\\t$PWD/README.md\\n\"'"
```

- [ ] `Alt-O` toggles between the default source and `FCB_SOURCE_TOGGLE` (or the first named source).
- [ ] `Alt-c` cycles default and all named sources. The info line shows `<name>>`.
- [ ] `Alt-Shift-C` opens the source picker. Cancel keeps the current source.
- [ ] A failing source shows an error in the info line and returns to the default list.
- [ ] Leader keys: set `FCB_LEADER=alt-g` and `FCB_LEADER_BINDINGS='t=top; p=plugin git; s=source git'`.
- [ ] Press `Alt-g`; the prompt shows `Leader> `. Press `t` and jump to the top.
- [ ] With prefix sequences such as `t=top; tt=bottom`, `t` waits. `Enter` commits `t`; `Esc` cancels.
- [ ] An unknown leader sequence leaves leader mode and restores the query.
- [ ] `FCB_LEADER=` disables leader mode.

## A5. Plugin: `fs`

Select with `fcb-ctl plugin fs` or `fcb --plugin fs`.

- [ ] Lists files, directories, and symlinks in the current directory.
- [ ] Dotfiles show by default. `FCB_SHOW_HIDDEN=0` hides them unless the prefix starts with `.`.
- [ ] `FCB_MAXDEPTH=1` shows one level. `Alt-D` shows deeper entries up to `FCB_SUBDIRS_DEPTH`.
- [ ] `FCB_SCAN_SUBDIRS=1` starts with deep scan on.
- [ ] `FCB_FIND_TYPE=f` shows files only. `d` shows directories only.
- [ ] Junk names in `FCB_JUNK` (space-separated names or globs; default `.git node_modules`) are pruned while `FCB_IGNORE_JUNK=1`. `FCB_IGNORE_JUNK=0` disables junk pruning and keeps `.git` and `node_modules`.
- [ ] `FCB_JUNK='.git node_modules .cache *.tmp' vim src/<Ctrl-F>` prunes those names for that completion only.
- [ ] `FCB_EXCLUDE='build secret'` prunes those names. A pattern with `/`, for example `FCB_EXCLUDE='src/generated build/*.tmp'`, matches the path instead.
- [ ] `FCB_GITIGNORE=1` hides `ignored.log`, `build/`, and `secret/`.
- [ ] `Alt-I` and `Alt-I` with Shift (Alt+Shift+I) both toggle `.gitignore` filtering and reload. Both cases work.
- [ ] `FCB_GITIGNORE=0` shows ignored files from the start.
- [ ] Define two named sets: `export FCB_FILTER_SET_web='node_modules, dist, *.min.js'` and `export FCB_FILTER_SET_docs='*.pdf, *.docx, site/'`.
- [ ] `FCB_FILTER_SETS_ACTIVE=web` starts with the `web` patterns pruned. With no active set, `Alt-E` shows `docs`; press again to add `web`; press again to clear both.
- [ ] `FCB_FILTER_SETS_ACTIVE='web' FCB_FILTER_SET_docs='*.pdf' vim src/<Ctrl-F>` starts with `web` active and `Alt-E` adds `docs` for that completion only.
- [ ] `unset FCB_FILTER_SET_web FCB_FILTER_SET_docs`; `Alt-E` is no longer bound when no `FCB_FILTER_SET_*` is defined.
- [ ] `FCB_EXCLUDE='build *.log' fcb ~/fcb-test/repo` excludes those patterns for that CLI run only.
- [ ] Prefix matching `src/fi` lists only matching names. Glob matching `src/*.txt` works.
- [ ] `Alt-/` switches the current session to the `rg` plugin with the typed query.
- [ ] In the rg picker, pressing `Alt-/` again shows an `rg: ` prompt. Type a new pattern and press Enter; the list reloads with the new pattern and the picker does not freeze. Press Enter with an empty line to cancel the prompt.
- [ ] `FCB_RG_JUMP_BIND=` disables the jump key.
- [ ] `FCB_SHOW_TITLE=0` hides the path in the info line.
- [ ] `FCB_SHOW_FULL_PATH=1` shows absolute paths in the name column.
- [ ] `FCB_PATH_TILDE=1` shows `$HOME` as `~` in the title.
- [ ] A long directory title is shortened with `…` and keeps counts visible.
- [ ] Marks survive a reload, a directory change, and a plugin switch in the same session.

## A6. Plugin: `fd`

Needs `fd` or `fdfind`.

Select with `fcb-ctl plugin fd` or `fcb --plugin fd`.

- [ ] The list uses `fd` instead of `find`.
- [ ] Files sort alphabetically by default (`FCB_SORT_MODE=alpha`), not by mtime.
- [ ] Directories come first by default (`FCB_DIRS_FIRST=1`).
- [ ] `FCB_DIRS_FIRST=0` mixes files and directories.
- [ ] Dotfiles follow `Alt-.` and `FCB_SHOW_HIDDEN`.
- [ ] Deep scan follows `Alt-D` and `FCB_SCAN_SUBDIRS`.
- [ ] Kind lens follows `Alt-K` and `FCB_FIND_TYPE`.
- [ ] Junk and exclude pruning work (`FCB_JUNK`, `FCB_IGNORE_JUNK`, `FCB_EXCLUDE`).
- [ ] Named filter sets and `Alt-E` work.
- [ ] `.gitignore` pruning works. `Alt-I` and `Alt-Shift-I` both toggle it.
- [ ] `FCB_GITIGNORE=0` disables `.gitignore` pruning.
- [ ] `FCB_FD_BIN=/path/to/fd` uses that binary.
- [ ] Prefix and glob matching work.
- [ ] Preview, navigation, marks, bookmarks, help, and result insertion work like `fs`.
- [ ] `FCB_PLUGIN=fd fcb ~/fcb-test/repo` prints selected paths.

## A7. Plugin: `git`

Needs `git`. Select with `fcb-ctl plugin git` or `fcb --plugin git`.

- [ ] Lists tracked files and untracked files that are not ignored.
- [ ] Lists directories that contain listed files, so navigation works.
- [ ] `Right` enters a listed directory; `Left` returns.
- [ ] `Alt-D` deep scan, prefix matching, and glob matching work.
- [ ] Dotfiles follow `Alt-.` and `FCB_SHOW_HIDDEN`.
- [ ] The two-character git status column shows by default: ` M` for `README.md`, `??` for `untracked.txt`.
- [ ] Directories show an aggregated status: ` M` when a file inside is modified, `??` when only untracked files are inside.
- [ ] `FCB_GIT_SHOW_STATUS=0` hides the status column.
- [ ] `FCB_GIT_SHOW_CLEAN=0` hides unchanged tracked files.
- [ ] `Alt-U` toggles untracked files on and off.
- [ ] `FCB_GIT_UNTRACKED=0` starts with tracked files only.
- [ ] `Alt-I` and `Alt-Shift-I` toggle `.gitignore` filtering. Ignored files appear with `!!`.
- [ ] `FCB_GITIGNORE=0` shows ignored files from the start.
- [ ] Display paths are relative to the scan root, even with `FCB_SHOW_FULL_PATH=1`.
- [ ] Outside a git repository the list is empty and there is no error.
- [ ] `FCB_PALETTE=high-contrast` changes status colors.
- [ ] Preview, marks, bookmarks, help, and result insertion work. Inserted paths are absolute in CLI mode.
- [ ] In a nested repository under the scan root, the nested repository is used for entries inside it.

## A8. Plugin: `rg`

Needs `rg`. Select with `fcb-ctl plugin rg` or `fcb --plugin rg`.

- [ ] `FCB_RG_PATTERN=needle fcb --plugin rg ~/fcb-test/repo` lists matching lines.
- [ ] With `FCB_RG_PATTERN` empty, the list is empty until a pattern is entered.
- [ ] By default (`FCB_RG_LIVE=0`), `rg` runs once. fzf fuzzy matching searches only the match text, not the path.
- [ ] Select a match. Output is the absolute file path only, without a line number, by default (`FCB_RG_RESULT_FORMAT=path`).
- [ ] `FCB_RG_RESULT_FORMAT=path-line` prints the absolute path and line number.
- [ ] `FCB_RG_RESULT_FORMAT=path-line-column` prints path, line, and column.
- [ ] `FCB_RG_SEPARATOR='|'` changes the separator in the output.
- [ ] `FCB_RG_LIVE=1` disables fzf fuzzy matching and shows matching lines for each typed query. An empty query lists all lines.
- [ ] `Alt-/` prompts for a new pattern on the terminal.
- [ ] `Ctrl-R` reloads matches with the current query.
- [ ] `Alt-V` toggles the preview. `Alt-C` cycles preview context: 3, 6, 15, 30.
- [ ] `Alt-X` flips the rg preview from the bottom to the right side and back.
- [ ] The preview centers the match line and highlights it. It uses `bat` when available; without `bat`, it uses the fallback with a `> ` marker.
- [ ] `FCB_RG_PREVIEW=0` starts with the preview hidden.
- [ ] `FCB_RG_PREVIEW_WINDOW=right:60%:wrap` changes the preview window.
- [ ] The info line shows the pattern and match count. `FCB_RG_INFO=0` hides it.
- [ ] From `fs`, press `Alt-/` after typing a query. The session switches to `rg` and uses the query as the pattern. `FCB_RG_JUMP_CLEAR_QUERY=1` clears it.
- [ ] `FCB_RG_CASE=sensitive`, `insensitive`, and `smart` change case matching.
- [ ] `FCB_RG_FIXED=1` treats the pattern as a literal string.
- [ ] `FCB_RG_WORD=1` matches whole words only.
- [ ] `FCB_RG_GLOB='*.go'` and `FCB_RG_TYPE=go` limit file types.
- [ ] `FCB_RG_HIDDEN=1` searches hidden files; `FCB_RG_NO_IGNORE=1` searches ignored files.
- [ ] `FCB_RG_FOLLOW=1` follows symlinks.
- [ ] `FCB_RG_MULTILINE=1` allows multiline matches.
- [ ] By default only one match per file is listed. Press `Alt-O` to show all matches and press it again to return to one match per file. `FCB_RG_ONE_PER_FILE=0` starts with all matches.
- [ ] `FCB_RG_MAX_LINES=5` limits matches per file.
- [ ] `FCB_RG_MAX_COLS` truncates long display lines.
- [ ] `FCB_RG_EXTRA_ARGS` passes extra arguments to `rg`.
- [ ] In the widget, mark two rg results and accept them. They are inserted separated by one space.
- [ ] `FCB_RG_COLOR=0` and any non-empty `NO_COLOR` (including `0`) turn off path color. `FCB_FORCE_COLOR=1` forces it.
- [ ] `FCB_RG_COLUMN=0` hides the column. `FCB_RG_RELATIVE=0` shows absolute locations.
- [ ] `FCB_RG_DEDUPE=0` shows duplicate matches.
- [ ] `Alt-I` and `Alt-Shift-I` toggle `.gitignore` filtering and reload matches.
- [ ] `FCB_RG_BIN` points to another `rg` binary.
- [ ] A typed directory word at the cursor is searched. Otherwise `FCB_RG_PATH` is used, then `FCB_CWD`.
- [ ] `FCB_START_ROOTS` searches all roots.
- [ ] Standalone CLI: `plugins/rg/fcb-rg -p needle --format path-line-column ~/fcb-test/repo` prints references.
- [ ] A missing `rg` binary shows a status message in the prompt.
- [ ] `FCB_RG_BIND_RELOAD`, `PROMPT`, `PREVIEW`, `CONTEXT`, and `ONE_PER_FILE` can be changed; an empty value disables the key.

## A9. Plugin: `template`

Select with `fcb-ctl plugin template` or `fcb --plugin template`.

- [ ] The picker opens with an empty list and no error.
- [ ] The status line shows the current word or directory and the counts.
- [ ] `FCB_PLUGIN=template fcb ~/fcb-test/repo` exits cleanly with no output or a cancel code.
- [ ] The help key opens the sample help text.
- [ ] `FCB_BIND_TEMPLATE_ACTION=example` enables the sample binding.
- [ ] `fcb-ctl check-config` passes for the template plugin.
- [ ] Copy the template to another directory, rename the entry to `fcb-mytool.conf`, and select it by path: `fcb --plugin /path/to/mytool` opens without error.
- [ ] Set `FCB_PLUGIN=$PWD/plugins/fs` (a plugin by directory path). The fs plugin works.

---

# B. Go port (`classic-go`)

## B0. Build, install lines, and first run

```sh
cd classic-go
make
eval "$(./bin/fcb --shell-init)"
source <(./bin/fcb --completion bash)
```

- [ ] `make` builds `bin/fcb`.
- [ ] `./bin/fcb --help` prints usage.
- [ ] `./bin/fcb --version` or `-V` prints the version.
- [ ] First run creates `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config` from the built-in template.
- [ ] The created config has comments and all settings commented out.
- [ ] `FCB_CONFIG=/tmp/test-fcb-config fcb ...` creates and uses another config file.
- [ ] `FCB_CONFIG=file1:file2` loads both files in order; later values win.
- [ ] `fcb -c FILE` uses `FILE` for that CLI run only.
- [ ] `FCB_*` names work in config, environment, and `--control get/set`.
- [ ] Config values support quotes, trailing comments, `~`, `$VAR`, `${VAR:-default}`, and `$((2+3))`.
- [ ] An unquoted value with spaces or globs fails with `quote it` and the file and line.
- [ ] A malformed assignment or unbalanced parentheses fails with `invalid Bash syntax`.
- [ ] A directory as the config path or an unreadable file fails with `config is not readable`.
- [ ] A config error in the CLI exits `1` with `fcb: ...`.
- [ ] A config error in the widget fails without changing the command line.
- [ ] Environment variables win over project config, which wins over user config.

## B1. Widget and insertion

Run interactive tests in `~/fcb-test/repo`.

- [ ] Type `vim src/fi` and press `Ctrl-F`. Entries in `src/` that start with `fi` are listed.
- [ ] Type `vim src/` and press `Ctrl-F`. `src/` is listed.
- [ ] Empty word lists the current directory, one level.
- [ ] `~/fcb-test/repo/sr` expands `~`.
- [ ] `$PWD/sr` expands `$PWD`. An unset variable stays literal.
- [ ] `$(...)` and backticks are not run.
- [ ] `dir/*.txt` glob matching works.
- [ ] `Tab` marks a row and moves down. `Shift-Tab` marks a row and moves up.
- [ ] `Alt-A` marks all matches. `Alt-Shift-A` clears all marks.
- [ ] `Enter` inserts marked paths, or the focused row when nothing is marked.
- [ ] `Esc` closes the picker and leaves the command line alone.
- [ ] A directory is inserted with a trailing `/` and no space.
- [ ] A file is inserted with a trailing space.
- [ ] Paths under the current directory are inserted relative. Other paths are absolute.
- [ ] `FCB_INSERT_FULL_PATH=1` always inserts absolute paths.
- [ ] A path with spaces or special characters is quoted with backslash escapes.
- [ ] Text after the cursor is kept.
- [ ] `Alt-F` reopens the picker at 100% height, keeps the query, and does not rescan. Press again to return.

## B2. Picker keys and display

- [ ] `Alt-T` jumps to top. `Alt-B` jumps to bottom.
- [ ] `Alt-.` toggles hidden files and reloads.
- [ ] `Alt-D` toggles deep scan and reloads.
- [ ] `Alt-S` toggles the size column and reloads rows.
- [ ] `Alt-Z` zooms the preview and back. `FCB_PREVIEW_ZOOM_WINDOW` changes the zoom window.
- [ ] `Alt-V` toggles the preview.
- [ ] `Alt-K` cycles kind lens: all, dirs, files.
- [ ] `Alt-E` cycles named filter sets and clears after the last set.
- [ ] `Alt-N` toggles navigation. With navigation off, `Right` and `Left` do nothing.
- [ ] `Alt-M` bookmarks the current directory. `Alt-R` removes it. The info line reports `bookmarked:`, `already bookmarked:`, `removed:`, or `not bookmarked:`.
- [ ] `Alt-L` (or `Alt-'`) opens the bookmark list. `Enter` jumps to the bookmark and returns to files. `Esc` returns without choosing. `Alt-L` and `Alt-'` toggle back.
- [ ] In bookmark mode, `Alt-R` removes the focused bookmark, `Alt-M` does nothing, and `Tab` does not mark rows.
- [ ] Marks survive navigation and bookmark jumps.
- [ ] The info line shows position, match count, total count, and picked count and size.
- [ ] `Alt-?` shows the key cheat sheet in the header and press again to return.
- [ ] Set a key variable to empty (for example `FCB_BIND_TOGGLE_SIZE=`) and confirm the key is disabled.

## B3. Sources, leader keys, and project config

```sh
FCB_SOURCES_tracked='git ls-files -z | xargs -0 stat -c "%Y\t%s\tf\t%n"'
FCB_SOURCES_bad='false'
```

- [ ] `Alt-O` toggles the configured or first named source. The prompt shows `tracked> `.
- [ ] `Alt-c` cycles default and named sources.
- [ ] `Alt-Shift-C` opens the source picker. Cancel keeps the current source.
- [ ] `FCB_SOURCE_TOGGLE` selects which source `Alt-O` uses.
- [ ] A failing source shows `source failed: bad` and falls back to the normal listing.
- [ ] A source with no valid records gives an empty list.
- [ ] A four-field record (`mtime`, `size`, `kind`, `path`) works.
- [ ] A three-field record (`tag`, `path`, `mtime size kind`) works.
- [ ] Source keys appear only for `fs` and `git` when at least one source exists.
- [ ] Leader keys: `FCB_LEADER=alt-g` and `FCB_LEADER_BINDINGS='top=top; h=hidden; p=plugin git; s=source tracked'`.
- [ ] Press `Alt-g`; the prompt shows `Leader> `, search is off, and the query is cleared.
- [ ] Type `h`; hidden files toggle and the query and search are restored.
- [ ] `p` switches to git. `s` switches to the named source.
- [ ] Prefix keys wait for more input. `Enter` commits the shorter key. `Esc` leaves leader mode without action.
- [ ] An unknown sequence restores the query. A raw fzf action such as `toggle-preview` works.
- [ ] `FCB_LEADER=` disables leader mode.
- [ ] Project config: `FCB_SHOW_SIZE=1` in `~/fcb-test/repo/.fcb.conf` shows size.
- [ ] `FCB_PROJECT_CONFIG=0` ignores the project file.
- [ ] `FCB_PROJECT_CONFIG_ROOT=1` finds `.fcb.conf` in a parent directory.
- [ ] `FCB_PROJECT_CONFIG_FILE=other.conf` uses another file name.
- [ ] Environment variables win over the project file.

## B4. Preview, config options, and display

- [ ] Directory preview uses `tree` when present, else `ls`.
- [ ] Text preview uses `bat` when present, else `head`.
- [ ] Binary preview shows `file` and `stat` output.
- [ ] `FCB_PREVIEW=0` starts with the preview hidden.
- [ ] `FCB_PREVIEW_FILE='sed -n "1,80p" "$1"'` changes the text preview.
- [ ] `FCB_PREVIEW_DIR='ls -lh "$1"'` changes the directory preview.
- [ ] `FCB_PREVIEW_BINARY='file "$1"'` changes the binary preview.
- [ ] A `{}` placeholder in a custom preview command is replaced with the path.
- [ ] `FCB_PATH_WIDTH=20` truncates a long title with `…`.
- [ ] `FCB_PATH_TILDE=0` shows the full home path.
- [ ] `FCB_SHOW_TITLE=0` hides the path title.
- [ ] `FCB_SHOW_FULL_PATH=1` shows absolute paths in the list.
- [ ] `FCB_COLOR=0` disables colors.
- [ ] `FCB_MATCH_COLOR='#00FF00'` changes the match highlight.
- [ ] `FCB_LAYOUT=default` changes the layout.
- [ ] `FCB_BORDER=1` draws a border.
- [ ] `FCB_HEIGHT=20` changes the height.
- [ ] `FCB_MAXDEPTH=1` and `FCB_SUBDIRS_DEPTH` control depth.
- [ ] `FCB_FIND_TYPE=f` limits to files; `d` limits to directories.
- [ ] `FCB_IGNORE_JUNK=0` keeps junk; `FCB_JUNK` changes junk names.
- [ ] `FCB_EXCLUDE='build secret'` prunes those patterns.
- [ ] `FCB_FILTER="grep -v '/build/'"` filters entries after discovery.
- [ ] `FCB_SORT_MODE=alpha` sorts by name; `mtime` sorts newest first.
- [ ] `FCB_DIRS_FIRST=0` mixes files and directories.
- [ ] `FCB_FILTER_SET_web='node_modules, *.min.js'` and `FCB_FILTER_SETS_ACTIVE=web` filter at startup.
- [ ] `FCB_SOURCE` replaces the built-in walk in the `fs` plugin.

## B5. Plugin: `fs` (Go)

Select with `fcb --plugin fs`. `fs` is the default.

- [ ] Lists one root, several roots (`fcb DIR1 DIR2`), and `FCB_START_ROOTS` (newline-separated).
- [ ] Command-line directories win over `FCB_START_ROOTS`.
- [ ] Duplicate roots are listed once. Display names are relative to the longest matching root.
- [ ] `FCB_GITIGNORE=1` hides `ignored.log`, `build/`, and `secret/`, including nested `.gitignore` files, `**`, anchored rules, directory-only rules, and `!` exceptions.
- [ ] `Alt-I` toggles `.gitignore` filtering and reloads. Ignored entries reappear.
- [ ] `FCB_GITIGNORE=0` shows ignored entries from the start.
- [ ] `Alt-.` toggles hidden files and reloads. `FCB_SHOW_HIDDEN=0` starts hidden.
- [ ] `Alt-D` toggles deep scan and reloads.
- [ ] `Right` descends into the focused directory and clears the prefix. `Left` goes to the parent. At `/` it stays.
- [ ] Cursor memory: leave a directory and return; the cursor returns to the remembered entry. Going up places the cursor on the directory just left.
- [ ] Marks survive descend, ascend, and bookmark jumps.
- [ ] `Alt-M`, `Alt-R`, `Alt-L`, and `Alt-'` work as described in B2.
- [ ] `FCB_RG_JUMP` key `Alt-/` switches to the rg plugin. `FCB_RG_JUMP_CLEAR_QUERY=0` keeps the query.
- [ ] `FCB_INSERT_FULL_PATH=1` inserts full paths from the widget.
- [ ] `fcb ~/fcb-test/repo` prints selected paths; cancel exits `130`; nothing selected prints nothing.

## B6. Plugin: `git` (Go)

Needs `git`. Select with `fcb --plugin git`.

- [ ] Lists tracked files and, by default, untracked files that are not ignored.
- [ ] Lists directories that contain listed entries. `Right` and `Left` navigate.
- [ ] Status column shows ` M` for `README.md`, `A ` for staged new files, `??` for `untracked.txt`.
- [ ] Directory status aggregates files inside: a tracked change wins, then `??`, then `!!`.
- [ ] `FCB_GIT_SHOW_STATUS=0` hides the status column.
- [ ] `FCB_GIT_SHOW_CLEAN=0` hides clean files.
- [ ] `Alt-U` toggles untracked files and reloads. `FCB_GIT_UNTRACKED=0` starts without them. `FCB_BIND_GIT_UNTRACKED=` disables the key.
- [ ] `Alt-I` toggles `.gitignore` filtering. When off, ignored files appear with `!!`.
- [ ] `FCB_GITIGNORE=0` shows ignored files from the start.
- [ ] Display names are always relative in the list.
- [ ] The git repository that contains the scan root is used, including a nested repository.
- [ ] Outside a git repository the list is empty and there is no error.
- [ ] Depth, hidden, prefix, `FCB_FILTER`, and sorting apply.
- [ ] Selected paths are absolute in CLI mode.
- [ ] Named sources work with the git plugin.
- [ ] Preview, bookmarks, cursor memory, and marks work.

## B7. Plugin: `rg` (Go)

Needs `rg`. Select with `fcb --plugin rg`.

- [ ] `FCB_RG_PATTERN=needle fcb --plugin rg ~/fcb-test/repo` lists matches.
- [ ] With an empty pattern the list is empty until a pattern is set.
- [ ] Rows show location and match text. fzf searches only the match text (`--nth=2`).
- [ ] Pick a match. Output is the absolute file path only, without a line number, by default (`FCB_RG_RESULT_FORMAT=path`).
- [ ] `FCB_RG_RESULT_FORMAT=path-line` prints the absolute path and line number.
- [ ] By default only one match per file is listed. Press `Alt-O` to show all matches and press it again to return to one match per file. `FCB_RG_ONE_PER_FILE=0` starts with all matches.
- [ ] `FCB_RG_RESULT_FORMAT=path-line-column` prints path, line, and column.
- [ ] `FCB_RG_SEPARATOR='|'` changes the separator.
- [ ] `FCB_RG_LIVE=1` reloads matches for each query change and fzf does no fuzzy search.
- [ ] `Alt-/` prompts for a new pattern on the terminal.
- [ ] `Ctrl-R` reloads with the current query.
- [ ] `Alt-V` toggles the preview. `Alt-C` cycles context: 3, 6, 15, 30.
- [ ] The preview centers the match line, shows line numbers, and highlights it with `bat` when available. Without `bat`, the fallback highlighter shows a `> ` marker.
- [ ] `FCB_RG_PREVIEW=0` starts with the preview hidden.
- [ ] `FCB_RG_PREVIEW_WINDOW=down:60%:wrap` changes the window.
- [ ] `FCB_RG_PREVIEW_CONTEXT=5` sets the starting context.
- [ ] `FCB_RG_PREVIEW_HIGHLIGHT=none` skips `bat`.
- [ ] The prompt shows `rg: <pattern> (<count>)` and a status message for a missing or failing `rg`. `FCB_RG_INFO=0` hides it.
- [ ] `Alt-I` toggles `.gitignore` filtering and searches ignored files with `--no-ignore`.
- [ ] `FCB_RG_CASE=sensitive`, `insensitive`, and `smart` work.
- [ ] `FCB_RG_FIXED=1` and `FCB_RG_WORD=1` work.
- [ ] `FCB_RG_GLOB` and `FCB_RG_TYPE` limit files.
- [ ] `FCB_RG_HIDDEN=1`, `NO_IGNORE=1`, `FOLLOW=1`, and `MULTILINE=1` work.
- [ ] `FCB_RG_MAX_LINES`, `MAX_COLS`, and `EXTRA_ARGS` work.
- [ ] `FCB_RG_BIN` points to another `rg` binary.
- [ ] `FCB_RG_COLOR=0` turns off color. `FCB_RG_COLUMN=0` hides column. `FCB_RG_RELATIVE=0` shows absolute locations. `FCB_RG_DEDUPE=0` keeps duplicates.
- [ ] Several roots are searched together (several CLI directories or `FCB_START_ROOTS`).
- [ ] `FCB_RG_PATH` sets a search root.
- [ ] From another plugin, `Alt-/` jumps to `rg` and uses the typed query unless `FCB_RG_JUMP_CLEAR_QUERY=1`.
- [ ] An empty or invalid pattern shows a status message, not a crash.
- [ ] `FCB_RG_BIND_RELOAD`, `PROMPT`, `PREVIEW`, and `CONTEXT` can be changed; empty disables the key.

## B8. Plugin switching

```sh
FCB_PLUGINS='fs git rg'
```

- [ ] `Alt-p` cycles `fs` -> `git` -> `rg` -> `fs` and restarts the picker.
- [ ] With `FCB_PLUGINS='rg'`, `Alt-p` switches `rg` -> `fs` -> `rg`.
- [ ] `Alt-Shift-P` opens a nested plugin picker. Choose another plugin (for example `rg` or `git`) and press Enter. The picker restarts in the same session with that plugin's list and bindings.
- [ ] The query is kept across a switch, except when moving to `rg` with `FCB_RG_JUMP_CLEAR_QUERY=1`.
- [ ] If the current plugin is not in the list, `Alt-p` starts at the first plugin.
- [ ] With `FCB_PLUGINS` empty or equal to `fs`, `Alt-p` and `Alt-Shift-P` are not bound.
- [ ] `fcb --plugin badname DIR` exits `2` with `fcb: unknown plugin: badname`.
- [ ] `fcb --control plugin badname` exits `1`.
- [ ] An unknown plugin in the config file falls back to the `fs` listing.
- [ ] `fcb_use_plugin git` prints `fzf-complete: plugin git` and exports `FCB_PLUGIN=git`.
- [ ] `fcb_git` does the same as `fcb_use_plugin git`.
- [ ] `fcb_use_plugin fs` switches back.
- [ ] `fcb --plugin git` affects one CLI run only.

## B9. Control command

- [ ] `fcb --control` with no command prints the command list and exits `0`.
- [ ] `fcb --control help` prints the command list.
- [ ] `fcb --control version` prints the version.
- [ ] `fcb --control config` creates the config if needed and opens it in `$EDITOR` (default `vi`).
- [ ] `fcb --control get` prints all effective settings as `KEY = value`.
- [ ] `fcb --control get FCB_PLUGIN` prints one value.
- [ ] `fcb --control set FCB_SHOW_SIZE 1` writes the line. An existing line is replaced, not duplicated.
- [ ] A value with spaces or special characters is quoted and reads back unchanged.
- [ ] `fcb --control set BAD_KEY 1` fails and exits `1`.
- [ ] `fcb --control get` shows the new value after `set`.
- [ ] `fcb --control bindings` lists effective `FCB_BIND_*` values without the prefix.
- [ ] `fcb --control presets` lists presets with descriptions.
- [ ] `fcb --control preset NAME` prints `export KEY='value'` lines.
- [ ] `eval "$(fcb --control preset 1)"` applies size and dirs for one run.
- [ ] `fcb --control preset 5 --write` saves the preset to the config.
- [ ] `fcb --control preset ?` lists presets and all settings.
- [ ] Unknown preset name exits `1`.
- [ ] `fcb --control plugin` prints the configured plugin.
- [ ] `fcb --control plugin git` saves `FCB_PLUGIN=git`.
- [ ] `fcb --control plugins` lists `fs`, `git`, `rg`.
- [ ] `fcb --control check-config` prints `ok` and exits `0` for a valid config.
- [ ] `fcb --control check-config` prints the problem and exits `1` for a bad config.
- [ ] `fcb --control completion bash` prints the same script as `fcb --completion bash`.
- [ ] `fcb --control completion zsh` prints a usage error and exits `1`.
- [ ] `fcb --control mdbook` (or `docs`) writes and opens the embedded book, or prints its path without a browser opener.
- [ ] `fcb --control install --print` prints the two shell setup lines with the full binary path.
- [ ] Unknown control subcommand exits `1`.
- [ ] Each preset works: `0` reset, `1` size+dirs, `2` preview, `3` navigation, `4` git source, `5` ignore junk/build dirs, `6` hide hidden, `7` files only, `8` dirs only, `9` depth 3, `10` scan subdirs, `11` height 100%, `all`.
- [ ] Test the presets with `--write` and check the setting with `fcb --control get`, then reset with preset `0`.

## B10. Completion, tmux, docs, and tests

- [ ] `eval "$(fcb --completion bash)"` enables completion for `fcb`.
- [ ] Completion offers options: `--help`, `--version`, `--shell-init`, `--completion`, `--control`, `--plugin`.
- [ ] Completion offers plugins after `--plugin`: `fs`, `git`, `rg`.
- [ ] Completion offers control subcommands, setting names after `get`/`set`, preset names after `preset`, plugin names after `--control plugin`, `bash` after `--control completion`, and directories for normal arguments.
- [ ] Inside tmux with `FCB_TMUX=1`, the picker opens in a popup. `FCB_TMUX_OPTS` changes its size.
- [ ] `FCB_TMUX=0` opens inline.
- [ ] `make test` passes.
- [ ] `make check` passes (`go vet` and tests).
- [ ] `make book` builds the mdBook copy (needs `mdbook`).
- [ ] `man ./man/fcb.1` shows the man page (needs `man` and `groff`).

## B11. CLI behavior and exit codes

- [ ] `fcb [DIR...]` lists one or more roots and prints selected absolute paths.
- [ ] `mapfile -t files < <(fcb ~/fcb-test/repo)` captures paths.
- [ ] `fzf-complete` widget accepts cancel; the command line is unchanged.
- [ ] `fcb ~/does-not-exist` exits `2` with `fcb: not a directory: ...`.
- [ ] `fcb --bad-option` exits `2` with a usage line.
- [ ] Cancel in the picker exits `130`.
- [ ] Accept with nothing selected prints nothing and exits `0`.
- [ ] Missing `fzf` on `PATH` exits `1` with a clear error.
