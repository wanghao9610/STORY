#!/usr/bin/env bash
# STORY PreToolUse hook (Devin) — skip the exec permission prompt at
# involve=low for ordinary commands while keeping red lines and protected
# boundaries prompted (shared core in .agents/scripts/bash_gate.sh).
# Registered under PreToolUse matching ^exec$ in .devin/hooks.v1.json.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
here="$(cd -- "${script_dir}" 2>/dev/null && pwd -P)" || exit 0
script_root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${script_root}/.agents/scripts/bash_gate.sh" || { echo "${0##*/}: cannot load .agents/scripts/bash_gate.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${DEVIN_PROJECT_DIR:-${script_dir}/../..}"

input="$(cat)"
[[ "$(story_env_involve "${STORY_ROOT}")" == "low" ]] || exit 0

story_json_read "${input}" cmd 'tool_input.command'
story_bash_gate_allow "${cmd}" || exit 0

printf '{"decision":"approve","reason":"involve=low (story_bash_gate.sh); red-line commands keep their prompt"}\n'
