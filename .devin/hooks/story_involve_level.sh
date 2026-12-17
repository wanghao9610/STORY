#!/usr/bin/env bash
# Resolve the involve level for Devin's permission gates (§7).
# Sourced by story_involve_gate.sh, story_bash_gate.sh, and story_involve_record.sh.
_story_dil_here="$(dirname -- "${BASH_SOURCE[0]}")"
source "${_story_dil_here}/../../.agents/scripts/involve.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve.sh; run execs/update.sh" >&2; exit 1; }

story_devin_prompt_token() { story_involve_prompt_token "$1"; }
story_devin_env_low() { [ "$(story_involve_env_level "$1")" = "low" ]; }
