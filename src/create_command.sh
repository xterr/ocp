name="${args[name]}"
ocp_validate_name "$name"

pdir="$(ocp_profile_dir "$name")"

if [ -d "$pdir" ] && [ -z "${args[--force]}" ]; then
  ocp_die "Profile '$name' already exists. Use --force to overwrite."
fi

port="${args[--port]:-}"
if [ -n "$port" ]; then
  ocp_validate_port "$name" "$port"
fi

mkdir -p "$pdir/config" "$pdir/data/opencode" "$pdir/data/state" || ocp_die "Failed to create profile dirs."

from="${args[--from]:-}"
if [ -n "$from" ]; then
  from="$(ocp_expand "$from")"
  [ -d "$from" ] || ocp_die "--from dir not found: $from"
  cp -R "$from/." "$pdir/config/" || ocp_die "Failed to copy config from $from"
  # The source's service.json holds its own port and service password.
  rm -f "$pdir/config/service.json"
  ocp_info "Seeded config from $from"
fi

envf="${args[--env-file]:-}"
if [ -n "$envf" ]; then
  envf="$(ocp_expand "$envf")"
  [ -f "$envf" ] || ocp_die "--env-file not found: $envf"
  cp "$envf" "$(ocp_env_file "$name")" || ocp_die "Failed to copy env-file"
  chmod 600 "$(ocp_env_file "$name")" 2>/dev/null || true
  ocp_info "Installed env file -> env"
fi

if [ -z "$port" ]; then
  port="$(ocp_profile_port "$name" || true)"
fi
if [ -z "$port" ]; then
  port="$(ocp_pick_port "$name")" ||
    ocp_die "No free port in $OCP_PORT_MIN-$((OCP_PORT_MIN + OCP_PORT_SPAN - 1)); pass one with --port."
fi
if [ "$port" != "$(ocp_profile_port "$name" || true)" ]; then
  ocp_write_port "$name" "$port"
fi

seeded_auth=""
if [ -n "${args[--seed-auth]}" ]; then
  ocp_require_bin
  creds="$("$OCP_BIN" auth export --standalone 2>/dev/null)" ||
    ocp_die "Could not export credentials from your current opencode setup."
  if [ -z "$creds" ] || [ "$creds" = "[]" ]; then
    ocp_warn "Your current opencode setup has no saved credentials; skipping --seed-auth"
  else
    out="$(printf '%s\n' "$creds" | ocp_profile_opencode "$name" auth import --standalone)" ||
      ocp_die "Failed to import credentials into '$name'."
    seeded_auth=1
    ocp_info "${out:-Imported credentials} from your current opencode setup"
  fi
  unset creds
fi

ocp_write_manifest "$name" "${args[--description]:-}" "${args[--wrapper]:-}" ""

ocp_success "Created profile '$name' at $pdir (service port $port)"
if [ -z "$seeded_auth" ]; then
  ocp_info "Next: run 'ocp launch -p $name -- auth login' to authenticate this profile."
fi
ocp_info "If you use per-profile shell aliases (e.g. opencode-$name), reload your shell to pick it up."
