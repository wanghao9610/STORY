#!/usr/bin/env bash
# Resolve the involvement level for Claude Code gate hooks from the session's
# latest typed STORY command (and any Skill dispatch that raises it), falling
# back to .env INVOLVE (shared core in .agents/scripts/involve_common.sh).
# Sourced by .claude/hooks/story_involve_gate.sh and .claude/hooks/story_bash_gate.sh.
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/involve_common.sh" || { echo "${0##*/}: cannot load .agents/scripts/involve_common.sh; run execs/update.sh" >&2; exit 1; }

story_involve_level_for_transcript() { # $1 = transcript path, $2 = project root
    story_resolve_involve_level claude "$1" "$2"
}

story_involve_level() { # $1 = hook payload JSON, $2 = project root
    local transcript=""
    transcript="$(printf '%s' "$1" | story_json_field transcript_path 2>/dev/null || true)"
    story_resolve_involve_level claude "${transcript}" "$2"
}
