#!/usr/bin/env bash
# STORY SessionStart hook (Codex CLI) — inject the project's memory index
# built by .agents/scripts/memory_index.sh (conventions §10).
# Registered under hooks.SessionStart (un-matched, so /clear also runs it) in
# .codex/hooks.json.
set -uo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${root}/.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
source "${root}/.agents/scripts/memory_index.sh" || { echo "${0##*/}: cannot load .agents/scripts/memory_index.sh; run execs/update.sh" >&2; exit 1; }

list=false
[ "${1:-}" = "--list" ] && list=true
${list} || cat >/dev/null 2>&1

story_memory_build "${root}" || exit 0
if ${list}; then
    story_memory_print_list
    exit 0
fi

story_json_context hook SessionStart "${STORY_MEMORY_CTX}"
