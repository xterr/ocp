# Configuration

## Directory root

All profiles live under `OCP_HOME`, which defaults to `~/.config/ocp`:

```
~/.config/ocp/
├── ocp.json                     # managed state: $schema, default profile, opencode binary
└── profiles/<name>/
    ├── profile.env              # manifest
    ├── env                      # optional environment file
    ├── config/                  # OPENCODE_CONFIG_DIR
    │   └── service.json         # the background service's port (and password, added by OpenCode)
    └── data/                    # XDG_DATA_HOME
        ├── opencode/            # OpenCode database (credentials, sessions), logs
        └── state/               # XDG_STATE_HOME
```

Override it per invocation or in your shell rc:

```sh
export OCP_HOME=/path/to/ocp
```

## State — `ocp.json`

A small, ocp-managed JSON file holding global state. You normally never edit it by hand — `ocp use`,
`ocp rename`, `ocp remove`, and `ocp bin` keep it in sync. It carries a `$schema` reference (served
from this site):

```json
{
  "$schema": "https://xterr.github.io/ocp/ocp.schema.json",
  "defaultProfile": "work",
  "opencodeBin": "/opt/homebrew/bin/opencode"
}
```

`opencodeBin` is only present after `ocp bin <path>`. A `version` field written by ocp 1.x is ignored
and dropped the next time ocp rewrites the file.

## Manifest — `profile.env`

A small, Bash-sourceable file. `config/` and `data/` are derived by convention, so they are not stored here.

```sh
DESCRIPTION="Work account"     # shown in `ocp list`
WRAPPER=""                     # command prefix; {profile_dir}/{config_dir}/{data_dir} tokens
DEFAULT_ARGS=""                # extra args always prepended to opencode (the client, not the service)
```

## Environment file — `env`

Optional. Sourced as Bash before launch; all variables are exported to the client and, when ocp starts
it, to the profile's background service. Use it for API keys, dynamic secret lookups, and anything
subagents, MCP servers, or plugins need in every folder of the profile. See
[Secrets & environment](/guide/secrets).

## Service settings — `config/service.json`

OpenCode's own file for the profile's background service, the one `opencode service set …` writes.
`ocp` writes the `port` when it creates a profile (or on first launch) and changes it with
[`ocp port`](/reference/commands#port); OpenCode adds the service password the first time the service
starts. Keep it out of version control if you track your profile's `config/` directory.

## Directory file — `.ocprofile`

A one-line file naming a profile. Placed in a project, it activates that profile for the whole tree. See [Per-directory switching](/guide/switching).

## Environment variables

| Variable | Purpose |
| --- | --- |
| `OCP_HOME` | Root directory for profiles (default `~/.config/ocp`) |
| `OCP_PROFILE` | Force a profile, overriding `.ocprofile` and the default |
| `OCP_OPENCODE_BIN` | OpenCode V2 executable to run, overriding `ocp bin` and discovery |
| `OCP_BASE_ENV` | Set by the shell integration for each `ocp` call: the snapshot of your shell's startup environment that background services start with. Not meant to be set by hand |

## What OpenCode sees

For the resolved profile, `ocp` sets exactly:

```sh
OPENCODE_CONFIG_DIR=<profile>/config
XDG_DATA_HOME=<profile>/data
XDG_STATE_HOME=<profile>/data/state
```

It sources the profile's `env` file first (so the file cannot override these three), clears any
inherited `OPENCODE_PASSWORD` / `OPENCODE_SERVER_PASSWORD`, and applies the profile's `WRAPPER`.

`XDG_CONFIG_HOME` and `XDG_CACHE_HOME` are deliberately left alone. OpenCode takes its whole config
directory from `OPENCODE_CONFIG_DIR`, and the cache holds public model catalogs and version-keyed
package downloads, so sharing it avoids re-fetching every plugin per profile. See
[Profiles & isolation](/guide/profiles#state-vs-cache).
