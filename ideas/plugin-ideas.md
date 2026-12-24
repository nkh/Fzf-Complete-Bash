# Plugin ideas

This document is kept in `docs/` outside the mdBook. The bundled plugins are documented in `docs/src/plugins.md`; see `src/rg-plugin.md` for the implemented rg plugin.

A plugin lives in a directory such as `scripts/<name>/`. It has one entry file named `fcb-<name>.conf`. That file is the only file the core config template sources. It sets the `FCB_*` hooks for the core and sources the rest of the plugin files, such as defaults and helpers.

Helpers are standalone scripts. They print or consume records and do not source the core. A record has three tab-separated fields: display, return, and user data. The core shows field 1, returns field 2, and passes field 2 to `FCB_RESULT`.

Plugins can use any subset of the six hooks: `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_BINDINGS`, `FCB_PREVIEW_COMMAND`, and `FCB_INFO_COMMAND`. Empty means disabled.

The plugins below are ideas, not bundled plugins. Each one can reuse the default filter, result, preview, and info helpers when its records match the default filesystem format.

## Files and projects

### `plugins/projects/`

- **Description:** Find project roots by marker files such as `package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, and `Makefile`.
- **Records/source:** One record per project root. Field 1 shows the project name and kind, field 2 is the absolute directory, and field 3 holds `mtime size kind`.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_INFO_COMMAND`, `FCB_BINDINGS`.
- **Notes:** A helper scans parent directories or a configured project folder list. A binding can jump to the project root.

### `plugins/recent/`

- **Description:** Pick files you changed recently, like a session-local recent-files list.
- **Records/source:** Files sorted by modification time from a configurable directory or the current directory, with a max age and max count.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_INFO_COMMAND`.
- **Notes:** Use a helper with `find` or `fd` sorted by mtime. Add a binding to clear the recent list.

### `plugins/archives/`

- **Description:** Browse files inside a `.zip`, `.tar`, `.tar.gz`, or `.7z` archive.
- **Records/source:** Archive entries with the entry name in field 1, the archive path plus entry name in field 2, and the archive path in field 3.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_INFO_COMMAND`, `FCB_BINDINGS`.
- **Notes:** A preview helper extracts the selected entry to a session temporary file and prints it. The result helper prints `archive:entry` or extracts to a chosen directory.

### `plugins/fd/` (implemented)

- **Description:** Use `fd` for faster filesystem traversal.
- **Status:** Implemented as the bundled fd plugin; see `src/fd-plugin.md`.
- **Notes:** Sorts alphabetically with directories first by default.

### `plugins/trash/`

- **Description:** Browse files in the XDG trash and restore or delete them.
- **Records/source:** Entries from `${XDG_DATA_HOME:-~/.local/share}/Trash/info/*.trashinfo`, with the original path in field 1, the trashed file path in field 2, and the deletion date in field 3.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** Bindings restore the file to its original path or empty the trash. A preview helper reads the trashed file.

## Git and version control

### `plugins/git-log/`

- **Description:** Pick commits from the current repository for `git show`, `git checkout`, `git cherry-pick`, or `git revert`.
- **Records/source:** One record per commit. Field 1 shows the short hash, date, and subject; field 2 is the full hash; field 3 holds the subject for search.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs `git show --stat` and a colored diff. Bindings can refresh the log or filter by author.

### `plugins/git-branches/`

- **Description:** Pick local or remote branches for checkout, merge, rebase, or delete.
- **Records/source:** Branch names from `git for-each-ref`. Field 1 shows the branch name and upstream state, field 2 is the branch name, and field 3 holds the commit subject and date.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`, `FCB_RESULT`.
- **Notes:** Bindings toggle local and remote branches, or delete the focused branch after a confirmation. A binding can copy the branch name without inserting it.

### `plugins/git-stash/`

- **Description:** Pick a git stash entry to apply, pop, show, or drop.
- **Records/source:** One record per stash from `git stash list`. Field 1 shows the stash index and message, field 2 is the stash reference, and field 3 is the message.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`.
- **Notes:** Preview runs `git stash show -p`. Bindings apply, pop, or drop the focused stash.

### `plugins/git-tags/`

