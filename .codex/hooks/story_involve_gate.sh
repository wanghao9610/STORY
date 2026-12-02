#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# STORY PermissionRequest hook (Codex CLI) — skip the approval prompt for a file
# edit while the project runs at INVOLVE=low (.env, writing workflow conventions
# §7). Confirmation points (conventions §7) are untouched: they are questions a
# skill asks, not prompts a hook can answer.
#
# Codex's counterpart to Claude's PreToolUse gate, written to Codex's own shapes.
# PermissionRequest is the event that fires just before the CLI waits on the
# user, and it is the one that takes decision.behavior; PreToolUse also documents
# an allow, but a released codex-cli rejected it, so approval goes through the
# event built for it. Registered under hooks.PermissionRequest in
# .codex/hooks.json, matching apply_patch. Codex offers no project-directory
# variable and runs hooks with the session cwd as their working directory, which
# is the project root a skill also runs in.
#
# Silence means "no decision", so every other level, every patch this declines,
# and a project with no .env fall through to the normal approval prompt.
set -uo pipefail

root="${PWD}"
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

# apply_patch arrives as the shell command that carries the patch envelope, so
# the paths are the envelope's own headers rather than a field. Decoded through
# .agents/scripts/json.sh so multi-line JSON strings stay intact.
patch_text() { printf '%s' "$input" | story_json_field tool_input.command 2>/dev/null; }

# Every path the patch names must sit in the project, outside the dot-directories
# at its root — .git, .codex, .story, the other tool trees — whose contents are
# project machinery rather than the manuscript, the notes, or the milestone files a
# run is writing. It must also sit outside the thesis's protected records, which
# keep their prompt at every level: the evidence store mates/ (AGENTS.md §1 —
# written only through execs/scpts/import.sh and story-evid-curator, whose edits
# you approve here), the confirmed institutional facts in degree/, and received
# committee feedback in miles/*/feedback/.
path_ok() { # $1 = path as the header writes it, relative to cwd or absolute
    local p="$1" rel
    while [[ "${p}" == *//* ]]; do p="${p//\/\///}"; done
    rel="${p}"
    case "${p}" in
        /*) case "${p}" in
                "${root}"/*) rel="${p#"${root}"/}" ;;
                *) return 1 ;;
            esac ;;
    esac
    case "${rel}" in
        .*|*/..|*/../*) return 1 ;;
        mates|mates/*|degree|degree/*|miles/*/feedback|miles/*/feedback/*) return 1 ;;
    esac
    return 0
}

headers="$(patch_text | grep -E '^\*\*\* (Add|Update|Delete) File: |^\*\*\* Move to: ')"

# No envelope, no decision. A Bash command reaching this hook by a mis-set
# matcher carries no headers either, so it declines rather than admitting a shell
# command through the gate meant for edits.
[[ -n "${headers}" ]] || exit 0

# The gate covers what Claude's covers: files added and files updated. A patch
# that deletes or renames keeps its prompt, deletion being asked at every level.
printf '%s\n' "${headers}" | grep -qE '^\*\*\* Delete File: |^\*\*\* Move to: ' && exit 0

while IFS= read -r header; do
    path_ok "${header#*: }" || exit 0
done <<< "${headers}"

printf '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}\n'
