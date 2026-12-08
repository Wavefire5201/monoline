#!/bin/sh
# Starts hairline: run.sh [qs args]. Use this rather than bare `qs -p` (Hyprland exec-once, try.sh, tests).
# qs links jemalloc, whose per-thread arenas keep freed pages until that arena allocates again, so
# launcher memory piled up in idle arenas: one arena is 78 vs 113 MB idle, ~120 vs 175-200 MB after
# the launcher. It has to be in the environment at exec; a `pragma Env` is applied after jemalloc reads it.
export MALLOC_CONF="${MALLOC_CONF:-narenas:1}"
exec qs -p "$(dirname "$(dirname "$(readlink -f "$0")")")" "$@"
