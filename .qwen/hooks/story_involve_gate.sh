#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# Skip Qwen Code's permission prompt for file edits while the project runs at
# INVOLVE=low (.env, writing workflow conventions §7). Confirmation points
# (conventions §7) are untouched: they are questions a skill asks, not
# permission prompts a hook can answer.
#
# Silence means "no decision", so every other level, every path this declines,
# and a project with no .env fall through to the normal permission flow. INVOLVE
# is read on each call, so editing .env takes effect without a restart.
set -uo pipefail

root="${QWEN_PROJECT_DIR:-${PWD}}"
while [[ "${root}" == *//* ]]; do root="${root//\/\///}"; done
root="${root%/}"

# The payload is read before the level is tested: the runtime writes it to this
# hook's stdin, and a hook that exits without reading leaves that write to fail.
input=$(cat)

env_involve() {
    [ -r "${root}/.env" ] || return 0
    LC_ALL=C awk '
        /^[[:blank:]]*(export[[:blank:]]+)?INVOLVE=/ {
            sub(/^[^=]*=/, "")
            sub(/\r$/, "")
            value = $0
        }
        END {
            q = sprintf("%c", 39)
            if (value ~ ("^(low|\"low\"|" q "low" q ")([[:blank:]]+#[^\r]*)?[[:blank:]]*$")) print "low"
            else if (value ~ ("^(medium|\"medium\"|" q "medium" q ")([[:blank:]]+#[^\r]*)?[[:blank:]]*$")) print "medium"
            else if (value ~ ("^(high|\"high\"|" q "high" q ")([[:blank:]]+#[^\r]*)?[[:blank:]]*$")) print "high"
        }
    ' "${root}/.env"
}

involve="$(env_involve)"
[[ "${involve}" == "low" ]] || exit 0

# The edited path, from edit/write_file (file_path) or notebook_edit
# (notebook_path).
edited_path() { printf '%s' "$input" | story_json_eval 'x=at(r,"tool_input.file_path"); if(type(x)=="null" || !x) x=at(r,"tool_input.notebook_path"); if(type(x)=="string") raw(x)' 2>/dev/null; }

path="$(edited_path)"
while [[ "${path}" == *//* ]]; do path="${path//\/\///}"; done
case "${path}" in
    "${root}"/*) ;;
    *) exit 0 ;;
esac

# Dot-directories at the project root — .git, .qwen, .story, the other tool
# trees — keep their prompt, the way auto-edit mode keeps one for protected
# paths. Their contents are project machinery, not the manuscript, the notes, or
# the milestone files a run is writing. A `..` component keeps its prompt too:
# the root-prefix match above is textual, so without this a path spelled
# `<root>/manus/../..` would read as inside the project while pointing out of it.
#
# So do the thesis's protected records, at every level: the evidence store
# mates/ (AGENTS.md §1 — written only through execs/scpts/import.sh and
# story-evid-curator, whose edits you approve here), the confirmed institutional
# facts in degree/, and received committee feedback in miles/*/feedback/.
case "${path#"${root}"/}" in
    .*|*/..|*/../*) exit 0 ;;
    mates|mates/*|degree|degree/*|miles/*/feedback|miles/*/feedback/*) exit 0 ;;
esac

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"INVOLVE=low"}}\n'
