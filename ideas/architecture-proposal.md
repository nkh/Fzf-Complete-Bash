# Proposal: fork-on-demand service hooks for Bash

Status: design proposal. No code is written yet. Scope: the Bash implementation. The Go program in `classic-go/` is out of scope.

## Summary

Today fzf starts a new Bash process for each preview, info, binding, or transform event. Each script sources its libraries again, reads its config from the environment, does a small job, and exits. A cursor move can start two scripts at once (preview and info).

This proposal keeps the code and the config of a few hot services in memory for the length of one picker session. A small **proxy** script is still started for each event. The proxy sends one request to a session **seeder**. The seeder makes an **ephemeral server** from the service **seed**. The ephemeral server runs the service logic, writes one answer, and exits. The service code and the `FCB_*` config load one time, not one time per event.

The normal direct mode of each script stays. Tests call scripts directly, and the proxy falls back to direct mode when a service is not ready. The `source | filter | tee | fzf` pipeline does not change. No daemon lives past the session.

## Why

The current cost per event has three parts:

- Start a Bash process and parse the script.
- Source shared libraries and plugin defaults.
- Run the real work (`file`, `bat`, `head`, `ls`, `awk`, `sed`, or shell logic).

The third part is the job. The first two are overhead that repeats on every cursor move. Some current examples:

| Script                                             | Loaded on every call                                            | Used on every call                   |
| ---                                                | ---                                                             | ---                                  |
| `plugins/fs/fcb-preview`                           | nothing (hand-tuned fast path; still starts Bash)               | `file`, then `bat`/`head`/`ls`       |
| `plugins/fs/fcb-info`                              | `fcb-common.bash`, `fcb-fs-defaults.bash`, `fcb-fs-common.bash` | reads session files, prints one line |
| `plugins/rg/fcb-rg-preview`                        | `fcb-common.bash`, `fcb-rg-defaults.bash`                       | `bat` or `awk`/`sed`                 |
| `plugins/rg/fcb-rg-info`                           | `fcb-common.bash`, `fcb-rg-defaults.bash`                       | reads session files, `sed`           |
| `plugins/fs/fcb-{keys,cursor,preview-zoom,reload}` | common + defaults (+ fs-common)                                 | small state change                   |

Preview and info are started by fzf as separate processes. They parse the same config at the same time. The Go program is faster because one process starts once and reads the session state directly. The Bash side pays process start and config load on every event.

The goal is not to move work out of Bash. The goal is to load the service code and the config one time per session, and to keep the direct scripts as the fallback and the test path.

## Vocabulary

| Term                 | What it is                                                                 | How long it lives                                 |
| ---                  | ---                                                                        | ---                                               |
| **fcb core**         | `fcb-complete.bash`. Owns session, config, fzf, cleanup; starts seeder.    | One picker session                                |
| **Session**          | One run: private `$FCB_SESSION_DIR` and this run's `FCB_*` values.         | From picker open to close                         |
| **Service**          | Plugin script that runs direct or through the seeder. Example: `fcb-info`. | File on disk                                      |
| **Seeder**           | One process per session. Starts seeds on demand and routes request IDs.    | Whole session                                     |
| **Seed**             | Process per hot service. Loads code once, forks servers, reaps them.       | Until plugin switch, idle timeout, or session end |
| **Ephemeral server** | Forked from a seed. Handles one request, writes one answer, exits.         | One request                                       |
| **Proxy**            | Script fzf calls per event. Sends request, waits for reply, prints it.     | One event                                         |
| **Request**          | Event data: positional args and needed `FZF_*` values.                     | One request                                       |
| **Reply**            | One status and one output block from server to proxy.                      | One request                                       |
| **Request FIFO**     | Per-request `req.<id>`. Proxy writes; ephemeral server reads.              | One request                                       |
| **Reply FIFO**       | Per-request `rep.<id>`. Ephemeral server writes; proxy reads.              | One request                                       |
| **Seeder FIFO**      | `seeder.fifo`. Proxies write `service<TAB>id`; seeder reads.               | Whole session                                     |
| **Seed FIFO**        | `seed.<service>.fifo`. Seeder writes `id`; seed reads.                     | Seed lifetime                                     |
| **PID file**         | `seeder.pid`, `seed.<service>.pid`. Cleanup kills process groups.          | Process lifetime                                  |
| **Direct mode**      | Old behavior: run script with args and env, no seeder.                     | Fallback and tests                                |

