## Per-profile OpenCode background service
##
## Every OpenCode V2 client talks to a long-running background service. The
## service registers itself under $XDG_STATE_HOME and keeps its settings (port,
## password) under $OPENCODE_CONFIG_DIR, so the variables ocp sets already give
## each profile its own service. The one thing profiles would still share is
## the TCP port, because V2 binds a fixed default. ocp gives every profile its
## own port in the profile's service.json, the file `opencode service set port`
## writes.
##
## Ports come from 27300-27799, below the ephemeral ranges of macOS
## (49152-65535) and Linux (32768-60999), where other programs grab ports at
## random.

OCP_PORT_MIN=27300
OCP_PORT_SPAN=500

# Export a profile's isolation variables into the current shell.
ocp_export_profile_env() {
  OPENCODE_CONFIG_DIR="$(ocp_config_dir "$1")"
  XDG_DATA_HOME="$(ocp_data_dir "$1")"
  XDG_STATE_HOME="$(ocp_state_dir "$1")"
  export OPENCODE_CONFIG_DIR XDG_DATA_HOME XDG_STATE_HOME
}

# ocp_profile_opencode <name> <args...>: run the opencode binary against a
# profile without changing the caller's environment.
ocp_profile_opencode() {
  local name="$1"
  shift
  (
    ocp_export_profile_env "$name"
    unset OPENCODE_PASSWORD OPENCODE_SERVER_PASSWORD
    "$OCP_BIN" "$@"
  )
}

ocp_profile_port() {
  ocp_json_get_number "$(ocp_service_config_file "$1")" port
}

# PID of the profile's live service, read from its registration. The
# registration outlives a crash or reboot, so the PID only counts while it
# still belongs to an OpenCode service process.
ocp_service_pid() {
  local pid cmd
  pid="$(ocp_json_get_number "$(ocp_service_registration_file "$1")" pid)" || return 1
  cmd="$(ps -p "$pid" -o command= 2>/dev/null)" || return 1
  case "$cmd" in
    *opencode*" serve --service"*) printf '%s\n' "$pid" ;;
    *) return 1 ;;
  esac
}

ocp_service_url() {
  ocp_json_get_string "$(ocp_service_registration_file "$1")" url
}

# One-line summary of a profile's service, for list/resolve/--print.
ocp_service_summary() {
  local port pid url
  port="$(ocp_profile_port "$1" || true)"
  if pid="$(ocp_service_pid "$1")"; then
    url="$(ocp_service_url "$1" || true)"
    printf 'running at %s (pid %s)' "${url:-port ${port:-?}}" "$pid"
  elif [ -n "$port" ]; then
    printf 'stopped (port %s)' "$port"
  else
    printf 'stopped (no port yet; one is assigned on first launch)'
  fi
}

