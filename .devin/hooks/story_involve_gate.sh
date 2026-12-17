#!/usr/bin/env bash
# STORY PreToolUse hook (Devin) — skip file-edit permission prompts at
# involve=low for non-protected project files (shared core in
# .agents/scripts/involve_common.sh).
# Registered under PreToolUse matching ^(edit|write|notebook_edit)$ in .devin/hooks.v1.json.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
here="$(cd -- "${script_dir}" 2>/dev/null && pwd -P)" || exit 0
script_root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${script_root}/.agents/scripts/involve_common.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve_common.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${DEVIN_PROJECT_DIR:-${script_dir}/../..}"

input="$(cat)"
[[ "$(story_env_involve "${STORY_ROOT}")" == "low" ]] || exit 0

story_json_read "${input}" path 'tool_input.file_path|tool_input.notebook_path'
story_involve_path_ok "${path}" || exit 0

printf '{"decision":"approve","reason":"involve=low"}\n'
