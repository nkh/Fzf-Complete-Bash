# Terminal video storyboard

Target length: about 90 seconds. Format: 16:9 terminal recording with short captions. The terminal uses a clean prompt and a repository directory with several files, nested directories, and a few git changes.

| Scene         | Time | Action                                                    | Caption                                  |
| ---           | ---  | ---                                                       | ---                                      |
| Title         | 0:00 | Show `fzf-complete` at the prompt                         | Fast Bash completion with fzf            |
| Install       | 0:04 | `git clone ...`, `make install PREFIX=$HOME/.local`       | Install core, plugins, presets, docs     |
| Load          | 0:18 | Add `source` line to `~/.bashrc`                          | Load the core from your profile          |
| Basic picker  | 0:24 | Open picker, type prefix, `Alt-Z`, `Alt-V`                | Prefix search, size and preview          |
| Preview zoom  | 0:36 | Preview a directory, press `Alt-Z` twice                  | ls preview; Alt-Z zooms to 85%           |
| Navigation    | 0:44 | Press `Right`, `Left`; mark with `Tab`, `Enter`           | Navigate and insert marked paths         |
| Config        | 0:52 | `fcb-ctl preset size-and-dirs`, edit config               | Presets and config edits apply next time |
| Bookmarks     | 0:58 | `fcb-ctl bookmarks list`, `edit`, `fcb-ctl bookmarks add` | Named bookmarks and bookmark mode        |
| Plugins       | 1:04 | `fcb-ctl plugin`: git, fd, rg                             | Switch git, fd and rg plugins            |
| Accessibility | 1:18 | Run with `NO_COLOR=1 FCB_ASCII=1`                         | Plain colors, ASCII, colorless previews  |
| Close         | 1:26 | Run `fcb-ctl mdbook` or `man fzf-complete`                | Full docs in book and man pages          |

## Shot notes

- Title (0:00–0:04). Slow type `echo "fzf-complete"` and hold.
- Install (0:04–0:18). Show the clone command and `make install`. Highlight the printed `source` line. Keep the terminal output short.
- Load (0:18–0:24). Show the `~/.bashrc` edit and `source ~/.bashrc`.
- Basic picker (0:24–0:36). Open the picker at 50% height with directories first. Type a prefix, move with arrows, toggle size with `Alt-Z`, and show a text preview with `Alt-V`. Pause so the info line is readable.
- Preview zoom (0:36–0:44). Move to a directory: the default preview uses `ls -A -t -1 --color=always`. Press `Alt-Z` to zoom to 85% and press it again to return.
- Navigation (0:44–0:52). Press `Right` to enter a directory, `Left` to return. Mark two files with `Tab` and press `Enter`; show quoted inserted paths.
- Config (0:52–1:04). Run `fcb-ctl preset size-and-dirs`, then `fcb-ctl set FCB_SHOW_HIDDEN 0`, then `fcb-ctl config`. Edit `FCB_PREVIEW_DIR='tree -L 2 -a -- {}'`, save, and open the picker again.
- Bookmarks (0:58–1:04). Show `fcb-ctl bookmarks list` and `fcb-ctl bookmarks edit`. Add a named entry `name  : directory`, then open the picker, press `Alt-'` for bookmark mode, and jump to it. Mention `Alt-M` add and `Alt-R` remove.
- Plugins (1:04–1:18). Show `fcb ~/work ~/notes` and `fcb work:` for multiple roots. Run `fcb-ctl plugin git` and show tracked files. Set `FCB_GIT_SHOW_STATUS=1` to show status letters and colours, and use the `Alt-U` untracked toggle. Run `fcb-ctl plugin fd` and show an alphabetical list. Run `fcb-ctl plugin rg`, press `Alt-/`, search a word, and pick a match. Mention in-session switching with `FCB_PLUGINS` and `Alt-Shift-P`.
- Accessibility (1:18–1:26). Run with `NO_COLOR=1 FCB_ASCII=1` or set these in the config. Show plain text, `...` truncation, and colorless previews.
- Close (1:26–1:32). Run `fcb-ctl mdbook` or `man fzf-complete`, then show the final logo line.

## Production notes

- Keep the terminal font large enough to read status columns and the info line.
- Use short lower-third captions; do not cover the fzf preview pane.
- Cut between plugins quickly, but keep each plugin name visible in the `fcb-ctl` command and in the status line.

## History

fcb
fcb
fcb # fcb-ctl controls the behavior of fcb
# fcb can be used as a utility or bound and used as bash widget
# the widget completes file and directory names, you can write the start of a name to be completed
# <ctl-f> starts the widget, you can customize the binding
# cd classic-go ; make install
# To install the Go code widget
# That installs the Bash coded widget
# PREFIX=~/.local make uninstall PURGE=1 ; PREFIX=/home/nadim/.local make install ; source fcb-complete.bash
# remove installation, install anew, source the widget.
# clone the repo: git clone https://github.com/nkh/Fzf-Complete-Bash
# fcb does the same work as the excellent Fzf's <ctl-t> bash binding ... with more functionality.

## Short examples

ls + fzf search + multiple selection
ls fc
size column
zoom
no preview

navigation
history
bookmarks
modes

