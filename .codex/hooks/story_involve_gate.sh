#!/usr/bin/env bash
# STORY PermissionRequest hook (Codex CLI) — skip apply_patch approval prompts
# at involve=low for non-protected project files (shared core in
# .agents/scripts/involve_common.sh). Derives the project root from its own
# path and resolves session-level `involve=` tokens from transcript_path.
# Registered under hooks.PermissionRequest matching apply_patch in .codex/hooks.json.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
root_phys="$(cd -- "${script_dir}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${root_phys}/.agents/scripts/involve_common.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve_common.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${script_dir}/../.."

input="$(cat)"
story_json_read "${input}" transcript 'transcript_path' patch 'tool_input.command' cwd 'cwd'

involve="$(story_resolve_involve_level codex "${transcript}" "${STORY_ROOT}")"
[[ "${involve}" == "low" ]] || exit 0

headers="$(printf '%s\n' "${patch}" | grep -E '^\*\*\* (Add|Update|Delete) File: |^\*\*\* Move to: ' || true)"
[[ -n "${headers}" ]] || exit 0
printf '%s\n' "${headers}" | grep -qE '^\*\*\* Delete File: |^\*\*\* Move to: ' && exit 0

cwd_rel=""
cwd_checked=false
while IFS= read -r header; do
    p="${header#*: }"
    p="${p%$'\r'}"
    case "${p}" in
        /*) story_involve_path_ok "${p}" || exit 0 ;;
        *)
            if [[ "${cwd_checked}" != true ]]; then
                cwd_rel="$(story_involve_cwd_rel "${cwd:-${PWD}}")" || exit 0
                cwd_checked=true
            fi
            story_involve_rel_ok "${cwd_rel:+${cwd_rel}/}${p}" || exit 0 ;;
    esac
done <<< "${headers}"

printf '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}\n'
