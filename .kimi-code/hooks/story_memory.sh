#!/usr/bin/env bash
# STORY UserPromptSubmit hook (Kimi Code) — inject the project's memory index
# once per session (shared indexer in .agents/scripts/memory_index.sh).
# Dedup markers are isolated by UID and project-path hash, and checked before
# scanning .story/memory/ so turns 2..N exit in O(1).
set -uo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${root}/.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
source "${root}/.agents/scripts/memory_index.sh" || { echo "${0##*/}: cannot load .agents/scripts/memory_index.sh; run execs/update.sh" >&2; exit 1; }

if [ "${1:-}" = "--list" ]; then
    story_memory_build "${root}" || exit 0
    story_memory_print_list
    exit 0
fi

input="$(cat)"
sid="$(printf '%s' "${input}" | story_json_field session_id 2>/dev/null || true)"
marker=""
if [ -n "${sid}" ]; then
    sid="${sid//[^A-Za-z0-9._-]/_}"
    uid="${UID:-$(id -u 2>/dev/null || printf 0)}"
    proj_hash="$(printf '%s' "${root}" | cksum 2>/dev/null | awk '{print $1}' || true)"
    [ -n "${proj_hash}" ] || proj_hash="0"
    marker_dir="${TMPDIR:-/tmp}/story_kimi_${uid}"
    mkdir -p -m 700 "${marker_dir}" 2>/dev/null || true
    if [ -d "${marker_dir}" ] && [ ! -L "${marker_dir}" ] && [ -O "${marker_dir}" ]; then
        marker="${marker_dir}/memory_${proj_hash}_${sid}"
        [ -e "${marker}" ] && exit 0
    fi
fi

# Nothing to say — and no marker written, so the first memory recorded later in
# this session is still injected on the next prompt.
story_memory_build "${root}" || exit 0
[ -n "${marker}" ] && { : > "${marker}" 2>/dev/null || true; }

printf '%s\n' "${STORY_MEMORY_CTX}"
exit 0