- **Description:** Pick tags for checkout, compare, or release commands.
- **Records/source:** Tags sorted by version. Field 1 shows the tag name and date, field 2 is the tag name, and field 3 holds the tag message.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`.
- **Notes:** Preview shows `git show <tag>` or `git log <last..tag>`. Useful before `git diff` or `git log`.

### `plugins/jj/`

- **Description:** Browse Jujutsu changes, bookmarks, and operations.
- **Records/source:** Changes with change ID, description, and author. Field 1 shows the short change ID and description, field 2 is the change ID, and field 3 is the raw summary line.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Bindings run `jj edit`, `jj new`, `jj squash`, or show the diff in preview. Config options choose which Jujutsu object type to list.

## Processes and system

### `plugins/processes/`

- **Description:** Pick a running process to inspect, signal, or kill.
- **Records/source:** Processes from `ps -eo pid,ppid,user,pcpu,pmem,etime,args`. Field 1 shows PID, CPU, memory, and command; field 2 is the PID; field 3 holds the full command line.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`, `FCB_RESULT`.
- **Notes:** Preview shows `/proc/<pid>` details, open files, and the command line. Bindings send `SIGTERM`, `SIGKILL`, or `SIGSTOP`, or open `strace`/`lsof` output.

### `plugins/ports/`

- **Description:** Pick a listening TCP or UDP socket to find its process or kill it.
- **Records/source:** Sockets from `ss -tulpn` or `lsof -i`. Field 1 shows the port, address, process, and command; field 2 is the port number; field 3 holds the process ID and command.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`.
- **Notes:** A binding runs `lsof -i :<port>` and offers to kill the owner. Another binding copies the port.

### `plugins/systemd/`

- **Description:** Pick systemd units to start, stop, restart, or show logs for.
- **Records/source:** Units from `systemctl list-unit-files` or `systemctl list-units`. Field 1 shows active state and unit name, field 2 is the unit name, and field 3 holds the unit description.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs `systemctl status --no-pager` and the last journal lines. Bindings start, stop, restart, enable, or open `journalctl -fu`.

### `plugins/disks/`

- **Description:** Pick block devices, partitions, or mount points.
- **Records/source:** Entries from `lsblk -P` or `findmnt`. Field 1 shows the device, size, filesystem, and mount point; field 2 is the mount point or device path; field 3 holds the UUID and label.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs `lsblk` details and `df -h` for the device. Bindings mount, unmount, or show `blkid` output.

### `plugins/network/`

- **Description:** Pick network interfaces, Wi-Fi networks, or VPN connections.
- **Records/source:** Interfaces from `ip -j link` and Wi-Fi or VPN entries from `nmcli`. Field 1 shows the connection state and name, field 2 is the interface or connection name, and field 3 holds addresses and signal strength.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`.
- **Notes:** Bindings connect or disconnect a NetworkManager connection and toggle Wi-Fi. Config options choose the default source type.

## Packages, builds, and containers

### `plugins/packages/`

- **Description:** Search installed or available packages for several package managers.
- **Records/source:** Package entries from `apt`, `dnf`, `pacman`, `apk`, or `brew`, depending on what is installed. Field 1 shows the package name and installed version, field 2 is the package name, and field 3 holds the repository and description.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs `pkg show` or `pkg info`. Bindings open install, remove, or `pkg files` commands. A helper caches the package index per session.

### `plugins/make-targets/`

- **Description:** Pick targets from a `Makefile` and insert the target name.
- **Records/source:** Parsed targets from the nearest `Makefile`. Field 1 shows the target and its first `##` comment; field 2 is the target name; field 3 holds the line number.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`.
- **Notes:** Preview prints the target rule block. A helper parses includes or delegates to `make` with a dry run. A binding toggles showing internal targets that start with a dot.

### `plugins/package-scripts/`

- **Description:** Pick scripts from `package.json`, `justfile`, `pyproject.toml`, or `composer.json`.
- **Records/source:** Named task scripts in the nearest project file. Field 1 shows the runner and script name, field 2 is the command to insert, and field 3 holds the script body.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** A config option selects runners such as `npm`, `pnpm`, `just`, `poetry`, or `uv`. Preview prints the script body.

### `plugins/containers/`

- **Description:** Pick Docker or Podman images, containers, volumes, or networks.
- **Records/source:** Objects from `docker` or `podman` as chosen by config. Field 1 shows the object name, state, and image; field 2 is the object ID or name; field 3 holds labels and ports.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs inspect and recent logs. Bindings start, stop, remove, or exec into the selected container. A binding switches between object types.

### `plugins/kubernetes/`

- **Description:** Pick Kubernetes resources, contexts, or namespaces.
- **Records/source:** Objects from `kubectl get` with configurable resource type. Field 1 shows the namespace, name, and status; field 2 is the resource name; field 3 holds the context and namespace.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs `kubectl describe` and recent logs for pods. Bindings delete, port-forward, exec, or switch context and namespace. A helper caches context data per session.

## Docs, notes, and data

### `plugins/manpages/`

- **Description:** Pick a installed manual page and insert its name or open it.
- **Records/source:** Manual page names and sections from `man -k` or `apropos`, or a cached index. Field 1 shows the name and section, field 2 is the page name, and field 3 holds the short description.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`.
- **Notes:** Preview runs `man` with color disabled and a fixed width. A result helper inserts `man <page>` or only the page name.

