# Secrets & environment

`ocp` ships with **no** secret manager. Each profile has two optional, composable hooks. Edit them with `ocp edit <name> --what env` or `ocp edit <name> --what manifest`.

Both hooks apply to the profile's [background service](/guide/services) — which is what reads API
keys and talks to providers, and runs subagents, MCP servers, and plugins — and to the client you
launch. Variables set per folder only reach the client; see
[Per-folder environments](/guide/services#per-folder-environments). The service keeps the environment it
started with, so after changing either hook run `ocp service restart -p <name>` (`ocp launch` reminds
you).

## The `env` file

`<profile>/env` is **sourced as Bash** right before launch, and every variable it defines is exported. Use static values or pull from any secret store at runtime:

```sh
# static
OPENAI_API_KEY=sk-...

# macOS Keychain
export ANTHROPIC_API_KEY="$(security find-generic-password -a "$USER" -s opencode-work -w)"

# 1Password
export OPENAI_API_KEY="$(op read 'op://Work/openai/credential')"
```

Seed it at creation time with `--env-file`:

```sh
ocp create work --env-file ./work.env
```

::: warning
The `env` file is executed as Bash. Keep it readable only by you — `ocp` sets `chmod 600` on files it seeds; do the same for files you create by hand, and never commit real secrets.
:::

## macOS Keychain

Store the secret once (you are prompted for the value):

```sh
security add-generic-password -a "$USER" -s opencode-work -w
```

Then read it dynamically in the profile's `env` file:

```sh
export ANTHROPIC_API_KEY="$(security find-generic-password -a "$USER" -s opencode-work -w)"
```

Nothing secret is written to disk — the key is read from Keychain at launch.

## 1Password

**Read individual secrets** in the `env` file (needs the `op` CLI, signed in):

```sh
export ANTHROPIC_API_KEY="$(op read 'op://Private/anthropic/credential')"
```

**Or wrap the whole launch** with `op run` and an op-reference env file using the `WRAPPER` hook below.

## The `WRAPPER` hook

`WRAPPER` (in the profile manifest) is a command prefix that wraps the entire opencode invocation. It supports `{profile_dir}`, `{config_dir}`, and `{data_dir}` substitution tokens:

```sh
ocp create work --wrapper 'op run --no-masking --env-file={profile_dir}/secrets.env --'
```

At launch this becomes:

```
op run --no-masking --env-file=~/.config/ocp/profiles/work/secrets.env -- opencode …
```

When the profile's service isn't running yet, `ocp` starts it first in its own `op run` invocation
(from your home directory, with your shell's startup environment — see
[Per-folder environments](/guide/services#per-folder-environments)), then runs the client in another.
Once the service is up, launches only wrap the client.

The same mechanism works with any "run-with-env" tool — for example `aws-vault exec work --` or `direnv exec {profile_dir} --`.

## Verifying

`--print` shows exactly what will run, without running it:

```sh
ocp launch -p work --print -- run "hi"
# binary  : /opt/homebrew/bin/opencode (opencode 2.4.4, discovered)
# OPENCODE_CONFIG_DIR=~/.config/ocp/profiles/work/config
# XDG_DATA_HOME=~/.config/ocp/profiles/work/data
# XDG_STATE_HOME=~/.config/ocp/profiles/work/data/state
# env-file: ~/.config/ocp/profiles/work/env
# service : stopped (port 27412)
# start op run --no-masking --env-file=…/secrets.env -- /opt/homebrew/bin/opencode service start   (from $HOME, shell snapshot)
# exec op run --no-masking --env-file=…/secrets.env -- /opt/homebrew/bin/opencode run hi
```

The `start` line only appears when the service has to be started (or `restart`ed after an OpenCode
upgrade).
