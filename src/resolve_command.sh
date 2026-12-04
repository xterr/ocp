dir="${args[dir]:-$PWD}"
dir="$(ocp_expand "$dir")"

p="$(ocp_resolve_profile "" "$dir" 2>/dev/null || true)"

if [ -n "${args[--quiet]}" ]; then
  [ -n "$p" ] && printf '%s\n' "$p"
  exit 0
fi

src="$(ocp_resolve_source "" "$dir")"

if ocp_find_bin; then
  bin_line="$OCP_BIN (opencode $OCP_BIN_VERSION, $OCP_BIN_SOURCE)"
else
  bin_line="$(yellow "not found: $OCP_BIN_ERROR")"
fi

if [ -z "$p" ]; then
  printf 'profile : %s\n' "$(yellow "(none)")"
  printf 'source  : %s\n' "$(cyan "$src")"
  printf 'binary  : %s\n' "$bin_line"
  exit 0
fi

printf 'profile : %s\n' "$(green_bold "$p")"
printf 'source  : %s\n' "$(cyan "$src")"
printf 'config  : %s\n' "$(ocp_config_dir "$p")"
printf 'data    : %s\n' "$(ocp_data_dir "$p")"
printf 'state   : %s\n' "$(ocp_state_dir "$p")"

if ocp_profile_exists "$p"; then
  printf 'service : %s\n' "$(ocp_service_summary "$p")"
fi
if ocp_decode_base_env; then
  printf 'snapshot: %s\n' "${#OCP_BASE_PAIRS[@]} variables from your shell's startup (used when starting services)"
else
  printf 'snapshot: %s\n' "$(yellow "none; services would start with this terminal's environment (load 'ocp init-shell')")"
fi
printf 'binary  : %s\n' "$bin_line"

if ! ocp_profile_exists "$p"; then
  ocp_warn "profile '$p' is selected but does not exist (create it with: ocp create $p)"
fi
