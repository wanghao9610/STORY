#!/usr/bin/env bash
# STORY PreToolUse hook (Claude Code) — skip file-edit permission prompts at
# involve=low for non-protected project files (shared core in
# .agents/scripts/involve_common.sh).
# Registered under hooks.PreToolUse matching Edit|Write|NotebookEdit.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
here="$(cd -- "${script_dir}" 2>/dev/null && pwd -P)" || exit 0
script_root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${script_root}/.agents/scripts/involve_common.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve_common.sh; run execs/update.sh" >&2; exit 1; }
source "${here}/story_involve_level.sh" || { echo "${0##*/}: cannot load story_involve_level.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${CLAUDE_PROJECT_DIR:-${script_dir}/../..}"

input="$(cat)"
story_json_read "${input}" transcript 'transcript_path' path 'tool_input.file_path|tool_input.notebook_path'

involve="$(story_involve_level_for_transcript "${transcript}" "${STORY_ROOT}")"
[[ "${involve}" == "low" ]] || exit 0

story_involve_path_ok "${path}" || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"involve=low"}}\n'