## Where the data lives

The split is simple:

- **Seed environment: `FCB_*` config.** These values change rarely. The seeder inherits them from core, and seeds inherit them from the seeder. The service sources its defaults and libraries one time in the seed.
- **Request: positional args and selected `FZF_*` values.** These values are produced by fzf for the event. Only the proxy sees them.
- **Session files: run-time state.** Hidden, kind, source, filter sets, preview zoom, rg context, picks, bookmarks, and so on. These change during a session. The ephemeral server reads them per request. The seed must not cache them.

### `FZF_*` values and how often they change

fzf exports a set of variables to its child processes. The exact set depends on the fzf version and on the context (preview, info, transform, or binding). Current Bash services use only a small subset: `FZF_POS`, `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, `FZF_COLUMNS`, and `FZF_PREVIEW_LINES`. The info docs also name `FZF_SELECT_COUNT`.

| Group                  | Variables                                                      | When they change                                    |
| ---                    | ---                                                            | ---                                                 |
| Per cursor move or key | `FZF_POS`, `FZF_CURRENT_ITEM`, `FZF_SELECT_COUNT`, `FZF_QUERY` | Each event, query, or selection change              |
| Per cursor move or key | `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, `FZF_ACTION`, `FZF_KEY`  | Each event, query, or selection change              |
| Per cursor move or key | `FZF_IDLE_TIME`, `FZF_IDLE_TIME_MS`                            | Each event, query, or selection change              |
| On list or UI change   | `FZF_LINES`, `FZF_COLUMNS`, `FZF_DIRECTION`, `FZF_WRAP`        | Resize, list reload, or action like `change-prompt` |
| On list or UI change   | `FZF_NTH`, `FZF_WITH_NTH`, `FZF_PROMPT`, `FZF_GHOST`           | Resize, list reload, or action like `change-prompt` |
| On list or UI change   | `FZF_POINTER`, labels                                          | Resize, list reload, or action like `change-prompt` |
| Preview only           | `FZF_PREVIEW_LINES`, `FZF_PREVIEW_COLUMNS`                     | Resize, zoom, or preview window change              |
| Preview only           | `FZF_PREVIEW_TOP`, `FZF_PREVIEW_LEFT`                          | Resize, zoom, or preview window change              |
| Info only              | `FZF_INFO`                                                     | Each info call                                      |
| Click events only      | `FZF_CLICK_HEADER_*`, `FZF_CLICK_FOOTER_*`                     | Mouse click                                         |
| Optional fzf features  | `FZF_PORT`, `FZF_SOCK`, `FZF_RAW`                              | When `--listen` or raw mode is used                 |

No group is safe to freeze in a seed for a whole session. Even `FZF_PREVIEW_LINES` changes when the preview window is zoomed or the terminal is resized, and `FZF_PROMPT` changes when leader mode is active. A seed cannot change its own environment after it starts. To "set the values on the seed", the seeder would have to read the request, compare values, and restart the seed when they change. That adds parsing, seeding, and cache invalidation for very little gain: the eval cost of four small assignments is much smaller than a process start.

A seed also cannot know `FZF_*` when it starts. Seeds are children of the seeder, not of fzf. fzf exports these values only to its own children. The proxy is the only component that receives them.

So the first design keeps `FZF_*` in the request. Each converted script declares the names it reads, and the proxy sends only those. If profiling later shows that serializing and evaluating these values is a real cost, a later version can add a session-stable snapshot with a generation number. That is not part of this proposal.

### `FCB_*` values and when they change

`FCB_*` values fall into these cases:

| Case                        | Examples                                                                      | Effect on seeds                           |
| ---                         | ---                                                                           | ---                                       |
| Set per picker open         | `FCB_MODE`, `FCB_LINE`, `FCB_POINT`, `FCB_WORD`, `FCB_CWD`, `FCB_SESSION_DIR` | New session and new seeder                |
| Loaded from config/plugin   | `FCB_PLUGIN`, `FCB_PREVIEW`, `FCB_*_COMMAND`, `FCB_GIT_*`, `FCB_RG_*`, colors | Fixed; inherited by seeder and seeds      |
| Environment or CLI override | `FCB_COLOR=0`, `FCB_PLUGIN=git` before command                                | Applied before session start              |
| Plugin switch in session    | `fcb-plugins select`, cycle, or picker; config reload                         | **Stop and restart with new `FCB_*`**     |
| Height toggle               | Query saved; fzf restarts with same config                                    | Keep seeder and seeds                     |
| Runtime view toggles        | hidden, subdirs, kind, filter sets, source, zoom, picks                       | Stored in session files; read per request |
| Config edited in session    | Any edit by the user                                                          | Applies to next session                   |

