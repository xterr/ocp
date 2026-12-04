---
layout: home
hero:
  name: ocp
  text: Isolated OpenCode V2 profiles
  tagline: Config, credentials, sessions, and a background service each — switched per directory.
  image:
    src: /logo.svg
    alt: ocp
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: GitHub
      link: https://github.com/xterr/ocp
features:
  - title: Isolated credentials & sessions
    details: Each profile has its own OpenCode database. Stay logged into multiple accounts side by side.
  - title: A background service per profile
    details: Work and personal run their own OpenCode V2 service, each on its own port, started with that profile's secrets.
  - title: Per-directory activation
    details: Drop a .ocprofile in a project and opencode picks the right profile automatically.
  - title: Isolated config
    details: Separate opencode.json, AGENTS.md, agents, commands, skills, plugins, and TUI settings per profile.
  - title: Bring your own secrets
    details: Plain env files, macOS Keychain, 1Password, or any wrapper command. Nothing baked in.
  - title: Zero runtime dependencies
    details: A single Bash script. It even finds OpenCode V2 when a V1 opencode comes first on your PATH.
---
