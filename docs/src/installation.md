# Installation

## Dependencies

**Required**

- Bash 4+
- [fzf](https://github.com/junegunn/fzf)
- GNU `find` (`findutils`) with `-printf` and `-maxdepth`

**Optional**

- `fd` — faster directory walks (`FZF_COMPLETE_USE_FD=auto`)
- `lscolors` — coloured names
- `bat`, `tree` — richer preview
- `tmux` + `fzf-tmux` — popup UI

Check what you have:

```bash
make check
```

## Install from source

```bash
git clone https://github.com/nkh/fzf_file_complete.git
cd fzf_file_complete
make install PREFIX=$HOME/.local
```

This installs under `$PREFIX/share/fzf-complete/` and creates
`~/.config/fzf-complete/config` if it does not exist.

## Enable in Bash

Add to `~/.bashrc`:

```bash
source $HOME/.local/share/fzf-complete/fzf-complete.bash
```

Open a new shell (or `source ~/.bashrc`). Press **Ctrl-F** on a path word.

## Uninstall

```bash
make uninstall PREFIX=$HOME/.local
# also remove config:
make uninstall PREFIX=$HOME/.local PURGE=1
```

## Documentation

```bash
make book          # build mdBook → docs/book/
make book-serve    # live preview (requires mdbook)
man docs/fzf-complete.7
```