The core loads the config before it starts the session (`_fcb_load_config`). It exports all `FCB_*` values before it starts fzf. If core starts the seeder after that export, the seeder and every seed already have the right environment. A plugin switch is the only in-session event that changes `FCB_*` values. On a plugin switch, core calls `_fcb_load_config` again and restarts fzf. At that point core must stop the old seeder and seeds and start a new seeder. The old seeds hold stale `FCB_*` values.

## How it works

### Start of a session

1. Core loads the config, normalizes the fzf options, and creates the session directory as it does today.
2. Core creates `$FCB_SESSION_DIR/service/`, mode 700.
3. Core starts the seeder. The seeder gets the current `FCB_*` environment. The seeder writes `seeder.pid` and opens the seeder FIFO for reading.
4. Core starts fzf as it does today. No seed starts yet.

A seed starts only when the first proxy asks for that service. This keeps a session with preview and info disabled from paying for unused seeds.

### One request

1. fzf starts the proxy (for example `fcb-info`) for an event, with the `FZF_*` environment and the expanded positional args.
2. The proxy checks if the service is available: `service/seeder.pid` exists and the seeder process is alive. If not, the proxy runs the service in direct mode. No wait.
3. The proxy makes a unique ID (its PID plus random digits) and creates two FIFOs in `service/`: `req.<id>` and `rep.<id>`.
4. The proxy writes the request to `req.<id>`. The request has the args, the service name, and the declared `FZF_*` values. It opens the FIFO read-write (`exec {fd}<>`) so the open does not block.
5. The proxy registers its script path in `service/scripts/<service>` if that file is missing. It writes one short line to `seeder.fifo`: `service<TAB>id`.
6. The seeder reads the line. It checks that the service name and ID are valid. If the service has no live seed, it starts one and waits for its ready marker. Then it writes `id` to `seed.<service>.fifo`. The seeder does not read the request and does not wait for the answer.
7. The seed reads `id`. It forks one ephemeral server. The seed goes back to reading its FIFO and reaps the ephemeral server when it ends.
8. The ephemeral server opens `req.<id>`, reads the request, validates it, sets the args and variables, and calls the service function. It captures the output, writes the reply to `rep.<id>`, and exits.
9. The proxy reads the reply from `rep.<id>` with a timeout, prints the output to stdout, removes both FIFOs, and exits.

Concurrent events never share a data pipe. Preview and info can start at the same time on the first cursor move. Each request has its own `req` and `rep` FIFO. Request order at the seeder does not matter because the answers cannot go to the wrong caller.

### Why two FIFOs

A request and a reply go in opposite directions. A FIFO has one direction. The pair is the simple Bash-native channel:

- `req.<id>`: proxy to ephemeral server.
- `rep.<id>`: ephemeral server to proxy.

The shared FIFOs carry only short IDs. A long path or a query with a newline cannot mix with another writer's bytes in a shared FIFO. On POSIX systems, writes below `PIPE_BUF` are atomic. That limit is 512 bytes on some systems. Path strings can be longer. That is why the full request does not go through `seeder.fifo` or `seed.<service>.fifo`.

Opening a FIFO read-write with `exec {fd}<>` avoids the blocking open. Linux and macOS allow this; POSIX leaves it undefined. If the open fails, the proxy uses direct mode. The request and reply are framed so a reader never needs EOF:

- Request: first line `FCB1`, then `arg <quoted value>` lines, then `var <NAME> <quoted value>` lines, then `end`.
- Reply: one header line `FCB1<TAB>status<TAB>byte_count`, then exactly `byte_count` bytes of output.

Every value in the request is quoted with `printf %q`. The parser validates the magic, the field kind, the argument count, and the variable name before it uses `eval`. Variable names are limited to a fixed list of declared `FZF_*` names. Request FIFO opens and reads have a timeout. A malformed or late request is dropped.

### Replies, timeouts, and fallback