### `plugins/notes/`

- **Description:** Search a local Markdown or text notes directory and insert links or paths.
- **Records/source:** Note files under configurable roots. Field 1 shows the title from the first heading and the relative path, field 2 is the absolute path, and field 3 holds tags and modification time.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** A helper extracts titles and tags. A binding adds a note or jumps to a tag folder. Config options set the note roots and link style.

### `plugins/snippets/`

- **Description:** Pick reusable command snippets from a folder of small files or a YAML/TOML snippet library.
- **Records/source:** Snippet names and descriptions. Field 1 shows the snippet name and first line; field 2 is the snippet body or a snippet ID; field 3 holds tags.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** The result helper prints the snippet text for the command line. Bindings add or edit a snippet. A helper can copy a snippet to the clipboard without inserting it.

### `plugins/rg-matches/`

- **Description:** Search file contents with `rg` and jump to the matching file or line in the picker.
- **Records/source:** Matching lines from `rg --json` or `rg --null`. Field 1 shows the path, line number, and highlighted match; field 2 is the absolute path; field 3 holds the line number and column.
- **Hooks:** `FCB_BINDINGS`, `FCB_PREVIEW_COMMAND`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** This is implemented by the bundled rg plugin; see [rg plugin](src/rg-plugin.md). A binding opens a nested `rg` picker, saves the selected path, sets the filesystem plugin root to its directory, reloads, and places the cursor on the file. Preview shows the matching line.

### `plugins/sqlite/`

- **Description:** Browse tables and rows in a SQLite database and insert table, column, or row identifiers.
- **Records/source:** Tables, views, columns, or rows from `sqlite3` depending on the current level. Field 1 shows the object name and type, field 2 is the SQL-safe object name, and field 3 holds the schema or row preview.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** Bindings drill into tables and columns and go back. A helper runs read-only queries and prints errors on stderr. Config options set the database path and row limit.

## Cloud and shell

### `plugins/ssh/`

- **Description:** Pick SSH hosts from `~/.ssh/config` and `known_hosts` and insert `user@host` or a host alias.
- **Records/source:** Host aliases with hostname, user, port, and identity file. Field 1 shows the alias and hostname, field 2 is the host alias, and field 3 holds user and port.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** Preview prints the matching `Host` block. A binding copies `ssh <host>` or opens a new terminal with `ssh`. A helper parses `Include` files in the SSH config.

### `plugins/aws/`

- **Description:** Pick AWS profiles, regions, S3 buckets, or EC2 instances for the AWS CLI.
- **Records/source:** Objects from the local AWS config or `aws` CLI calls. Field 1 shows the profile, region, bucket, or instance name; field 2 is the value to insert; field 3 holds account, state, or tags.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_RESULT`, `FCB_INFO_COMMAND`.
- **Notes:** A config option selects the object type. Preview shows detailed JSON from `aws ... describe` or `ls`. Bindings switch profiles or refresh the cache. A helper caches results per session to avoid slow API calls.

### `plugins/history/`

- **Description:** Search interactive shell history and insert a previous command or part of it.
- **Records/source:** Commands from `history`, a Bash history file, or a shared history database. Field 1 shows the command; field 2 is the command text; field 3 holds the timestamp and working directory when available.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** A binding limits results to the current directory. Preview shows the full command and metadata. A helper can deduplicate repeated commands.

### `plugins/dirs/`

- **Description:** Pick frequently or recently used directories from zoxide, `CDPATH`, or a local frecency file.
- **Records/source:** Directories ranked by frecency. Field 1 shows the shortened path and score, field 2 is the absolute path, and field 3 holds the score and last visit time.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** Preview lists the directory contents. A helper reads `zoxide query --list` or updates a local file. Bindings open a shell in the directory or descend into it.

### `plugins/commands/`

- **Description:** Pick an executable from `PATH` and insert its name or `command --help` preview.
- **Records/source:** Executable names from directories in `PATH`. Field 1 shows the command name and its directory, field 2 is the command name, and field 3 holds the absolute path.
- **Hooks:** `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_PREVIEW_COMMAND`, `FCB_BINDINGS`, `FCB_INFO_COMMAND`.
- **Notes:** Preview runs `command --help` with a timeout and falls back to the man page or file type. Bindings insert the command, its absolute path, or `man <command>`. A helper caches the `PATH` scan per session.
