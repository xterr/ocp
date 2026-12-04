# Background services

OpenCode V2 clients — the TUI, `opencode run`, `opencode auth`, and the rest — don't do the work
themselves. They talk to a long-running **background service** that owns sessions, credentials,
plugins, permissions, and tool execution. `ocp` runs one such service per profile.

## One service per profile

A V2 client finds its service through a registration file under `$XDG_STATE_HOME`, and the service
keeps its settings under `$OPENCODE_CONFIG_DIR`. `ocp` sets both per profile, so a client launched
for *work* only ever sees the *work* service, and a client launched for *personal* only the
*personal* one. They run side by side, next to OpenCode's own default service if you also use
OpenCode without a profile.

```
~/work/acme      (.ocprofile: work)      →  work service      127.0.0.1:27412
~/code/hobby     (.ocprofile: personal)  →  personal service  127.0.0.1:27655
~/scratch        (no profile)            →  OpenCode default  127.0.0.1:49374
```

## Ports

OpenCode binds every service to the same default port, so two profiles would collide. `ocp` gives
each profile its own port and stores it where OpenCode reads it — `config/service.json` in the
profile, the file `opencode service set port` writes:

- A new profile gets a free port from **27300–27799**, a range below the ephemeral ports macOS and
  Linux hand out at random. The starting slot is derived from the profile name, so a profile tends
  to keep the same port.
- A profile without a port (for example, one created by ocp 1.x) gets one on its next launch.
- If another process or another profile holds the port while the profile's service is stopped, `ocp`
  moves the profile to a free port and tells you.

```sh
ocp port work            # print the port
ocp port work 27400      # set a port (stops the service; the next launch restarts it)
ocp port work auto       # pick a new free port
ocp create work --port 27400
```

## Starting the service

`ocp launch` (and the `opencode` shell function) does this for a profile:

1. If the profile's service is running the same OpenCode version as the binary ocp uses, start the
   client right away.
2. Otherwise run `ocp service start` (or `restart`, after an OpenCode upgrade) for the profile, which
   starts the service with a [folder-independent environment](#per-folder-environments) and returns
   once the service answers with its URL. Then start the client.

The client connects to that service by itself, so there is no `--server` flag involved. That matters:
a client started this way hands its own environment to its sessions, see below.

Commands that manage the service or don't need it — `service …`, `debug …`, `serve`, `upgrade`,
`uninstall`, `--help`, `--version`, and anything with `--standalone` or `--server` — run without
starting it.

## Per-folder environments

Environment variables you set per folder — with direnv, mise, a virtualenv, or a plain `export` —
reach two different processes:

| Runs with | Used for |
| --- | --- |
| **The folder's environment** — the TUI or `opencode run` you launched there | shell commands of the sessions you start from that client |
| **The service's environment** — the same for every folder of the profile | subagents' shell commands, MCP servers, plugins, provider keys, `{env:…}` in config |

Per-folder **configuration** is a different matter: each folder is its own location in the service,
so the `opencode.json(c)` and `.opencode/` of that folder apply there — its MCP servers, agents,
commands, skills, plugins, and provider settings. Only the *environment variables* those processes
inherit come from the service. To give a folder's MCP server or provider folder-specific values, put
them in that folder's config instead of the environment:

```jsonc title="~/work/acme/opencode.jsonc"
{
  "mcp": {
    "servers": {
      "tracker": {
        "type": "local",
        "command": ["acme-tracker-mcp"],
        "environment": {
          "TRACKER_PROJECT": "acme",
          "TRACKER_TOKEN": "{file:.secrets/tracker-token}",
        },
      },
    },
  },
}
```

`{file:…}` paths are relative to the config file, so each folder reads its own secret files. Don't use
`{env:…}` for per-folder values: it is filled in from the service's environment, whichever folder the
config belongs to.

### The service's environment

The service lives on across folders, so it must not start with one folder's variables. When it starts
the service — whichever folder you are in — `ocp`:

- uses the **snapshot of your shell's environment** that [`ocp init-shell`](/guide/getting-started#shell-integration)
  takes when your shell starts, before any per-folder tool has reacted to a directory;
- drops variables that belong to a terminal or session (`OPENCODE_SESSION_ID`, `OPENCODE_TERMINAL`,
  `OPENCODE`, `AGENT`, `AI_AGENT`, `OCP_ACTIVE_PROFILE`, `OPENCODE_PASSWORD`, `OPENCODE_SERVER_PASSWORD`);
- runs from your home directory;
- then loads the profile's `env` file and runs inside its `WRAPPER`.

So the service gets your shell's global environment plus the profile's settings. Put anything that
subagents, MCP servers, or plugins need everywhere in the profile's `env` file.

The snapshot is your environment at the point the `ocp init-shell` line runs, so keep that line **last**
in your shell rc — exports after it are not part of the snapshot. It lives in an unexported shell
variable and is handed to `ocp` only for its own calls; it is never written to disk or passed on to
OpenCode. `ocp resolve` shows whether one is in effect.

Without a snapshot — `ocp` called from a script, or by its full path — the service starts with the
current terminal's environment, and `ocp` says so.

::: tip
If a terminal starts inside a project folder and a per-folder tool activates while your rc is still
loading (before the `ocp` line), that tool's variables end up in the snapshot. Open terminals in your
home directory, or restart the service from one with `ocp service restart`.
:::

If the service dies while a TUI is open, the TUI restarts it from its own terminal, folder variables
included. `ocp service restart` puts it back on the snapshot environment.

## Environment changes

A running service keeps the environment it was started with. If you change a profile's `env` file or
`WRAPPER` while its service runs, `ocp launch` warns you; apply the change with:

```sh
ocp service restart -p work
```

A restart disconnects every TUI attached to that profile's service, so ocp only restarts it on its
own when the service runs a different OpenCode version than ocp's binary (after an upgrade).

## Managing services

```sh
ocp list                      # every profile with its service state
ocp service status -p work    # URL, or "stopped"
ocp service start  -p work    # start (shell snapshot, env file, WRAPPER)
ocp service stop   -p work
ocp service restart -p work
```

Without `-p`, `ocp service` uses the profile active in the current directory. `ocp launch -p work --
service <action>` works as well. The service keeps running after you close the TUI;
`ocp remove` and `ocp rename` stop it first.

Logs are written to `<profile>/data/opencode/log/opencode.log`.