The proxy waits for the reply with `read -t`. The timeout must cover the handler work (for example a large preview). If no reply arrives in time, or if any setup step fails, the proxy removes its FIFOs and runs the service in direct mode with the original args and environment. fzf still gets an answer.

A slow handler can cause one duplicate run after the timeout. Pick the timeout so this is rare. Use a small budget for "no server" checks and a normal handler budget (seconds, not milliseconds) for the reply wait.

If fzf cancels the proxy (fast cursor movement), the proxy may die before it reads the reply. The ephemeral server must not block on a missing reader. It opens both FIFOs read-write too, so a write succeeds and is discarded when the proxy is gone. The FIFOs stay in the session directory until core removes the session directory.

### Seeds and the seeder must not be killed by fzf

fzf starts each preview or transform command in its own process group and kills that group when it cancels the command. The proxy is in that group. The seeder and seeds must not be. They are children of core and of the seeder, not children of fzf, so they are not in the proxy group.

To make this explicit, start the seeder with `setsid` when that command exists. On systems without `setsid`, start it through a small non-interactive shell that sets `set -m` for the start; a background job then gets its own process group. Seeds are forked from the seeder and stay in the seeder's process group. An ephemeral server is forked from a seed and stays in the seed's group. Cleanup can then kill the whole group with `kill -- -PID`.

### Reaping

The seed forks one ephemeral server per request. Each ephemeral server exits after one answer. The seed must reap them, or they become zombies. Use `wait -n` in a `CHLD` trap and retry the FIFO read when a signal interrupts it. The seeder does the same for seeds that exit (idle timeout or crash). A seed also has a read timeout (for example 300 seconds). An idle seed exits, and the seeder removes its files. This limits leftovers when a shell is killed without cleanup.

### Plugin switch, height toggle, and end of session

- **Height toggle:** fzf stops and restarts with the same plugin and the same config. The session directory and seeder stay. Seeds stay.
- **Plugin switch:** core reads the plugin file, calls `_fcb_load_config`, and restarts fzf. Core stops the seeder and all seed groups, removes `service/`, then starts a new seeder after the new config load. Old seeds must not answer with old `FCB_*` values.
- **Normal end:** before core removes the session directory, it calls the service stop function. That function kills the seeder and each seed process group from the PID files, waits briefly, then sends `KILL` if needed. Then core removes the session directory as today.
- **Abnormal end:** core installs cleanup handlers for `EXIT`, `INT`, `TERM`, and `HUP` while a session is active. The handlers kill the seeder and seed groups, remove the service directory, and then run any previous user trap. At the normal end of a session, core restores all previous traps and shell state. The picker must not change the traps of the user's interactive shell after it returns.

An EXIT trap alone is not enough for the normal path. In an interactive shell, the EXIT trap runs when the shell exits, not when `_fcb_run_session` returns. Normal cleanup is a direct call; traps cover signals and sudden shell exit.

## Where the code lives

| Path                                               | Change                                                                                      |
| ---                                                | ---                                                                                         |
| `scripts/lib/fcb-service.bash`                     | New library: protocol, proxy, seeder, seed, handler, cleanup, locking.                      |
| `scripts/fcb-service-seeder`                       | New executable. Sources library and runs `fcb_service_seeder_main`.                         |
| `fcb-complete.bash`                                | Small wiring only: source lib, dir, start/stop, traps. Core stays under 400 lines (`t/08`). |
| `plugins/fs/fcb-preview`                           | Dual mode. Needs no `FZF_*` values.                                                         |
| `plugins/fs/fcb-info`                              | Dual mode. Needs `FZF_POS`, `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, `FZF_COLUMNS`.            |
| `plugins/rg/fcb-rg-preview`                        | Dual mode. Needs `FZF_PREVIEW_LINES`.                                                       |
| `plugins/rg/fcb-rg-info`                           | Dual mode. Needs `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, `FZF_POS`.                           |
| `plugins/fs/fcb-{keys,cursor,preview-zoom,reload}` | Phase 2: transform helpers that run on query change, load, or key.                          |
| `plugins/*/fcb-*-bindings`                         | Stay direct. They run once when fzf starts.                                                 |
| `Makefile`                                         | Add library to `_check_files` and `install`; add executable seeder to both and `uninstall`. |
| `t/`                                               | Add focused protocol and lifecycle tests. Keep direct-mode tests unchanged.                 |
| Docs (`docs/src/`, plugin READMEs)                 | Brief note on service mode, fallback, and direct-mode helper contract.                      |

