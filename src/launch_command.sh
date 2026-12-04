p="$(ocp_resolve_profile "${args[--profile]:-}" "$PWD" 2>/dev/null || true)"
src="$(ocp_resolve_source "${args[--profile]:-}" "$PWD" 2>/dev/null || true)"

if [ -n "$p" ]; then
  ocp_validate_name "$p"
fi

if [ -n "$p" ] && ! ocp_profile_exists "$p"; then
  if [ "$src" = "active-default" ]; then
    ocp_warn "Default profile '$p' no longer exists; running opencode without a profile. Set a new default with 'ocp use <name>'."
    p=""
  else
    ocp_die "Profile '$p' does not exist. Create it with: ocp create $p"
  fi
fi

ocp_require_bin

pass=()
if [ "${other_args[*]:-}" != "" ]; then
  pass=("${other_args[@]}")
fi

if [ -z "$p" ]; then
  if [ -n "${args[--print]}" ]; then
    printf 'binary  : %s (opencode %s, %s)\n' "$OCP_BIN" "$OCP_BIN_VERSION" "$OCP_BIN_SOURCE"
    printf 'exec'
    printf ' %q' "$OCP_BIN" "${pass[@]}"
    printf '\n'
    exit 0
  fi
  exec "$OCP_BIN" "${pass[@]}"
fi

ocp_load_manifest "$p"
ocp_load_wrapper "$p"

client=()
if [ -n "${DEFAULT_ARGS:-}" ]; then
  # shellcheck disable=SC2206
  client+=($DEFAULT_ARGS)
fi
client+=("${pass[@]}")

mode="$(ocp_launch_mode "${client[@]}")"

# What the profile's service needs before a client can use it: a start when it
# is down, a restart when it runs another OpenCode version than this binary
# (left alone, the client would restart it from the current folder's env).
svc_action=""
running_ver=""
if [ "$mode" = client ]; then
  if ocp_service_pid "$p" >/dev/null; then
    running_ver="$(ocp_service_version "$p" || true)"
    if [ -n "$running_ver" ] && [ "$running_ver" != "$OCP_BIN_VERSION" ]; then
      svc_action=restart
    fi
  else
    svc_action=start
  fi
fi

if [ -n "${args[--print]}" ]; then
  envf="$(ocp_env_file "$p")"
  printf 'binary  : %s (opencode %s, %s)\n' "$OCP_BIN" "$OCP_BIN_VERSION" "$OCP_BIN_SOURCE"
  printf 'OPENCODE_CONFIG_DIR=%s\n' "$(ocp_config_dir "$p")"
  printf 'XDG_DATA_HOME=%s\n' "$(ocp_data_dir "$p")"
  printf 'XDG_STATE_HOME=%s\n' "$(ocp_state_dir "$p")"
  if [ -f "$envf" ]; then
    printf 'env-file: %s\n' "$envf"
  fi
  printf 'service : %s\n' "$(ocp_service_summary "$p")"
  if [ -n "$svc_action" ]; then
    if [ -n "${OCP_SNAPSHOT:-}" ]; then
      base="shell snapshot"
    else
      base="this terminal's environment: no shell snapshot"
    fi
    printf '%s' "$svc_action"
    printf ' %q' "${OCP_WRAP[@]}" "$OCP_BIN" service "$svc_action"
    printf '   (from $HOME, %s)\n' "$base"
  fi
  printf 'exec'
  printf ' %q' "${OCP_WRAP[@]}" "$OCP_BIN" "${client[@]}"
  printf '\n'
  exit 0
fi

case "$mode" in
  client)
    if [ "$svc_action" = restart ]; then
      ocp_info "Restarting the '$p' background service: it runs opencode $running_ver, this is $OCP_BIN_VERSION." >&2
    fi
    if [ -n "$svc_action" ]; then
      ocp_spawn_service "$p" "$svc_action" >/dev/null
    fi
    ocp_enter_profile "$p"
    if [ -z "$svc_action" ]; then
      ocp_check_fingerprint "$p"
    fi
    exec "${OCP_WRAP[@]}" "$OCP_BIN" "${client[@]}"
    ;;
  service-start | service-restart)
    ocp_spawn_service "$p" "${mode#service-}"
    ;;
  *)
    ocp_enter_profile "$p"
    exec "${OCP_WRAP[@]}" "$OCP_BIN" "${client[@]}"
    ;;
esac
