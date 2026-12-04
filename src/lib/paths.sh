## Path helpers for ocp

ocp_home() {
  printf '%s' "${OCP_HOME:-$HOME/.config/ocp}"
}

ocp_profiles_dir() {
  printf '%s' "$(ocp_home)/profiles"
}

ocp_profile_dir() {
  printf '%s' "$(ocp_profiles_dir)/$1"
}

ocp_config_dir() {
  printf '%s' "$(ocp_profile_dir "$1")/config"
}

ocp_data_dir() {
  printf '%s' "$(ocp_profile_dir "$1")/data"
}

ocp_state_dir() {
  printf '%s' "$(ocp_data_dir "$1")/state"
}

ocp_manifest() {
  printf '%s' "$(ocp_profile_dir "$1")/profile.env"
}

ocp_env_file() {
  printf '%s' "$(ocp_profile_dir "$1")/env"
}

ocp_config_file() {
  printf '%s' "$(ocp_home)/ocp.json"
}

# OpenCode's own service settings (port, password) for a profile.
ocp_service_config_file() {
  printf '%s' "$(ocp_config_dir "$1")/service.json"
}

# Where a profile's running service registers its URL and PID.
ocp_service_registration_file() {
  printf '%s' "$(ocp_state_dir "$1")/opencode/service.json"
}

# Fingerprint of the env file + WRAPPER the profile's service was started with.
ocp_service_marker_file() {
  printf '%s' "$(ocp_state_dir "$1")/ocp/service.fingerprint"
}

ocp_cache_dir() {
  printf '%s' "${XDG_CACHE_HOME:-$HOME/.cache}/ocp"
}

ocp_profile_exists() {
  [ -d "$(ocp_profile_dir "$1")" ]
}

# Expand a leading ~ to $HOME
ocp_expand() {
  case "$1" in
    "~") printf '%s' "$HOME" ;;
    "~/"*) printf '%s' "$HOME/${1#\~/}" ;;
    *) printf '%s' "$1" ;;
  esac
}
