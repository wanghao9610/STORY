#!/usr/bin/env bash
# STORY PreToolUse edit gate (Devin) — skip file-edit prompts at involve=low (§7).
# Registered in .devin/hooks.v1.json matching ^(edit|write|notebook_edit)$.
set -uo pipefail
here="$(dirname -- "${BASH_SOURCE[0]}")"
source "${here}/story_involve_level.sh" || exit 0

story_involve_init_root "${DEVIN_PROJECT_DIR:-${PWD}}"
input=$(cat)
sid="" path=""
story_json_read "${input}" sid 'session_id' path 'tool_input.file_path|tool_input.notebook_path'

story_involve_path_ok "${path}" || exit 0
story_devin_involve_low "${STORY_ROOT}" "${sid}" || exit 0

printf '{"decision":"approve","reason":"involve=low"}\n'
