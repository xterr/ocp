## OpenCode V2 binary discovery
##
## OpenCode V1 and V2 both install an executable named `opencode`, so the first
## one on PATH may be the wrong one. ocp probes candidates with `--version` and
## takes the first V2 (V2 prints "opencode v2.x.y", V1 printed a bare "1.x.y").
## A V1 probe costs ~350ms, so versions are cached per path and re-probed
## whenever the file behind that path changes.

# Identity of the file behind a path: inode, mtime and size. Homebrew pins
# every mtime to 1980, so the inode is what reveals an upgrade there.
ocp_bin_stamp() {
  if stat -c %Y / >/dev/null 2>&1; then
    stat -L -c '%i:%Y:%s' "$1" 2>/dev/null
  else
    stat -L -f '%i:%m:%z' "$1" 2>/dev/null
  fi
}

ocp_bin_cache_file() {
  printf '%s' "$(ocp_cache_dir)/opencode-versions"
}

# Print the version an opencode executable reports (e.g. 2.4.4), or fail.
ocp_bin_version() {
  local bin="$1" stamp cache s v p out ver
  [ -f "$bin" ] && [ -x "$bin" ] || return 1
  stamp="$(ocp_bin_stamp "$bin")" || return 1
  cache="$(ocp_bin_cache_file)"
  if [ -f "$cache" ]; then
    while IFS=$'\t' read -r s v p; do
      if [ "$p" = "$bin" ] && [ "$s" = "$stamp" ]; then
        printf '%s\n' "$v"
        return 0
      fi
    done <"$cache"
  fi

  out="$("$bin" --version </dev/null 2>/dev/null | head -n1)" || true
  ver="${out#opencode }"
  ver="${ver#v}"
  case "$ver" in
    [0-9]*.*) ;;
    *) return 1 ;;
  esac

  if mkdir -p "$(dirname "$cache")" 2>/dev/null; then
    {
      if [ -f "$cache" ]; then
        awk -F'\t' -v p="$bin" '$3 != p' "$cache"
      fi
      printf '%s\t%s\t%s\n' "$stamp" "$ver" "$bin"
    } >"$cache.$$" 2>/dev/null && mv "$cache.$$" "$cache" 2>/dev/null
    rm -f "$cache.$$" 2>/dev/null
  fi
  printf '%s\n' "$ver"
}

ocp_is_v2_version() {
  [ "${1%%.*}" -ge 2 ] 2>/dev/null
}

# Every executable named `opencode` on PATH, then in common install locations
# that may not be on PATH, without duplicates.
ocp_bin_candidates() {
  local d seen=":"
  local -a dirs=()
  IFS=':' read -r -a dirs <<<"${PATH:-}"
  dirs+=(/opt/homebrew/bin /usr/local/bin "$HOME/.opencode/bin" "$HOME/.local/bin" "$HOME/.bun/bin")
  for d in "${dirs[@]}"; do
    case "$d" in
      /*) ;;
      *) continue ;;
    esac
    case "$seen" in
      *":$d:"*) continue ;;
    esac
    seen="$seen$d:"
    if [ -f "$d/opencode" ] && [ -x "$d/opencode" ]; then
      printf '%s\n' "$d/opencode"
    fi
  done
  return 0
}

# Resolve the OpenCode V2 binary: $OCP_OPENCODE_BIN, then `opencodeBin` in
# ocp.json, then discovery. Sets OCP_BIN, OCP_BIN_VERSION and OCP_BIN_SOURCE;
# on failure sets OCP_BIN_ERROR and returns 1.
ocp_find_bin() {
  local want="" src="" cand ver
  OCP_BIN="" OCP_BIN_VERSION="" OCP_BIN_SOURCE="" OCP_BIN_ERROR=""

  if [ -n "${OCP_PINNED:-}" ]; then
    want="$OCP_PINNED"
    src="parent ocp"
  elif [ -n "${OCP_OPENCODE_BIN:-}" ]; then
    want="$OCP_OPENCODE_BIN"
    src="env:OCP_OPENCODE_BIN"
  elif want="$(ocp_config_bin)"; then
    src="ocp.json"
  fi

  if [ -n "$want" ]; then
    want="$(ocp_expand "$want")"
    case "$want" in
      */*) ;;
      *) want="$(command -v "$want" 2>/dev/null || printf '%s' "$want")" ;;
    esac
    if ! ver="$(ocp_bin_version "$want")"; then
      OCP_BIN_ERROR="$want (from $src) is not an opencode executable"
      return 1
    fi
    if ! ocp_is_v2_version "$ver"; then
      OCP_BIN_ERROR="$want (from $src) is opencode $ver, but ocp needs OpenCode V2"
      return 1
    fi
    OCP_BIN="$want" OCP_BIN_VERSION="$ver" OCP_BIN_SOURCE="$src"
    return 0
  fi

  while IFS= read -r cand; do
    ver="$(ocp_bin_version "$cand")" || continue
    ocp_is_v2_version "$ver" || continue
    OCP_BIN="$cand" OCP_BIN_VERSION="$ver" OCP_BIN_SOURCE="discovered"
    return 0
  done < <(ocp_bin_candidates)

  OCP_BIN_ERROR="no OpenCode V2 binary found on PATH or in common install locations"
  return 1
}

# Resolve the binary once per process; later callers reuse it even after the
# environment changed (see ocp_use_service_base_env).
ocp_require_bin() {
  [ -n "${OCP_BIN:-}" ] && return 0
  ocp_find_bin && return 0
  ocp_die "$OCP_BIN_ERROR. Install OpenCode V2, or point ocp at it with 'ocp bin <path>' (or OCP_OPENCODE_BIN)."
}
