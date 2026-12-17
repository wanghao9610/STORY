#!/usr/bin/env bash
# STORY PreToolUse hook (Claude Code) — skip the Bash permission prompt at
# involve=low for ordinary commands while keeping red lines and protected
# boundaries prompted (shared core in .agents/scripts/bash_gate.sh).
# Registered under hooks.PreToolUse matching Bash in .claude/settings.json.
set -uo pipefail

script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
here="$(cd -- "${script_dir}" 2>/dev/null && pwd -P)" || exit 0
script_root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${script_root}/.agents/scripts/bash_gate.sh" || { echo "${0##*/}: cannot load .agents/scripts/bash_gate.sh; run execs/update.sh" >&2; exit 1; }
source "${here}/story_involve_level.sh" || { echo "${0##*/}: cannot load story_involve_level.sh; run execs/update.sh" >&2; exit 1; }

story_involve_init_root "${CLAUDE_PROJECT_DIR:-${script_dir}/../..}"

input="$(cat)"
story_json_read "${input}" transcript 'transcript_path' cmd 'tool_input.command'

involve="$(story_involve_level_for_transcript "${transcript}" "${STORY_ROOT}")"
[[ "${involve}" == "low" ]] || exit 0

story_bash_gate_allow "${cmd}" || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"involve=low (story_bash_gate.sh); red-line commands keep their prompt"}}\n'