Converted scripts keep their direct entry and functions. A typical shape:

```bash
#!/usr/bin/env bash
set -u
source "$lib/fcb-service.bash"

fcb_service_needs FZF_POS FZF_MATCH_COUNT FZF_TOTAL_COUNT FZF_COLUMNS

fcb_info_main() {
    # Existing body. It reads "$@" and the FZF_* variables as before.
    ...
}

fcb_service_dispatch fcb-info fcb_info_main "$@"
```

`fcb_service_dispatch` chooses the path:

- Called as `script --fcb-seed`: start the seed loop for this service and handler. The seed sources this file once, so the function is already in memory.
- Otherwise, if a live seeder exists: run the proxy path. If the proxy cannot get a reply, call `fcb_info_main "$@"` directly.
- Otherwise: call `fcb_info_main "$@"` directly (tests, standalone use).

Handlers can keep their `exit` calls and `exec` calls. In service mode the ephemeral server captures output from a command substitution, so `exit` and `exec` affect only that subshell. The seed itself does not run the handler.

## Library outline: `scripts/lib/fcb-service.bash`

The library has four roles: proxy, seeder, seed, and ephemeral server. Shared code lives in one file so all roles agree on names and formats.

### Runtime directory layout

```text
$FCB_SESSION_DIR/service/
  seeder.fifo
  seeder.pid
  seeder.log
  scripts/<service>          # path of the service script, written by proxy
  seed.<service>.fifo
  seed.<service>.pid
  seed.<service>.ready
  seed.<service>.lock/       # mkdir lock
  req.<id>
  rep.<id>
```

Service names match `^[a-z0-9][a-z0-9-]*$`. IDs match `^[0-9]+\.[0-9]+$` or a similar strict pattern. Paths are built from validated names only.

### Functions

| Function                                        | Role             | Responsibility                                                                   |
| ---                                             | ---              | ---                                                                              |
| `fcb_service_needs VAR...`                      | Service script   | Record `FZF_*` names this service reads. Call before dispatch.                   |
| `fcb_service_dispatch SERVICE HANDLER "$@"`     | Service script   | Choose seed, proxy, or direct path. Start seed loop for `--fcb-seed`.            |
| `fcb_service_available`                         | Proxy            | Return 0 if session dir, seeder PID file, and live seeder exist.                 |
| `fcb_service_new_id`                            | Proxy            | Print a unique ID for one request.                                               |
| `fcb_service_write_request ID SERVICE "$@"`     | Proxy            | Write framed request to `req.<id>`.                                              |
| `fcb_service_register SERVICE SCRIPT`           | Proxy            | Save script path for seeder once per service; atomic rename.                     |
| `fcb_service_notify SERVICE ID`                 | Proxy            | Write one `service<TAB>id` line to `seeder.fifo`.                                |
| `fcb_service_wait_reply ID TIMEOUT`             | Proxy            | Open `rep.<id>` read-write, read header with timeout, stream bytes.              |
| `fcb_service_proxy SERVICE HANDLER "$@"`        | Proxy            | Run proxy flow. Return 0 on answer, non-zero on fallback. Remove FIFOs.          |
| `fcb_service_seeder_main`                       | Seeder           | Open `seeder.fifo`, route `service<TAB>id`, ensure seeds, reap dead seeds.       |
| `fcb_service_seeder_read_loop`                  | Seeder           | Read with retry when a trap interrupts `read`.                                   |
| `fcb_service_ensure_seed SERVICE`               | Seeder           | Use PID/ready files, `mkdir` lock, start seed group, wait ready, clean stale.    |
| `fcb_service_seed_main SERVICE HANDLER`         | Seed             | Write FIFO/PID/ready; set traps; read ID, fork server, reap; exit idle.          |
| `fcb_service_handle_request SERVICE HANDLER ID` | Ephemeral server | Open `req.<id>`, validate request, set args/vars, capture output, write reply.   |
| `fcb_service_parse_request FILE`                | Ephemeral server | Read `FCB1`, `arg`, `var`, `end`; validate names/counts; quote before `eval`.    |
| `fcb_service_encode_reply STATUS OUTPUT`        | Ephemeral server | Write header and exact output bytes; handle trailing newlines and length.        |
| `fcb_service_stop`                              | Core             | Kill seed and seeder groups from PID files (TERM, then KILL); remove `service/`. |
| `fcb_service_{install,restore}_traps`           | Core             | Save/restore exact `EXIT`, `INT`, `TERM`, `HUP` traps with `trap -p`.            |
| `fcb_service_start`                             | Core             | Create `service/`, start seeder group with log, install traps.                   |

