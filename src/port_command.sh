name="${args[name]}"
want="${args[port]:-}"
ocp_validate_name "$name"
ocp_profile_exists "$name" || ocp_die "Profile '$name' does not exist."

cur="$(ocp_profile_port "$name" || true)"

if [ -z "$want" ]; then
  if [ -n "$cur" ]; then
    printf '%s\n' "$cur"
  else
    ocp_info "(none yet; one is assigned on the next launch)"
  fi
  exit 0
fi

if [ "$want" = auto ]; then
  want="$(ocp_pick_port "$name" "$cur")" ||
    ocp_die "No free port in $OCP_PORT_MIN-$((OCP_PORT_MIN + OCP_PORT_SPAN - 1))."
else
  ocp_validate_port "$name" "$want"
  if [ "$want" = "$cur" ]; then
    ocp_info "'$name' already uses port $want."
    exit 0
  fi
  if ocp_port_in_use "$want"; then
    ocp_die "Port $want is in use by another process."
  fi
fi

was_running=""
if ocp_service_pid "$name" >/dev/null; then
  was_running=1
  ocp_stop_service "$name"
fi

ocp_write_port "$name" "$want"
ocp_success "Profile '$name' now uses port $want."
if [ -n "$was_running" ]; then
  ocp_info "Its next launch starts the background service on the new port."
fi
