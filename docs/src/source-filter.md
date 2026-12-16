# Custom sources & filters

## Filter

```bash
export FZF_COMPLETE_FILTER='grep -vE "(^|/)(node_modules|\\.git|dist|build)(/|$)"'
```

- Input: full paths, one per line  
- Output: paths to **keep**

## Exclude sets and .gitignore (friendly exclusions)

Before the user filter runs, two friendlier exclusion layers apply to the
record stream (see [Environment variables](variables.md)):

- **Named filter sets** — `FZF_COMPLETE_FILTER_SET_<name>` stanzas of
  comma-separated globs, enabled via `FZF_COMPLETE_FILTER_SETS_ACTIVE` and
  cycled in-session with **alt-e**. A pattern with no slash hides the entry
  and its whole tree.
- **Native .gitignore** — on by default (`FZF_COMPLETE_GITIGNORE=1`),
  honored even outside git: the one exclusion vocabulary nearly everyone
  already maintains. Negations honored, deeper files win.
- `FZF_COMPLETE_EXCLUDE` is the one-off, space-separated degenerate form.

Pipeline order: **discovery → gitignore → exclude sets → user filter → sort
→ display**.

## Source

```bash
export FZF_COMPLETE_SOURCE="bash /path/to/examples/git-source.bash"
```

Record format (tab-separated):

```text
1700000000	4096	d	/home/user/proj
1700000001	120	f	/home/user/proj/README.md
```

Example ideas:

- Git-tracked files only  
- Recent files from `locate` / a DB  
- Project-specific file lists  

See `examples/git-source.bash` in the repository.
