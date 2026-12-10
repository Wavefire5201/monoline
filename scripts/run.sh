#!/bin/sh
# Kept for configs that start monoline by this path; bin/monoline is the entry point.
exec "$(dirname "$(readlink -f "$0")")/../bin/monoline" "$@"
