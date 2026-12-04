enable_auto_colors

# The shell integration passes the shell's startup environment in OCP_BASE_ENV,
# and an ocp that spawns another (to start a background service) passes the
# binary it resolved in OCP_PINNED_BIN. Keep both in unexported variables so no
# child process inherits them.
OCP_SNAPSHOT="${OCP_BASE_ENV:-}"
OCP_PINNED="${OCP_PINNED_BIN:-}"
unset OCP_BASE_ENV OCP_PINNED_BIN
