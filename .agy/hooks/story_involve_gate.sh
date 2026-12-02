#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# Skip Antigravity's permission prompt for file edits while the run resolves to
# involve=low — from the session's most recent /story* invocation token, falling
# back to INVOLVE in .env (writing workflow conventions §7). Confirmation points
# (conventions §7) are untouched: they are questions a skill asks, not
# permission prompts a hook can answer.
#
# Registered under PreToolUse matching Antigravity's CLI and IDE file tools
# (write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content)
# in .agents/hooks.json pointing to .agy/hooks/story_involve_gate.sh.
set -uo pipefail

root_logical="$(cd -- "$(dirname -- "$0")/../.." 2>/dev/null && pwd)" || exit 0
root_physical="$(cd -- "$(dirname -- "$0")/../.." 2>/dev/null && pwd -P)" || exit 0
while [[ "${root_logical}" == *//* ]]; do root_logical="${root_logical//\/\///}"; done
while [[ "${root_physical}" == *//* ]]; do root_physical="${root_physical//\/\///}"; done
root_logical="${root_logical%/}"
root_physical="${root_physical%/}"
root="${root_physical}"

input=$(cat)

involve_token() { # $1 = STORY command args text -> low / medium / high / empty
    local word token="" words
    read -ra words <<< "$1"
    for word in "${words[@]+"${words[@]}"}"; do
        case "${word}" in
            involve=low|involve=medium|involve=high) token="${word#involve=}" ;;
        esac
    done
    printf '%s' "${token}"
}

resolve_involve() {
    local transcript args level
    transcript="$(printf '%s' "$input" | story_json_field 'transcriptPath' 2>/dev/null)"
    if [[ -n "${transcript}" && -r "${transcript}" ]]; then
        args="$(story_json_invocations agy < "${transcript}" 2>/dev/null)"
        if [[ -n "${args}" ]]; then
            level="$(involve_token "${args}")"
            [[ -n "${level}" ]] && { printf '%s' "${level}"; return 0; }
        fi
    fi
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

involve="$(resolve_involve)"
[[ "${involve}" == "low" ]] || exit 0

# Antigravity CLI file tools pass Path; Antigravity IDE/App tools pass TargetFile.
edited_path() { printf '%s' "$input" | story_json_eval 'x=at(r,"toolCall.args.Path"); if(type(x)!="string") x=at(r,"toolCall.args.TargetFile"); if(type(x)=="string") raw(x)' 2>/dev/null; }

path="$(edited_path)"
while [[ "${path}" == *//* ]]; do path="${path//\/\///}"; done
case "${path}" in
    "${root_physical}"/*) path="${root}/${path#"${root_physical}"/}" ;;
    "${root_logical}"/*) path="${root}/${path#"${root_logical}"/}" ;;
    *) exit 0 ;;
esac

# Dot-directories at the project root — .git, .agy, .story, the other tool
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

printf '{"decision":"auto_approve","reason":"involve=low"}\n'
