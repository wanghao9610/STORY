#!/usr/bin/env bash
# STORY session hook (Pi) — print the project's memory index built by
# .agents/scripts/memory_index.sh (conventions §10).
# Wired from .pi/extensions/story-hooks/index.ts.
set -uo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
root="$(cd -- "${here}/../../.." 2>/dev/null && pwd -P)" || exit 0
source "${root}/.agents/scripts/memory_index.sh" || { echo "${0##*/}: cannot load .agents/scripts/memory_index.sh; run execs/update.sh" >&2; exit 1; }

story_memory_build "${root}" || exit 0
if [ "${1:-}" = "--list" ]; then
    story_memory_print_list
    exit 0
fi

printf '%s\n' "${STORY_MEMORY_CTX}"
exit 0