ocp_port_in_use() {
  (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

# OpenCode's own default service ports (stable and local channels).
ocp_port_reserved() {
  case "$1" in
    49374 | 49375) return 0 ;;
  esac
  return 1
}

# ocp_port_owner <port> <except>: name of another profile configured for <port>.
ocp_port_owner() {
  local d n
  for d in "$(ocp_profiles_dir)"/*/; do
    [ -d "$d" ] || continue
    n="$(basename "$d")"
    [ "$n" = "$2" ] && continue
    if [ "$(ocp_profile_port "$n" || true)" = "$1" ]; then
      printf '%s\n' "$n"
      return 0
    fi
  done
  return 1
}

# ocp_pick_port <name> [avoid]: a free port, starting from a slot derived from
# the profile name so a profile tends to keep the same port.
ocp_pick_port() {
  local h i port
  h="$(printf '%s' "$1" | cksum | cut -d' ' -f1)"
  for ((i = 0; i < OCP_PORT_SPAN; i++)); do
    port=$((OCP_PORT_MIN + (h + i) % OCP_PORT_SPAN))
    [ "$port" = "${2:-}" ] && continue
    ocp_port_owner "$port" "$1" >/dev/null && continue
    ocp_port_in_use "$port" && continue
    printf '%s\n' "$port"
    return 0
  done
  return 1
}

# ocp_validate_port <name> <port>: die unless <port> can be assigned to <name>.
ocp_validate_port() {
  local owner
  case "$2" in
    '' | *[!0-9]*) ocp_die "Port must be a number." ;;
  esac
  { [ "$2" -ge 1024 ] && [ "$2" -le 65535 ]; } || ocp_die "Port must be between 1024 and 65535."
  if ocp_port_reserved "$2"; then
    ocp_die "Port $2 is OpenCode's default service port; pick another."
  fi
  if owner="$(ocp_port_owner "$2" "$1")"; then
    ocp_die "Port $2 is already assigned to profile '$owner'."
  fi
  return 0
}

# ocp_write_port <name> <port>: record the profile's service port. A new file
# is written directly; an existing one goes through `opencode service set
# port`, which keeps its other keys (such as the password).
ocp_write_port() {
  local f
  f="$(ocp_service_config_file "$1")"
  if [ -f "$f" ]; then
    ocp_require_bin
    ocp_profile_opencode "$1" service set port "$2" >/dev/null ||
      ocp_die "Failed to set the service port for '$1'."
  else
    mkdir -p "$(dirname "$f")" || ocp_die "Failed to create $(dirname "$f")"
    (umask 077 && printf '{\n  "port": %s\n}\n' "$2" >"$f") || ocp_die "Failed to write $f"
  fi
}

# Give a stopped profile service a usable port before anything starts it:
# assign one when missing, and move off one that another profile or another
# process now holds.
ocp_ensure_port() {
  local port new reason="" owner
  ocp_service_pid "$1" >/dev/null && return 0
  port="$(ocp_profile_port "$1" || true)"
  if [ -n "$port" ]; then
    if owner="$(ocp_port_owner "$port" "$1")"; then
      reason="profile '$owner' is configured for it too"
    elif ocp_port_in_use "$port"; then
      reason="another process is listening on it"
    else
      return 0
    fi
  fi
  new="$(ocp_pick_port "$1" "$port")" ||
    ocp_die "No free port in $OCP_PORT_MIN-$((OCP_PORT_MIN + OCP_PORT_SPAN - 1)) for '$1'. Set one with: ocp port $1 <port>"
  ocp_write_port "$1" "$new"
  if [ -n "$port" ]; then
    ocp_warn "Port $port for '$1' is unavailable ($reason); moved the profile to port $new."
  fi
  return 0
}

# Checksum of what a profile's service inherits from ocp: the env file and the
# WRAPPER. Needs the profile's manifest loaded.
ocp_service_fingerprint() {
  {
    cat "$(ocp_env_file "$1")" 2>/dev/null || true
    printf '%s\n' "${WRAPPER:-}"
  } | cksum | cut -d' ' -f1
}

ocp_record_fingerprint() {
  local f
  f="$(ocp_service_marker_file "$1")"
  mkdir -p "$(dirname "$f")" 2>/dev/null || return 0
  ocp_service_fingerprint "$1" >"$f" 2>/dev/null || true
}

# A running service keeps the environment it started with; say so when the
# env file or WRAPPER changed since.
ocp_check_fingerprint() {
  local f
  f="$(ocp_service_marker_file "$1")"
  [ -f "$f" ] || return 0
  [ "$(cat "$f" 2>/dev/null)" = "$(ocp_service_fingerprint "$1")" ] && return 0
  ocp_warn "The '$1' env file or WRAPPER changed after its background service started, so the service still runs with the old environment. Apply the change with: ocp service restart -p $1"
}

# ocp_prepare_service <name> <start|restart>: run before anything may start
# the profile's service. A restart picks up the current environment; a start
# leaves an already-running service (and its environment) alone.
ocp_prepare_service() {
  if [ "$2" = restart ]; then
    ocp_ensure_port "$1"
    ocp_record_fingerprint "$1"
  elif ocp_service_pid "$1" >/dev/null; then
    ocp_check_fingerprint "$1"
  else
    ocp_ensure_port "$1"
    ocp_record_fingerprint "$1"
  fi
}

# Version of the profile's registered service, e.g. 2.4.4.
ocp_service_version() {
  ocp_json_get_string "$(ocp_service_registration_file "$1")" version
}

# Variables that belong to the terminal or session ocp was started from, never
# to a service: OpenCode sets the first five for shell commands it runs, and
# the shell integration keeps OCP_ACTIVE_PROFILE current.
OCP_SESSION_VARS=(OPENCODE_SESSION_ID OPENCODE_TERMINAL OPENCODE AGENT AI_AGENT OCP_ACTIVE_PROFILE OPENCODE_PASSWORD OPENCODE_SERVER_PASSWORD)

# Absolute path of this script, so it can re-run itself from another directory.
ocp_self_path() {
  local self="${BASH_SOURCE[0]:-$0}"
  case "$self" in
    */*) ;;
    *)
      if [ ! -f "$self" ]; then
        self="$(command -v "$self" 2>/dev/null || printf '%s' "$self")"
      fi
      ;;
  esac
  printf '%s/%s\n' "$(cd "$(dirname "$self")" && pwd)" "$(basename "$self")"
}

