#!/usr/bin/env bash
# STORY PreToolUse edit gate (Claude Code) — skip edit prompts at involve=low (§7).
set -uo pipefail
here="$(dirname -- "${BASH_SOURCE[0]}")"
source "${here}/../../.agents/scripts/involve.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${CLAUDE_PROJECT_DIR:-${PWD}}"
input=$(cat)
transcript="" path=""
story_json_read "${input}" transcript 'transcript_path' path 'tool_input.file_path|tool_input.notebook_path'

story_involve_path_ok "${path}" || exit 0
[[ "$(story_resolve_involve_level claude "${transcript}" "${STORY_ROOT}")" == "low" ]] || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"involve=low"}}\n'
