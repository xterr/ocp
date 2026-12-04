## Helpers for running opencode under a profile

# Fill OCP_WRAP with the profile's WRAPPER command prefix, tokens substituted.
# Needs the profile's manifest loaded.
ocp_load_wrapper() {
  local w
  OCP_WRAP=()
  [ -n "${WRAPPER:-}" ] || return 0
  w="$WRAPPER"
  w="${w//\{profile_dir\}/$(ocp_profile_dir "$1")}"
  w="${w//\{config_dir\}/$(ocp_config_dir "$1")}"
  w="${w//\{data_dir\}/$(ocp_data_dir "$1")}"
  read -r -a OCP_WRAP <<<"$w"
}

# Set up the current shell to run opencode as a profile: load its manifest and
# wrapper, source its env file, and export its isolation variables (which the
# env file cannot override).
ocp_enter_profile() {
  local envf
  ocp_load_manifest "$1"
  ocp_load_wrapper "$1"
  unset OPENCODE_PASSWORD OPENCODE_SERVER_PASSWORD
  envf="$(ocp_env_file "$1")"
  if [ -f "$envf" ]; then
    set -a
    # shellcheck disable=SC1090
    . "$envf"
    set +a
  fi
  ocp_export_profile_env "$1"
}

# Classify an opencode invocation:
#   client           needs the profile's background service (the TUI, run, auth, ...)
#   service-start    `service start`
#   service-restart  `service restart`
#   direct           manages the service itself, runs without it, or only prints
ocp_launch_mode() {
  local a skip="" first="" second=""
  for a in "$@"; do
    case "$a" in
      -h | --help | -v | --version | --completions | --completions=* | --standalone | --server | --server=*)
        printf 'direct\n'
        return 0
        ;;
    esac
  done
  for a in "$@"; do
    if [ -n "$skip" ]; then
      skip=""
      continue
    fi
    case "$a" in
      --log-level | --session | -s | --prompt) skip=1 ;;
      -*) ;;
      *)
        if [ -z "$first" ]; then
          first="$a"
        else
          second="$a"
          break
        fi
        ;;
    esac
  done
  case "$first" in
    service)
      case "$second" in
        start | restart) printf 'service-%s\n' "$second" ;;
        *) printf 'direct\n' ;;
      esac
      ;;
    serve | debug | upgrade | update | uninstall) printf 'direct\n' ;;
    *) printf 'client\n' ;;
  esac
}