# Decode the shell-startup snapshot (OCP_SNAPSHOT, base64 of `env -0`, see
# initialize.sh) into OCP_BASE_PAIRS, one KEY=VALUE each.
ocp_decode_base_env() {
  local kv
  OCP_BASE_PAIRS=()
  [ -n "${OCP_SNAPSHOT:-}" ] || return 1
  while IFS= read -r -d '' kv; do
    OCP_BASE_PAIRS+=("$kv")
  done < <(printf '%s' "$OCP_SNAPSHOT" | { base64 -d 2>/dev/null || base64 -D 2>/dev/null; })
  [ "${#OCP_BASE_PAIRS[@]}" -gt 0 ]
}

# Prepare the current process to start a profile's service: switch to the
# environment the user's shell had when it started (falling back to the
# current one without a snapshot), drop terminal/session variables, and move to
# $HOME. Sets OCP_SERVICE_ENV_SOURCE to "snapshot" or "current".
#
# A service keeps its environment for life and uses it for everything a session
# does not override: subagents' shell commands, MCP servers, plugins, provider
# keys, `{env:…}` in config. Started with one folder's variables, it would
# carry them into every other folder of the profile.
#
# Call it after the binary is resolved (ocp_require_bin): the snapshot may carry
# another PATH. The current OCP_HOME stays in effect for ocp itself without
# being exported to the service. Locals are prefixed so that no snapshot
# variable can collide with them.
ocp_use_service_base_env() {
  local __ocp_kv __ocp_name __ocp_home
  __ocp_home="$(ocp_home)"
  if ocp_decode_base_env; then
    while IFS= read -r __ocp_name; do
      unset "$__ocp_name" 2>/dev/null || true
    done < <(compgen -e)
    for __ocp_kv in "${OCP_BASE_PAIRS[@]}"; do
      __ocp_name="${__ocp_kv%%=*}"
      case "$__ocp_name" in
        '' | [0-9]* | *[!A-Za-z0-9_]* | __ocp_*) continue ;;
      esac
      export "$__ocp_name=${__ocp_kv#*=}" 2>/dev/null || true
    done
    if [ "$(ocp_home)" != "$__ocp_home" ]; then
      OCP_HOME="$__ocp_home"
    fi
    OCP_SERVICE_ENV_SOURCE=snapshot
  else
    OCP_SERVICE_ENV_SOURCE=current
  fi
  OCP_BASE_PAIRS=()
  OCP_SNAPSHOT=""
  for __ocp_name in "${OCP_SESSION_VARS[@]}"; do
    unset "$__ocp_name" 2>/dev/null || true
  done
  cd "$HOME" 2>/dev/null || cd /
}

# ocp_spawn_service <name> <start|restart>: run `ocp service <action>` for a
# profile in a child ocp (so the caller keeps its own environment), handing it
# the snapshot and the binary this process resolved; returns once the service
# answers with its URL (the last line of output, after anything the WRAPPER
# printed).
ocp_spawn_service() {
  local out url
  out="$(OCP_BASE_ENV="${OCP_SNAPSHOT:-}" OCP_PINNED_BIN="$OCP_BIN" "$(ocp_self_path)" service "$2" -p "$1")" ||
    ocp_die "The background service for profile '$1' failed to $2 (see above)."
  url="${out##*$'\n'}"
  case "$url" in
    http://* | https://*) printf '%s\n' "$url" ;;
    *) ocp_die "The background service for profile '$1' did not report its URL after '$2'." ;;
  esac
}

# Stop a profile's service, if one is running, before its directories move or
# disappear.
ocp_stop_service() {
  local pid
  pid="$(ocp_service_pid "$1")" || return 0
  if ocp_find_bin; then
    ocp_profile_opencode "$1" service stop >/dev/null 2>&1 || true
  fi
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null || true
  fi
  ocp_info "Stopped the background service for '$1' (pid $pid)."
}
