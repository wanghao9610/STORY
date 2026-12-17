#!/usr/bin/env bash
# STORY PreToolUse hook (Qwen Code) — skip file-edit permission prompts at
# involve=low for non-protected project files, honoring session-level
# `involve=` tokens from transcript_path (shared core in
# .agents/scripts/involve_common.sh).
# Registered under hooks.PreToolUse matching edit|write_file|notebook_edit in .qwen/settings.json.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
here="$(cd -- "${script_dir}" 2>/dev/null && pwd -P)" || exit 0
script_root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${script_root}/.agents/scripts/involve_common.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve_common.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${QWEN_PROJECT_DIR:-${script_dir}/../..}"

input="$(cat)"
story_json_read "${input}" transcript 'transcript_path' path 'tool_input.file_path|tool_input.notebook_path'

involve="$(story_resolve_involve_level qwen "${transcript}" "${STORY_ROOT}")"
[[ "${involve}" == "low" ]] || exit 0

story_involve_path_ok "${path}" || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"involve=low"}}\n'
