## Minimal JSON readers for the flat files ocp touches (ocp.json and
## OpenCode's service.json files). Targeted sed matches keep ocp free of jq.

# ocp_json_get_string <file> <key>: first string value for <key>.
ocp_json_get_string() {
  local file="$1" key="$2" val
  [ -f "$file" ] || return 1
  val="$(sed -n "s/.*\"$key\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$file" | head -n1)"
  [ -n "$val" ] || return 1
  printf '%s\n' "$val"
}

# ocp_json_get_number <file> <key>: first integer value for <key>.
ocp_json_get_number() {
  local file="$1" key="$2" val
  [ -f "$file" ] || return 1
  val="$(sed -n "s/.*\"$key\"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p" "$file" | head -n1)"
  [ -n "$val" ] || return 1
  printf '%s\n' "$val"
}
