<div align="center">

<img src="assets/logo.svg" alt="ocp" width="96" height="96">

# ocp

**Isolated [OpenCode V2](https://opencode.ai) profiles — config, credentials, sessions, and a background service each, switched per directory.**

<img alt="bash 4.0+" src="https://img.shields.io/badge/bash-%E2%89%A5%204.0-4EAA25?logo=gnubash&logoColor=white">
<img alt="built with bashly" src="https://img.shields.io/badge/built%20with-bashly-1f6feb">
<img alt="single file" src="https://img.shields.io/badge/single--file-yes-3FB950">
<img alt="license MIT" src="https://img.shields.io/badge/license-MIT-blue">

<p><a href="https://xterr.github.io/ocp/"><b>Documentation</b></a> · <a href="https://github.com/xterr/ocp/releases"><b>Releases</b></a></p>

<img src="assets/ocp-demo.gif" alt="ocp demo" width="800">

</div>

---

> [!IMPORTANT]
> **ocp 2 works with OpenCode V2 only.** For OpenCode V1, stay on [ocp 1.6.0](https://github.com/xterr/ocp/releases/tag/1.6.0)
> (`ocp self-update 1.6.0`). See [Upgrading from ocp 1.x](#upgrading-from-ocp-1x).

## Why ocp?

Juggling work and personal OpenCode accounts means hand-swapping env vars and clobbering your
sessions. `ocp` gives each project its own credentials, session history, config, and background
service — and switches automatically based on the directory you're in. Think **`direnv` for OpenCode**.

- 🔐 **Multiple accounts, simultaneously** — each profile has its own credentials; no more logging out.
- 📁 **Auto-switched per directory** — drop a `.ocprofile` in a repo and you're on the right account.
- ⚙️ **One background service per profile** — work and personal run side by side, each on its own port.
- 🪶 **Zero dependencies** — one Bash script, no config format to learn.

OpenCode V2 runs your sessions in a shared background service. Without `ocp`, separating accounts
means exporting `OPENCODE_CONFIG_DIR` / `XDG_DATA_HOME` / `XDG_STATE_HOME` for every project,
giving every set its own service port, and starting each service with the right secrets — one slip
and two accounts share a service.

## Features

- **Isolated credentials and sessions** — a separate OpenCode database per profile.
- **Isolated config** — separate `opencode.json(c)`, `AGENTS.md`, agents, commands, skills, plugins, and TUI settings (`cli.json`).
- **A background service per profile** — started by ocp with the profile's secrets, on a port ocp assigns.
- **Automatic per-directory profiles** — a `.ocprofile` file activates a profile for a whole project tree.
- **Bring your own secrets** — plain env files, macOS Keychain, 1Password, or any wrapper command.
- **Finds OpenCode V2 for you** — even when an OpenCode V1 `opencode` comes first on your `PATH`.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/xterr/ocp/main/install.sh | bash
```

Pass a profile name (defaults to `default`):

```sh
curl -fsSL https://raw.githubusercontent.com/xterr/ocp/main/install.sh | bash -s -- work
```

The installer downloads `ocp` from the latest [release](https://github.com/xterr/ocp/releases) into
`~/.local/bin`, creates the profile, sets it as the default, and wires the shell integration into the
right rc file. Use `--no-shell` to skip the rc change, or `--version <x.y.z>` to pin a specific release.

**Works with zsh, bash, and fish.** `ocp` itself is a Bash script, so it needs **Bash ≥ 4 installed as its
interpreter** (macOS ships 3.2 — `brew install bash`) — but *not* as your login shell. The installer
detects your shell and adds the matching integration. **OpenCode V2** must be installed too.

Update anytime with `ocp self-update` (or `ocp self-update <x.y.z>` to pin a version).

<details>
<summary>Manual install</summary>

```sh
# download the latest release binary onto your PATH:
curl -fsSL https://github.com/xterr/ocp/releases/latest/download/ocp -o ~/.local/bin/ocp
chmod +x ~/.local/bin/ocp

# zsh / bash — add as the LAST line of ~/.zshrc or ~/.bashrc:
eval "$(ocp init-shell)"

# fish — add as the last line of ~/.config/fish/config.fish:
ocp init-shell --shell fish | source
```

`init-shell` auto-detects your shell from `$SHELL`; pass `--shell zsh|bash|fish|posix` to override.
Keep it last: it snapshots your environment for the background services ocp starts, so exports after
it are not included.

</details>

## Quick start

```sh
ocp create work --description "Work account"   # scaffold a profile
ocp use work                                    # set the global default
ocp launch -p work -- auth login                # authenticate (once per profile)
opencode                                         # runs under the active profile
```

After `eval "$(ocp init-shell)"` is in your shell (as the last line of your rc), plain `opencode` is
profile-aware.

## How isolation works

OpenCode reads its directories from environment variables. `ocp` sets three, scoped to the launched
process and to the profile's background service:

| What | Variable | Resolves to |
| --- | --- | --- |
| config, agents, skills, plugins, `cli.json`, service settings | `OPENCODE_CONFIG_DIR` | `<profile>/config` |
| credentials, sessions, logs | `XDG_DATA_HOME` | `<profile>/data` |
| prompt history, recent models, service registration | `XDG_STATE_HOME` | `<profile>/data/state` |
| model + package cache | *(untouched)* | shared on purpose |

A profile's config directory **replaces** `~/.config/opencode` — nothing there is inherited. Seed a
profile from it with `ocp create <name> --from ~/.config/opencode`.

The cache stays shared deliberately: it holds public model catalogs and version-keyed package
downloads (hundreds of MB), none of it account-bearing.

## Background services

Every OpenCode V2 client talks to a long-running background service, which owns sessions,
credentials, plugins, and tool execution. Because the service registers itself under
`XDG_STATE_HOME`, each profile gets its own — `ocp` only has to keep them apart:

- **Its own port.** OpenCode binds every service to the same default port, so `ocp` assigns each
  profile one from 27300–27799 (outside the OS ephemeral range) and stores it in the profile's
  `config/service.json`. A port taken by something else is swapped for a free one before the service
  starts. Change it with `ocp port <name> <port|auto>`.
- **Started by ocp, the same way from every folder.** When a profile's service isn't running (or runs
  an older OpenCode), `ocp launch` starts it from your home directory with the environment your shell
  had when it started (snapshotted by `ocp init-shell`), the profile's `env` file loaded, and its
  `WRAPPER` applied, waits until it answers, and only then starts the client.
- **Per-folder setups still work.** The client finds the service on its own — no `--server` — and
  passes its folder's environment (direnv, mise, PATH, …) to the shell commands of the sessions it
  starts, and each folder's `opencode.json(c)` (MCP servers, agents, providers, …) applies in that folder.
  Subagents, MCP servers, plugins, and provider keys inherit the service's environment, so give them
  per-folder values through that folder's config (literal values or `{file:…}`), and global ones
  through the profile's `env` file. Details: [Per-folder environments](https://xterr.github.io/ocp/guide/services#per-folder-environments).
- **It keeps running** after you close the TUI, and keeps the environment it started with. After you
  change a profile's `env` file or `WRAPPER`, `ocp launch` warns you; apply the change with
  `ocp service restart -p <name>`.

```sh
ocp list                        # every profile, with its service state and port
ocp service status -p work      # start | stop | restart | status
ocp port work                   # print, set, or `auto`-pick the port
```

`ocp remove` and `ocp rename` stop a profile's service first.

## Which `opencode`?

OpenCode V1 and V2 both install an executable named `opencode`. `ocp` picks the binary in this order:

1. `$OCP_OPENCODE_BIN`
2. the path saved with `ocp bin <path>`
3. the first `opencode` on `PATH` — then in `/opt/homebrew/bin`, `/usr/local/bin`, `~/.opencode/bin`,
   `~/.local/bin`, `~/.bun/bin` — that reports version 2 or later

A V1 binary is never used. `ocp bin` shows what was picked and why; versions are cached per file, so
discovery costs nothing after the first run.

## Per-directory switching

Drop a `.ocprofile` file in a project and any `opencode` launched within it uses that profile:

```sh
cd ~/work/some-repo
ocp pin work          # writes ./.ocprofile
opencode              # uses the 'work' profile and its background service
```

`ocp` walks up from the current directory to find the nearest `.ocprofile`. It only selects one of your
profiles — it never runs code.

A running TUI stays on the profile it was launched with. To work in a folder that belongs to another
profile, start `opencode` from that folder rather than opening it from an existing TUI.

### Resolution order

1. `-p <name>` flag
2. `$OCP_PROFILE`
3. nearest `.ocprofile`
4. global default (`ocp use`)
5. none → plain OpenCode V2 (its default config, data, and service)

If the resolved profile no longer exists, an explicitly requested one (`-p`, `$OCP_PROFILE`, or a
`.ocprofile`) is a hard error, while a stale global default is ignored — OpenCode just runs without
a profile (case 5).

## Secrets & environment

Each profile has two optional hooks. Edit them with `ocp edit <name> --what env|manifest`. Both apply
to the profile's background service (which uses the secrets) and to the client. Unlike variables set
per folder, they also reach subagents, MCP servers, and plugins.

**`env` file** — `<profile>/env`, sourced as Bash before launch. Use static values or pull from any store:

```sh
OPENAI_API_KEY=sk-...                                                  # static
export ANTHROPIC_API_KEY="$(security find-generic-password \
  -a "$USER" -s opencode-work -w)"                                     # macOS Keychain
export OPENAI_API_KEY="$(op read 'op://Work/openai/credential')"       # 1Password
```

**`WRAPPER`** — a command prefix in the manifest, with `{profile_dir}` / `{config_dir}` / `{data_dir}`
substitution, for tools that inject env into a child process:

```sh
ocp create work --wrapper 'op run --no-masking --env-file={profile_dir}/secrets.env --'
```

## Commands

| Command | Description |
| --- | --- |
| `ocp create <name> [flags]` | Create a self-contained profile |
| `ocp list` | List profiles with their service state; marks the default and the one active here |
| `ocp current` | Print the profile active in this directory |
| `ocp resolve [dir]` | Show the resolved profile, its source, paths, service, and binary |
| `ocp use <name>` | Set the global default profile |
| `ocp rename <old> <new>` | Rename a profile (repoints the default if it pointed at it) |
| `ocp launch [-p name] -- <args>` | Run opencode under a profile, starting its service first |
| `ocp service <action> [-p name]` | `start`, `stop`, `restart`, or `status` a profile's background service |
| `ocp port <name> [port\|auto]` | Show or change a profile's service port |
| `ocp bin [path] [--unset]` | Show or set the OpenCode V2 executable |
| `ocp pin <name> [dir]` | Write a `.ocprofile` |
| `ocp edit <name> [--what …]` | Open a profile's config / manifest / env / data |
| `ocp path <name>` | Print a profile's directories and port |
| `ocp remove <name> [--purge-data]` | Remove a profile |
| `ocp init-shell [flags]` | Print shell integration to `eval` |
| `ocp self-update [version]` | Update `ocp` to the latest release (or a specific version) |

`create` flags: `--from <dir>`, `--seed-auth`, `--env-file <file>`, `--wrapper <cmd>`, `--description <text>`,
`--port <port>`, `--force`. Run `ocp <command> --help` for details.

## Layout

```
~/.config/ocp/
├── ocp.json                     # managed state: $schema, default profile, opencode binary
└── profiles/<name>/
    ├── profile.env              # manifest: DESCRIPTION, WRAPPER, DEFAULT_ARGS
    ├── env                      # optional: sourced before launch
    ├── config/                  # OPENCODE_CONFIG_DIR (opencode.jsonc, agents, skills, cli.json, service.json, …)
    └── data/                    # XDG_DATA_HOME
        ├── opencode/            # database (credentials, sessions), logs
        └── state/               # XDG_STATE_HOME (prompt history, service registration, …)
```

Override the root with `OCP_HOME`.

## Upgrading from ocp 1.x

ocp 2 drops OpenCode V1 and oh-my-openagent (omo) support and has no migration step. Existing
profiles keep working as they are:

- **Ports** — a profile without one gets a port on its first launch.
- **Database** — on a profile's first launch, OpenCode V2 converts its `opencode.db` in place (and
  imports `auth.json` into it). OpenCode V1 cannot reliably use the database afterwards, so back up
  `data/opencode/` first if you still need V1.
- **Config** — V1 settings in `opencode.json` keep working, but V1 *plugins* (including omo) do not run
  in V2. Profiles no longer inherit `~/.config/opencode`, so copy anything you relied on into the
  profile's `config/`.
- **Removed** — `OMO_PROFILE`, `ocp edit --what omo`, `ocp migrate`, and the `version` field in
  `ocp.json` (ignored when present).

## Build from source

The script is generated with [bashly](https://bashly.dev). Edit files under `src/`, then:

```sh
bashly generate                  # development build
bashly generate --env production # slimmer release build
```

The generated `ocp` is **not committed** — it is a build artifact produced by `bashly generate` and
attached to each GitHub release by CI. Never hand-edit it. Help-text colors live in `settings.yml`;
runtime color follows your terminal and the [`NO_COLOR`](https://no-color.org) standard.

## Releasing

`src/bashly.yml`'s `version:` field is the single source of truth. To cut a release:

```sh
# 1. bump `version:` in src/bashly.yml, then regenerate and commit
bashly generate
git commit -am "release 1.2.3"

# 2. tag with the exact version (no v prefix) and push the tag
git tag 1.2.3
git push origin main 1.2.3
```

Pushing the tag triggers [`release.yml`](.github/workflows/release.yml): it verifies the tag matches
`src/bashly.yml`, builds the production `ocp` with bashly, and publishes a GitHub Release with `ocp`
attached. The docs site redeploys to GitHub Pages automatically on every push to `main` that touches
`docs/`.

## Uninstall

```sh
ocp service stop -p <name>       # for each profile with a running service
rm ~/.local/bin/ocp              # remove the command
rm -rf ~/.config/ocp             # remove all profiles, credentials, and sessions (destructive)
```

Then remove the `# ocp` block from your shell rc.

## License

[MIT](LICENSE) © xterr
