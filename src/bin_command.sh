path="${args[path]:-}"

if [ -n "${args[--unset]}" ]; then
  ocp_set_bin ""
  ocp_success "Cleared the configured opencode binary; ocp will discover it."
  exit 0
fi

if [ -n "$path" ]; then
  path="$(ocp_expand "$path")"
  case "$path" in
    */*) ;;
    *) path="$(command -v "$path" 2>/dev/null)" || ocp_die "'${args[path]}' was not found on PATH." ;;
  esac
  case "$path" in
    /*) ;;
    *) path="$PWD/$path" ;;
  esac
  case "$path" in
    *\"* | *\\*) ocp_die "Paths containing quotes or backslashes are not supported." ;;
  esac
  ver="$(ocp_bin_version "$path")" || ocp_die "$path is not an opencode executable."
  ocp_is_v2_version "$ver" || ocp_die "$path is opencode $ver, but ocp needs OpenCode V2."
  ocp_set_bin "$path"
  ocp_success "ocp now runs $path (opencode $ver)."
  if [ -n "${OCP_OPENCODE_BIN:-}" ]; then
    ocp_warn "OCP_OPENCODE_BIN is set in this shell and takes precedence over this setting."
  fi
  exit 0
fi

found=""
if ocp_find_bin; then
  found=1
  printf 'binary  : %s\n' "$(green_bold "$OCP_BIN")"
  printf 'version : %s\n' "$OCP_BIN_VERSION"
  printf 'source  : %s\n' "$(cyan "$OCP_BIN_SOURCE")"
else
  ocp_warn "$OCP_BIN_ERROR."
fi

printf '\ncandidates:\n'
any=""
while IFS= read -r cand; do
  any=1
  if ver="$(ocp_bin_version "$cand")"; then
    if [ "$cand" = "$OCP_BIN" ]; then
      note="$(green "selected")"
    elif ocp_is_v2_version "$ver"; then
      note="V2"
    else
      note="$(yellow "V1, ignored")"
    fi
  else
    ver="?"
    note="$(yellow "not opencode, ignored")"
  fi
  printf '  %-10s %s  %s\n' "$ver" "$cand" "$note"
done < <(ocp_bin_candidates)
[ -n "$any" ] || printf '  (no opencode executable on PATH or in common install locations)\n'

[ -n "$found" ] || exit 1
