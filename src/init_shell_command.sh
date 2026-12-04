cmd="${args[--command]:-opencode}"
shell="${args[--shell]:-}"
[ -n "$shell" ] || shell="$(basename "${SHELL:-}")"

profiles=()
if [ -n "${args[--per-profile-aliases]}" ]; then
  root="$(ocp_profiles_dir)"
  if [ -d "$root" ]; then
    for d in "$root"/*/; do
      [ -d "$d" ] || continue
      profiles+=("$(basename "$d")")
    done
  fi
fi

# The snapshot of the shell's environment, taken when this snippet is
# evaluated, becomes the environment of every background service ocp starts
# from this shell. It stays in an unexported shell variable and reaches ocp
# only as a prefix assignment, never as a command-line argument.
printf '# >>> ocp shell integration >>>\n'
printf '# Keep this last in your rc: it snapshots the environment for ocp-started services.\n'

case "$shell" in
  fish)
    printf 'set -g _ocp_base_env (command env -0 2>/dev/null | command base64 | string join "")\n'
    printf 'function ocp; OCP_BASE_ENV=$_ocp_base_env command ocp $argv; end\n'
    printf 'function %s; OCP_BASE_ENV=$_ocp_base_env command ocp launch -- $argv; end\n' "$cmd"
    if [ -z "${args[--no-chpwd]}" ]; then
      printf 'function _ocp_chpwd --on-variable PWD; set -gx OCP_ACTIVE_PROFILE (command ocp resolve --quiet 2>/dev/null); end\n'
      printf '_ocp_chpwd\n'
    fi
    if [ "${#profiles[@]}" -gt 0 ]; then
      for n in "${profiles[@]}"; do
        printf 'function %s-%s; OCP_BASE_ENV=$_ocp_base_env command ocp launch -p %s -- $argv; end\n' "$cmd" "$n" "$n"
      done
    fi
    ;;
  *)
    printf '_OCP_BASE_ENV="$(command env -0 2>/dev/null | command base64 | command tr -d '"'"'\\n'"'"')"\n'
    printf 'ocp() { OCP_BASE_ENV="$_OCP_BASE_ENV" command ocp "$@"; }\n'
    printf '%s() { OCP_BASE_ENV="$_OCP_BASE_ENV" command ocp launch -- "$@"; }\n' "$cmd"
    if [ -z "${args[--no-chpwd]}" ]; then
      case "$shell" in
        bash)
          printf '_ocp_chpwd() { [ "$PWD" = "${_OCP_LAST_PWD:-}" ] && return; _OCP_LAST_PWD="$PWD"; export OCP_ACTIVE_PROFILE="$(command ocp resolve --quiet 2>/dev/null)"; }\n'
          printf 'case "${PROMPT_COMMAND:-}" in *_ocp_chpwd*) ;; *) PROMPT_COMMAND="_ocp_chpwd${PROMPT_COMMAND:+;$PROMPT_COMMAND}" ;; esac\n'
          printf '_ocp_chpwd\n'
          ;;
        zsh)
          printf '_ocp_chpwd() { export OCP_ACTIVE_PROFILE="$(command ocp resolve --quiet 2>/dev/null)"; }\n'
          printf 'autoload -Uz add-zsh-hook 2>/dev/null && add-zsh-hook chpwd _ocp_chpwd\n'
          printf '_ocp_chpwd\n'
          ;;
      esac
    fi
    if [ "${#profiles[@]}" -gt 0 ]; then
      for n in "${profiles[@]}"; do
        printf '%s-%s() { OCP_BASE_ENV="$_OCP_BASE_ENV" command ocp launch -p %s -- "$@"; }\n' "$cmd" "$n" "$n"
      done
    fi
    ;;
esac

printf '# <<< ocp shell integration <<<\n'
