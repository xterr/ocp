# Commands

| Command | Description |
| --- | --- |
| [`create`](#create) | Create a self-contained profile |
| [`list`](#list) | List profiles with their service state; mark the default and the one active here |
| [`current`](#current) | Print the profile active in this directory |
| [`resolve`](#resolve) | Show the resolved profile, its source, paths, service, and binary |
| [`use`](#use) | Set the global default profile |
| [`rename`](#rename) | Rename a profile (repoints the default if needed) |
| [`launch`](#launch) | Run OpenCode under a profile, starting its background service first |
| [`service`](#service) | Start, stop, restart, or check a profile's background service |
| [`port`](#port) | Show or change a profile's service port |
| [`bin`](#bin) | Show or set the OpenCode V2 executable |
| [`pin`](#pin) | Write a `.ocprofile` |
| [`edit`](#edit) | Open a profile's config, manifest, env, or data |
| [`path`](#path) | Print a profile's directories and port |
| [`remove`](#remove) | Remove a profile |
| [`init-shell`](#init-shell) | Print shell integration to `eval` |
| [`self-update`](#self-update) | Update `ocp` to the latest release (or a specific version) |

Run `ocp <command> --help` for the full flag list of any command.

## create

```sh
ocp create <name> [flags]
```

| Flag | Description |
| --- | --- |
| `--from <dir>` | Seed `config/` by copying an existing OpenCode config directory (its `service.json` is skipped) |
| `--seed-auth` | Copy the credentials of your current, unprofiled OpenCode setup into the profile |
| `--env-file <file>` | Seed the profile's `env` file from a dotenv file |
| `--wrapper <cmd>` | Command prefix to wrap OpenCode (supports `{profile_dir}`) |
| `--description <text>` | Stored in the manifest, shown in `ocp list` |
| `--port <port>` | Port for the profile's background service (default: a free one in 27300–27799) |
| `--force`, `-f` | Overwrite if the profile already exists |

## list

```sh
ocp list
```

Lists profiles with their service state and port. `->` marks the profile active in the current directory; the `default ->` footer shows the global default.

## current

```sh
ocp current
```

Prints the name of the profile that applies in the current directory, or `(none)`.

## resolve

```sh
ocp resolve [dir]
```

Shows the resolved profile, the source of the decision (`flag`, `env:OCP_PROFILE`, `.ocprofile`, `active-default`, `none`), its `config`/`data`/`state` paths, its service, whether a shell environment snapshot is in effect, and the OpenCode binary. `--quiet` prints only the name (used by the shell hook).

## use

```sh
ocp use <name>
```

Sets the global default profile (written to `~/.config/ocp/ocp.json`).

## rename

```sh
ocp rename <old> <new>
```

Stops the profile's background service, then renames the profile directory. If the global default
pointed at `<old>`, it is repointed to `<new>`. Fails if `<new>` already exists. Pinned `.ocprofile`
files that reference `<old>` are **not** rewritten — re-pin them with `ocp pin <new>`.

## launch

```sh
ocp launch [-p <name>] [--print] -- <opencode args>
```

Resolves a profile and runs OpenCode with the isolated environment. Everything after `--` is passed
straight through. If the profile's background service isn't running, it is started first with
`ocp service start` (restarted instead when it runs a different OpenCode version), and the client
starts once the service answers. The client keeps the current folder's environment. See
[Background services](/guide/services#starting-the-service).

`ocp launch -- service start` and `ocp launch -- service restart` behave like
[`ocp service`](#service).

Commands that manage the service or don't need it (`service …`, `debug …`, `serve`, `upgrade`,
`uninstall`, `--help`, `--version`, `--standalone`, `--server`) run without starting it.

`--print` shows the binary, the environment, the service state, and the commands without running them.

## service

```sh
ocp service <start|stop|restart|status> [-p <name>]
```

Manages a profile's background service; without `-p` it uses the profile active in the current
directory. `start` and `restart` run from your home directory with the environment snapshot your
shell took at startup (see [`init-shell`](#init-shell)) minus terminal/session variables, then load the
profile's `env` file and run inside its `WRAPPER` — so the service gets the same environment whichever
folder you run them from. Without a snapshot they use the current environment and say so. See
[Per-folder environments](/guide/services#per-folder-environments). `status` prints the service URL,
or `stopped`.

Restart after changing a profile's `env` file or `WRAPPER`: the running service keeps the environment
it started with. A restart disconnects every TUI attached to that service.

## port

```sh
ocp port <name> [port|auto]
```

Without a port, prints the profile's service port. With a number, sets it; with `auto`, picks a free
one from 27300–27799. Ports already assigned to another profile, OpenCode's own default (49374), and
ports something else is listening on are refused. Changing the port of a running service stops it;
the next launch starts it on the new port.

## bin

```sh
ocp bin [path] [--unset]
```

Without arguments, shows which OpenCode executable ocp runs, its version, why it was picked, and every
candidate it considered. With a path (or a command name on `PATH`), checks that it is OpenCode V2 and
saves it in `ocp.json`. `--unset` forgets the saved path.

ocp picks the executable from `$OCP_OPENCODE_BIN`, then the saved path, then the first `opencode`
reporting version 2 or later on `PATH` or in `/opt/homebrew/bin`, `/usr/local/bin`, `~/.opencode/bin`,
`~/.local/bin`, or `~/.bun/bin`.

## pin

```sh
ocp pin <name> [dir]
```

Writes a `.ocprofile` (defaults to the current directory) so OpenCode auto-selects the profile there.

## edit

```sh
ocp edit <name> --what <target>
```

Targets: `config` (default), `manifest`, `opencode-json`, `env`, `data`. Opens the target in `$VISUAL`/`$EDITOR`. `opencode-json` opens `config/opencode.jsonc`, or `config/opencode.json` when only that exists.

## path

```sh
ocp path <name>
```

Prints the profile's `root`, `config`, `data`, and `state` directories and its service port.

## remove

```sh
ocp remove <name> [--purge-data] [--yes]
```

Removes a profile, stopping its background service first. Refuses to delete a profile that has a `data/` directory unless `--purge-data` is given. `--yes` skips the confirmation prompt.

## init-shell

```sh
ocp init-shell [--command <name>] [--per-profile-aliases] [--no-chpwd]
```

Prints the shell integration to `eval` in your rc file — as its last line. Besides the `opencode`
launcher (and an `ocp` wrapper), it snapshots your shell's environment when it runs; `ocp` starts
background services with that snapshot. See [Per-folder environments](/guide/services#per-folder-environments).

The plain `opencode` launcher resolves the profile live on every call, so creating, renaming, or
removing profiles takes effect immediately. The optional `--per-profile-aliases` functions
(`opencode-<name>`) are generated once at `eval` time, so after you add or rename a profile you must
reload your shell (or re-run the `eval`) for those aliases to catch up.

## self-update

```sh
ocp self-update [version] [--force]
```

Replaces the running `ocp` binary with a release from GitHub. With no argument it installs the latest release; pass a `version` (e.g. `2.0.0`) to pin or revert to a specific one. The download is syntax-checked before it atomically replaces the binary in place, so a failed or interrupted update never corrupts your install. `--force` reinstalls even when already on the target version.

ocp 1.x releases work with OpenCode V1 only; `ocp self-update 1.6.0` switches back to the last one.