### Seeder read loop (outline)

```text
open seeder.fifo read-write
loop:
  read one line with retry on signal interrupt
  split service and id on TAB
  validate service name and id
  if ensure_seed fails: continue (proxy will time out and fall back)
  write id + newline to seed.<service>.fifo
  reap any dead seed children
```

The seeder never reads `req.<id>` and never waits for a handler. It only routes IDs and manages seed lifetimes.

### Seed loop (outline)

```text
validate service and handler
mkdir service dir if needed
mkfifo seed.<service>.fifo  (remove stale one first)
write PID to seed.<service>.pid
write ready marker
trap CHLD to reap; trap INT TERM HUP to clean own files and exit
loop:
  read id with idle timeout
  on timeout: break
  if id line is malformed: continue
  fork child (ephemeral server) in the seed's process group:
      fcb_service_handle_request SERVICE HANDLER ID
      exit
  continue reading
cleanup: remove FIFO, PID, and ready files
```

### Ephemeral server (outline)

```text
open req.<id> read-write with timeout
parse and validate request
set args array and declared FZF_* variables
status=0
out=$(HANDLER "${args[@]}"; printf x) || status=$?
out=${out%x}
open rep.<id> read-write
write header: FCB1<TAB>status<TAB>byte_length
write exact output bytes
exit status
```

### Proxy fallback rules

- No seeder file, dead seeder PID, or unsupported read-write FIFO: run the handler directly at once.
- Seeder alive but no reply within the timeout: remove FIFOs, run the handler directly.
- Malformed reply header: remove FIFOs, run the handler directly.
- Any failure inside the proxy must still print exactly one result to stdout.

## Guarantees and limits

- Answers cannot go to the wrong proxy: each request has a unique reply FIFO.
- A slow or dead service cannot block the seeder: the seeder only forwards IDs.
- fzf canceling a proxy cannot kill a seed: seeds are in the seeder's process group, not the proxy's.
- No zombies: seed reaps ephemeral servers; seeder reaps seeds.
- No leftover processes after a normal session or a handled signal: cleanup kills process groups from PID files.
- No service dependency for tests: direct mode uses the same handler function.
- No change to the source/filter pipeline and no new files in that stream.
- Limits: Bash cannot store NUL bytes in variables. Preview output must not contain NUL; the current text and binary preview paths already avoid it. Request and reply parsing are pure Bash; large preview output is held in memory for one reply.
- Non-goals: no Unix sockets, no helper daemon, no `inotify`, no persistent cache across sessions, no Go changes, no new user config options in the first version.

## Rollout and measurement

1. Build the library and seeder, and add core start/stop and cleanup. Prove direct mode tests still pass unchanged.
2. Convert `fcb-preview` and `fcb-info` first. Measure cursor-move time (p50 and p95) against the current helpers with the same directory and terminal. Confirm that no seed starts when a service does not run.
3. Convert `fcb-rg-preview` and `fcb-rg-info`. Measure the same way.
4. Convert hot transform helpers (`fcb-keys`, `fcb-cursor`, `fcb-preview-zoom`, `fcb-reload`) only if measurement shows a gain.
5. Add tests for: direct fallback, one request, concurrent preview and info, plugin switch, height toggle, cleanup after SIGTERM, idle seed exit, and malformed requests.

## Related proposals

The old version of this document also proposed a settings catalog and one error format. Those ideas are independent of the service hooks:

- **One settings source:** a machine-readable catalog for defaults, key bindings, and help text; generate Bash defaults, Go defaults, docs, and `BINDINGS.md` from it; make `make check-docs` fail on stale output.
- **Standard errors:** one helper for `program: message`, lowercase message, exit code 2 for usage errors and 1 for runtime or config errors.
- **Fast pipeline:** keep `source | filter | tee | fzf` as one stream. The service work is only for per-event hooks, not for the source or filter.
