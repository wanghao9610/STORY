#!/usr/bin/env bash
# STORY beforeShellExecution hook (Cursor) — decline git commands that violate
# the STORY git safety policy (shared core in .agents/scripts/commit_guard.sh).
# Registered under hooks.beforeShellExecution in .cursor/hooks.json.
set -uo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${root}/.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
source "${root}/.agents/scripts/commit_guard.sh" || { echo "${0##*/}: cannot load .agents/scripts/commit_guard.sh; run execs/update.sh" >&2; exit 1; }

input="$(cat)"
case "${input}" in
    *git*|*'\u'*) ;;
    *) exit 0 ;;
esac

story_json_read "${input}" cmd 'command' cwd 'cwd'

story_guard_deny() { # $1 = one-line reason
    local reason="$1 (declined by .cursor/hooks/story_commit_guard.sh — hand it to the user to run)"
    printf '{"permission":"deny","user_message":"%s","agent_message":"%s"}\n' "${reason}" "${reason}"
    exit 2
}

story_commit_guard_run "${root}" "${cmd}" "${cwd}"
exit 0
