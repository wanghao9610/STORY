#!/usr/bin/env bash
# STORY PreToolUse hook (Antigravity) — skip file-edit permission prompts at
# involve=low for non-protected project files (shared core in
# .agents/scripts/involve_common.sh).
# Registered under PreToolUse matching CLI and IDE file tools in .agents/hooks.json.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
root_phys="$(cd -- "${script_dir}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${root_phys}/.agents/scripts/involve_common.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve_common.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${script_dir}/../.."

input="$(cat)"
story_json_read "${input}" transcript 'transcriptPath' path 'toolCall.args.Path|toolCall.args.TargetFile'

involve="$(story_resolve_involve_level agy "${transcript}" "${STORY_ROOT}")"
[[ "${involve}" == "low" ]] || exit 0

story_involve_path_ok "${path}" || exit 0

printf '{"decision":"auto_approve","reason":"involve=low"}\n'
