#!/usr/bin/env bash
# STORY tool_call hook (Pi) — decline git commands that violate the STORY git
# safety policy (shared core in .agents/scripts/commit_guard.sh).
# Wired from .pi/extensions/story-hooks/index.ts with (command, ctx.cwd).
set -uo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
root="$(cd -- "${here}/../../.." 2>/dev/null && pwd -P)" || exit 0
source "${root}/.agents/scripts/commit_guard.sh" || { echo "${0##*/}: cannot load .agents/scripts/commit_guard.sh; run execs/update.sh" >&2; exit 1; }

cmd="${1:-}"
cwd="${2:-}"
case "${cmd}" in
    *git*) ;;
    *) exit 0 ;;
esac

story_guard_deny() { # $1 = one-line reason
    printf '%s (declined by .pi/extensions/story-hooks/story_commit_guard.sh — hand it to the user to run)\n' "$1"
    exit 1
}

story_commit_guard_run "${root}" "${cmd}" "${cwd}"
exit 0
