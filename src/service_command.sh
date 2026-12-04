action="${args[action]}"
p="$(ocp_resolve_profile "${args[--profile]:-}" "$PWD" 2>/dev/null || true)"

[ -n "$p" ] || ocp_die "No profile applies here. Pass -p <name>, pin one with 'ocp pin', or set a default with 'ocp use'."
ocp_validate_name "$p"
ocp_profile_exists "$p" || ocp_die "Profile '$p' does not exist."
ocp_require_bin

case "$action" in
  start | restart)
    starting=""
    if [ "$action" = restart ] || ! ocp_service_pid "$p" >/dev/null; then
      starting=1
    fi
    ocp_use_service_base_env
    if [ -n "$starting" ] && [ "$OCP_SERVICE_ENV_SOURCE" = current ]; then
      ocp_info "ocp: no shell snapshot, so the '$p' background service starts with this terminal's environment. Load 'ocp init-shell' at the end of your shell rc to fix that." >&2
    fi
    ocp_enter_profile "$p"
    ocp_prepare_service "$p" "$action"
    exec "${OCP_WRAP[@]}" "$OCP_BIN" service "$action"
    ;;
  *)
    ocp_export_profile_env "$p"
    unset OPENCODE_PASSWORD OPENCODE_SERVER_PASSWORD
    exec "$OCP_BIN" service "$action"
    ;;
esac
