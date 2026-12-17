#!/usr/bin/env bash
# STORY UserPromptSubmit hook (Devin) — record the typed STORY command's involve= token per session (§7).
set -uo pipefail
here="$(dirname -- "${BASH_SOURCE[0]}")"
source "${here}/story_involve_level.sh" || exit 0

input=$(cat)
prompt="" sid=""
story_json_read "${input}" prompt 'prompt' sid 'session_id'

token="$(story_devin_prompt_token "${prompt}")" || exit 0
state="$(story_devin_state_file "${sid}")" || exit 0
story_state_write_line "${state}" "${token}" || true
exit 0
