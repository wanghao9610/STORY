#!/usr/bin/env bash
# STORY PreToolUse edit gate (Antigravity) — skip file-edit prompts at involve=low (§7).
# Registered in .agents/hooks.json matching Antigravity CLI and IDE file tools.
set -uo pipefail
here="$(dirname -- "${BASH_SOURCE[0]}")"
source "${here}/../../.agents/scripts/involve.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve.sh; run execs/update.sh" >&2; exit 0; }

story_involve_init_root "${here}/../.."
input=$(cat)
transcript="" path=""
story_json_read "${input}" transcript 'transcriptPath' path 'toolCall.args.Path|toolCall.args.TargetFile'

story_involve_path_ok "${path}" || exit 0
[[ "$(story_resolve_involve_level agy "${transcript}" "${STORY_ROOT}")" == "low" ]] || exit 0

printf '{"decision":"auto_approve","reason":"involve=low"}\n'
