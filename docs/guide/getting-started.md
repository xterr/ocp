# Getting started

`ocp` runs [OpenCode V2](https://opencode.ai) under named **profiles** — *work*, *personal*, *client* — each with its own credentials, session history, configuration, and background service. Pick a profile explicitly, set a global default, or let it switch automatically based on the directory you're in.

::: warning ocp 2 needs OpenCode V2
For OpenCode V1, use [ocp 1.6.0](https://github.com/xterr/ocp/releases/tag/1.6.0) (`ocp self-update 1.6.0`).
Coming from ocp 1.x? Read [Upgrading from ocp 1.x](#upgrading-from-ocp-1-x) first.
:::

## Requirements

- **Bash ≥ 4 installed as the interpreter** — `ocp` is a Bash script, so a modern Bash must be on the
  system. This is *not* your login shell: **zsh, bash, and fish are all fully supported**. macOS ships
  Bash 3.2, so install a newer one:
  ```sh
  brew install bash
  ```
- **OpenCode V2** installed. It doesn't have to come first on your `PATH`: `ocp` skips an OpenCode V1
  `opencode` and also looks in common install locations. Run `ocp bin` to see what it found, or
  `ocp bin <path>` to choose.

::: tip
Your interactive shell (zsh, bash, fish) is independent of the Bash that runs the `ocp` script. The
installer detects your shell and wires up the matching integration automatically.
:::

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/xterr/ocp/main/install.sh | bash
```

Pass a profile name (defaults to `default`):

```sh
curl -fsSL https://raw.githubusercontent.com/xterr/ocp/main/install.sh | bash -s -- work
```

The installer downloads `ocp` from the latest GitHub release into `~/.local/bin`, checks that it can find OpenCode V2, creates the profile, sets it as the default, and adds the shell integration to your rc file. Use `--no-shell` to skip the rc change.

Pin a specific version:

```sh
curl -fsSL https://raw.githubusercontent.com/xterr/ocp/main/install.sh | bash -s -- work --version 2.0.0
```

### Manual install

```sh
# download the latest release binary onto your PATH:
curl -fsSL https://github.com/xterr/ocp/releases/latest/download/ocp -o ~/.local/bin/ocp
chmod +x ~/.local/bin/ocp

# zsh / bash — add to ~/.zshrc or ~/.bashrc:
eval "$(ocp init-shell)"

# fish — add to ~/.config/fish/config.fish:
ocp init-shell --shell fish | source
```

## Quick start

```sh
ocp create work --description "Work account"   # scaffold a profile (and assign its service port)
ocp use work                                    # set the global default
ocp launch -p work -- auth login                # authenticate (once per profile)
opencode                                         # runs under the active profile
```

The first launch of a profile starts its [background service](/guide/services); later launches reuse it.

## Shell integration

`ocp init-shell` prints a snippet that makes plain `opencode` profile-aware. It emits the right syntax for
your shell (auto-detected from `$SHELL`, or set `--shell zsh|bash|fish|posix`).

```sh
# zsh / bash — add as the LAST line of ~/.zshrc or ~/.bashrc:
eval "$(ocp init-shell)"

# fish — add as the last line of ~/.config/fish/config.fish:
ocp init-shell --shell fish | source
```

This defines a wrapper that resolves the active profile before launching OpenCode, plus a directory-change
hook that tracks the active profile (zsh `chpwd`, bash `PROMPT_COMMAND`, fish `--on-variable PWD`). The
`.ocprofile` directory switching works in every shell because it is resolved at launch — the hook only
keeps the `$OCP_ACTIVE_PROFILE` prompt variable current.

It also takes a **snapshot of your shell's environment** at the moment it runs, and `ocp` starts every
profile's [background service](/guide/services#per-folder-environments) with it — so a service gets your
global environment, never the variables of the folder you happened to launch it from. That is why the
line belongs at the end of your rc: exports after it are not in the snapshot. The snapshot stays in an
unexported shell variable, is handed only to `ocp` (the snippet also wraps the `ocp` command for that),
and is never written to disk or passed to OpenCode. `ocp resolve` shows whether one is in effect.

Options:

- `--shell <name>` — force `zsh`, `bash`, `fish`, or `posix` output.
- `--command <name>` — name the function something other than `opencode`.
- `--per-profile-aliases` — also emit `opencode-work`, `opencode-personal`, … one per profile.
- `--no-chpwd` — skip the directory-change hook that tracks the active profile.

## Upgrading from ocp 1.x

ocp 2 drops OpenCode V1 and oh-my-openagent (omo) support, and has no migration step. Existing
profiles keep working as they are:

- **Ports** — a profile without a service port gets one on its first launch.
- **Database** — on a profile's first launch, OpenCode V2 converts its `opencode.db` in place and
  imports the legacy `auth.json` into it. OpenCode V1 cannot reliably use the database afterwards, so
  back up the profile's `data/opencode/` first if you still need V1.
- **Config** — V1 settings in `opencode.json` keep working, but V1 *plugins* (omo included) do not run
  in V2. Profiles also no longer inherit `~/.config/opencode`, so copy anything you relied on into the
  profile's `config/`.
- **Removed** — `OMO_PROFILE`, `ocp edit --what omo`, `ocp migrate`, and the `version` field in
  `ocp.json` (ignored when present).
