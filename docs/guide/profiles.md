# Profiles & isolation

## How isolation works

OpenCode V2 reads its directories from environment variables. `ocp` sets three, for the launched
process and for the profile's [background service](/guide/services):

| What | Variable | Resolves to | Isolated |
| --- | --- | --- | --- |
| config, agents, skills, plugins, `cli.json`, service settings | `OPENCODE_CONFIG_DIR` | `<profile>/config` | yes |
| credentials, sessions, logs | `XDG_DATA_HOME` | `<profile>/data` | yes |
| prompt history, recent models, service registration | `XDG_STATE_HOME` | `<profile>/data/state` | yes |
| model + package cache | *(untouched)* | shared | shared on purpose |

Credentials and session history live in the profile's OpenCode database
(`data/opencode/opencode.db`), so they are isolated along with it.

## Config is not inherited

A profile's `config/` directory **replaces** `~/.config/opencode`; OpenCode V2 loads nothing from the
global directory for that profile. That includes `opencode.json(c)`, `AGENTS.md`, `agents/`,
`commands/`, `skills/`, `plugins/`, and the TUI settings in `cli.json`.

To start a profile from your existing setup, copy it:

```sh
ocp create work --from ~/.config/opencode
```

`--from` skips the source's `service.json`, which holds that setup's own service port and password.

::: tip
OpenCode saves `cli.json` by writing a new file and renaming it over the old one, so a symlink
pointing at a shared `cli.json` is replaced by a regular file the first time you change a setting.
:::

OpenCode also reads `~/.agents/` (and `~/.claude/`, unless `OPENCODE_DISABLE_CLAUDE_CODE` is set) from
your home directory for every profile.

## State vs cache

**`XDG_STATE_HOME` is isolated.** It holds your typed prompt history, frecency ranking, recent-model
list, and the registration of the profile's background service. Shared, those bleed across accounts —
and two profiles would find the same service. ocp nests it at `<profile>/data/state`, so
`ocp remove --purge-data` still cleans it up.

**`XDG_CACHE_HOME` is left shared, on purpose.** It holds public model catalogs and version-keyed
package downloads — hundreds of megabytes, none of it account-bearing. Isolating it would re-download
every plugin per profile for no privacy gain.

## Layout

```
~/.config/ocp/
├── ocp.json                     # default profile and opencode binary
└── profiles/<name>/
    ├── profile.env              # manifest: DESCRIPTION, WRAPPER, DEFAULT_ARGS
    ├── env                      # optional: sourced before launch
    ├── config/                  # OPENCODE_CONFIG_DIR (opencode.jsonc, agents, skills, cli.json, service.json, …)
    └── data/                    # XDG_DATA_HOME
        ├── opencode/            # database (credentials, sessions), logs
        └── state/               # XDG_STATE_HOME (prompt history, service registration, …)
```

Override the root with the `OCP_HOME` environment variable.

## Working with profiles

```sh
ocp create work --description "Work account"   # scaffold a profile
ocp list                                        # show all profiles and their services
ocp use work                                    # set the global default
ocp path work                                   # print a profile's directories and port
ocp remove work --purge-data                    # delete a profile (and its data)
```

`ocp list` marks the global default and the profile active in the current directory:

```
   client  Client ACME  [stopped (port 27318)]
-> work  [running at http://127.0.0.1:27412 (pid 48213)]
   personal  [stopped (port 27655)]

default -> work
```

The `->` arrow points to the profile that would launch right now; the `default ->` line shows the global default.

## Seeding a profile

Copy an existing OpenCode config into a new profile with `--from`, and copy the credentials of your
current, unprofiled OpenCode setup with `--seed-auth`:

```sh
ocp create work --from ~/.config/opencode --seed-auth
```

`--seed-auth` runs `opencode auth export` and pipes the result straight into `opencode auth import`
for the new profile; the credentials never touch the disk. Without it, a new profile starts logged
out — authenticate it once:

```sh
ocp launch -p work -- auth login
```
