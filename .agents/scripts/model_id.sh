#!/usr/bin/env bash
# Shared core for STORY's model_id provenance hooks across all 9 harnesses
# (conventions §7). Sourced by each harness's thin story_model_id.sh adapter.
# Entrypoint: story_model_id_run <root> <harness> [args...]
#   harness: agy | claude | codex | cursor | devin | dsh | kimi-code | pi | qwen
# Requires Bash 3.2 and POSIX awk (zero jq/Python/Perl dependency).

if declare -F story_model_id_run >/dev/null 2>&1; then
    return 0 2>/dev/null || exit 0
fi

_story_mid_dir="${BASH_SOURCE[0]}"
case "${_story_mid_dir}" in */*) _story_mid_dir="${_story_mid_dir%/*}" ;; *) _story_mid_dir=. ;; esac

# Domain configuration for STORY.
STORY_MODEL_ID_CONVENTIONS="${STORY_MODEL_ID_CONVENTIONS:-writing-workflow-conventions section 7}"

story__mid_load_json() {
    # shellcheck source=json.sh
    source "${_story_mid_dir}/json.sh" || {
        echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2
        exit 1
    }
}

# Print the resolved model id from a Codex rollout, preserving a richer matching
# session suffix (e.g. gpt-5-mini[1m] over gpt-5-mini) when requested.
story__mid_resolve_codex() { # $1 = transcript, $2 = session_model
    local transcript="${1:-}" session_model="${2:-}" resolved=""
    story__mid_load_json
    if [ -n "${transcript}" ] && [ -r "${transcript}" ]; then
        resolved="$(story_json_models codex < "${transcript}" 2>/dev/null || true)"
    fi
    if [ -z "${resolved}" ]; then
        [ -n "${session_model}" ] && [ "${session_model}" != "auto" ] && printf '%s\n' "${session_model}"
        return 0
    fi
    case "${session_model}" in
        "${resolved}"|"${resolved}["*) printf '%s\n' "${session_model}" ;;
        *) printf '%s\n' "${resolved}" ;;
    esac
}

# Pluggable artifact resolver for Codex `--check` (no-op in STORY).
if ! declare -F story__model_id_resolve_artifact >/dev/null 2>&1; then
    story__model_id_resolve_artifact() { return 0; }
fi

# Codex `--check <artifact> <transcript_path> <session_model>`.
story__mid_codex_check() { # $@ = args starting at --check
    if [ "$#" -ne 4 ]; then
        printf '%s\n' "usage: $0 --check <artifact> <transcript_path> <session_model>" >&2
        return 2
    fi
    local artifact="$2" transcript="$3" session_model="$4" expected actual
    if [ ! -r "${artifact}" ]; then
        printf '%s\n' "story_model_id.sh: cannot read artifact: ${artifact}" >&2
        return 1
    fi
    story__model_id_resolve_artifact "${artifact}" || return 1

    expected="$(story__mid_resolve_codex "${transcript}" "${session_model}")"
    [ -n "${expected}" ] || expected="unrecorded"

    # STORY records model_id as a YAML frontmatter key (a .story/memory/ entry;
    # writing-workflow-conventions section 10), and also accepts an HTML header
    # comment marker, a line-1 header marker, or a `- **model_id**:` Markdown
    # key. Read only the header area so prose cannot masquerade as metadata.
    actual="$(LC_ALL=C awk '
function first_token(value) {
  sub(/^[[:space:]<"\047`]+/, "", value)
  sub(/([[:space:]]|-->|）|。|，|；|[>"\047`),;]).*$/, "", value)
  sub(/\.+$/, "", value)
  return value
}
{ sub(/\r$/, "") }
NR > 40 { exit }
/^[[:space:]]*model_id[[:space:]]*:/ {
  line = $0
  sub(/^[[:space:]]*model_id[[:space:]]*:[[:space:]]*/, "", line)
  print first_token(line)
  exit
}
NR == 1 && /model_id[[:space:]]*:/ {
  line = $0
  sub(/^.*model_id[[:space:]]*:[[:space:]]*/, "", line)
  print first_token(line)
  exit
}
/<!--/ { in_comment = 1 }
in_comment && /model_id[[:space:]]*:/ {
  line = $0
  sub(/^.*model_id[[:space:]]*:[[:space:]]*/, "", line)
  print first_token(line)
  exit
}
/-->/ { in_comment = 0 }
/^[[:space:]]*-[[:space:]]+\*\*model_id\*\*[[:space:]]*:/ {
  line = $0
  sub(/^[^:]*:[[:space:]]*/, "", line)
  print first_token(line)
  exit
}
' "${artifact}")"

    if [ "${actual}" != "${expected}" ]; then
        [ -n "${actual}" ] || actual="<missing>"
        printf '%s\n' "story_model_id.sh: model_id mismatch in ${artifact}: expected '${expected}', found '${actual}'" >&2
        return 1
    fi
    return 0
}

# Atomically deduplicate Kimi Code's UserPromptSubmit model_id injection per
# (UID, project-path hash, session_id) with 7-day stale marker cleanup.
# Returns 1 when already emitted for this session/project, 0 when it should emit.
story__mid_kimi_dedup() { # $1 = root, $2 = raw stdin payload
    local root="$1" input="$2" sid uid proj_hash marker_dir marker tmp=""
    sid="$(printf '%s' "${input}" | story_json_field session_id 2>/dev/null | LC_ALL=C tr -cd 'A-Za-z0-9._-')"
    case "${sid}" in
        ''|.|..) return 0 ;;
    esac
    uid="${UID:-$(id -u 2>/dev/null || printf 0)}"
    proj_hash="$(printf '%s' "${root}" | cksum 2>/dev/null | awk '{print $1}' || true)"
    [ -n "${proj_hash}" ] || proj_hash="0"
    marker_dir="${TMPDIR:-/tmp}/story-kimi-${uid}"
    marker="${marker_dir}/model_id_${proj_hash}_${sid}"
    if [ -d "${marker_dir}" ] && [ -O "${marker_dir}" ] && [ ! -L "${marker_dir}" ]; then
        if [ -f "${marker}" ] && [ -O "${marker}" ] && [ ! -L "${marker}" ]; then
            return 1
        fi
    fi
    if mkdir -p "${marker_dir}" 2>/dev/null && chmod 700 "${marker_dir}" 2>/dev/null && \
       [ -d "${marker_dir}" ] && [ -O "${marker_dir}" ] && [ ! -L "${marker_dir}" ]; then
        tmp="$(mktemp "${marker_dir}/.tmp.XXXXXX" 2>/dev/null)" || tmp=""
        if [ -n "${tmp}" ]; then
            chmod 600 "${tmp}" 2>/dev/null || true
            mv -f -- "${tmp}" "${marker}" 2>/dev/null || rm -f -- "${tmp}" 2>/dev/null || true
        fi
        find "${marker_dir}" -maxdepth 1 -type f -mtime +7 -exec rm -f -- {} + 2>/dev/null || true
    fi
    return 0
}

# Unified entrypoint for all 9 harnesses.
# Usage: story_model_id_run <root> <harness> [args...]
story_model_id_run() {
    local root="$1" harness="$2"
    shift 2
    local conv="${STORY_MODEL_ID_CONVENTIONS}"
    local target_desc="a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; ${conv})"
    local input="" model="" concrete_model="" transcript="" resolved="" found="" delegate=""
    local session_id="" agent_id="" agent_transcript="" self=""
    local transcript_arg="" model_arg="" agent_arg="" ctx="" cfg=""

    case "${harness}" in
        pi)
            model="${1:-}"
            if [ -n "${model}" ]; then
                printf '%s\n' "STORY provenance: this Pi run's runtime-reported model id is ${model}. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If the model changes mid-session, a new line like this one arrives with the new id — the last one you were given is the one writing."
            else
                printf '%s\n' "STORY provenance: Pi reported no model id for this run. When you write ${target_desc}, copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
            fi
            return 0
            ;;

        agy)
            story__mid_load_json
            if [ "${1:-}" = "--resolve" ]; then
                transcript="${2:-}"
                model="${3:-}"
                if [ -n "${transcript}" ] && [ -r "${transcript}" ]; then
                    resolved="$(story_json_models agy < "${transcript}" 2>/dev/null || true)"
                fi
                if [ -n "${resolved}" ]; then
                    printf '%s\n' "${resolved}"
                elif [ -n "${model}" ] && [ "${model}" != "auto" ]; then
                    printf '%s\n' "${model}"
                fi
                return 0
            fi
            input="$(cat)"
            story_json_read "${input}" model 'modelName' transcript 'transcriptPath'
            if [ -n "${model}" ] && [ "${model}" != "auto" ]; then
                concrete_model="${model}"
            fi
            self=".agy/hooks/story_model_id.sh"
            printf -v transcript_arg '%q' "${transcript}"
            printf -v model_arg '%q' "${concrete_model}"
            if [ -n "${transcript}" ]; then
                ctx="STORY provenance: read this session's model id when you record it, not from memory — the runtime states it at session start only, and switching models changes it afterwards without firing a hook. Before you write ${target_desc}, run: bash ${self} --resolve ${transcript_arg}${concrete_model:+ ${model_arg}} — then copy what it prints verbatim. If it prints nothing, copy the model id this session's own context states outright; write 'unrecorded' only when none is stated, and do not guess."
            elif [ -n "${concrete_model}" ]; then
                ctx="STORY provenance: this session's runtime-reported model id is ${concrete_model}, and the runtime named no transcript to check it against later. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
            else
                ctx="STORY provenance: the SessionStart payload carried no concrete model id for this session (modelName=${model:-unset}) and named no transcript to recover it from. When you write ${target_desc}, copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
            fi
            story_json_context agy SessionStart "${ctx}"
            ;;

        claude)
            story__mid_load_json
            if [ "${1:-}" = "--resolve" ]; then
                transcript="${2:-}"
                model="${3:-}"
                if [ -n "${transcript}" ] && [ ! -r "${transcript}" ]; then
                    case "${transcript}" in
                        */subagents/agent-*.jsonl)
                            found="$(find "$(dirname -- "${transcript}")" -type f \
                                -name "$(basename -- "${transcript}")" 2>/dev/null | head -1)"
                            [ -n "${found}" ] && transcript="${found}" ;;
                    esac
                fi
                case "${transcript}" in
                    */subagents/*agent-*.jsonl) delegate=true ;;
                    *) delegate=false ;;
                esac
                if [ -n "${transcript}" ] && [ -r "${transcript}" ]; then
                    resolved="$(story_json_models claude "${delegate}" < "${transcript}" 2>/dev/null || true)"
                fi
                if [ -z "${resolved}" ]; then
                    [ -n "${model}" ] && printf '%s\n' "${model}"
                    return 0
                fi
                case "${model}" in
                    "${resolved}"|"${resolved}["*) printf '%s\n' "${model}" ;;
                    *) printf '%s\n' "${resolved}" ;;
                esac
                return 0
            fi
            input="$(cat)"
            self=".claude/hooks/story_model_id.sh"
            if [ "${1:-}" = "--subagent" ]; then
                story_json_read "${input}" session_id 'session_id' transcript 'transcript_path' agent_id 'agent_id'
                if [ -z "${session_id}" ] || [ -z "${transcript}" ] || [ -z "${agent_id}" ]; then
                    printf '{}\n'
                    return 0
                fi
                case "${transcript}" in
                    */subagents/*agent-*.jsonl) agent_transcript="${transcript}" ;;
                    *) agent_transcript="$(dirname -- "${transcript}")/${session_id}/subagents/agent-${agent_id}.jsonl" ;;
                esac
                printf -v agent_arg '%q' "${agent_transcript}"
                ctx="STORY provenance: this run is a delegate; the model id you record is this delegate's, not the session's. Before you write ${target_desc}, run: bash ${self} --resolve ${agent_arg} — at the moment you write, not earlier — then copy what it prints verbatim. Write 'unrecorded' only if it prints nothing, and do not guess."
                story_json_context hook SubagentStart "${ctx}"
                return 0
            fi
            story_json_read "${input}" model 'model' transcript 'transcript_path'
            printf -v transcript_arg '%q' "${transcript}"
            printf -v model_arg '%q' "${model}"
            if [ -n "${transcript}" ]; then
                ctx="STORY provenance: read this session's model id when you record it, not from memory — the runtime states it at session start only, and /model changes it afterwards without saying so. Before you write ${target_desc}, run: bash ${self} --resolve ${transcript_arg}${model:+ ${model_arg}} — then copy what it prints verbatim. If it prints nothing, copy the model id this session's own context states outright (Claude Code's system prompt names one); write 'unrecorded' only when none is stated, and do not guess."
            elif [ -n "${model}" ]; then
                ctx="STORY provenance: this session's runtime-reported model id is ${model}, and the runtime named no transcript to check it against later. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
            else
                ctx="STORY provenance: the SessionStart payload carried no model id for this session and named no transcript to recover it from. When you write ${target_desc}, copy the model id this session's own context states outright (Claude Code's system prompt names one); write 'unrecorded' only when none is stated, and do not guess."
            fi
            story_json_context hook SessionStart "${ctx}"
            ;;

        codex)
            story__mid_load_json
            if [ "${1:-}" = "--resolve" ]; then
                story__mid_resolve_codex "${2:-}" "${3:-}"
                return 0
            fi
            if [ "${1:-}" = "--check" ]; then
                story__mid_codex_check "$@"
                return $?
            fi
            input="$(cat)"
            story_json_read "${input}" model 'model' transcript 'transcript_path'
            [ "${model}" = "auto" ] && model=""
            self=".codex/hooks/story_model_id.sh"
            printf -v transcript_arg '%q' "${transcript}"
            printf -v model_arg '%q' "${model}"
            ctx="STORY provenance: session_model_id = ${model:-unrecorded}. This is the exact id SessionStart reported. Before you write ${target_desc}, run: bash ${self} --resolve ${transcript_arg} ${model_arg}. Copy its output verbatim; if it prints nothing, use session_model_id, and use 'unrecorded' only when both are absent. Never infer an id from a family description such as 'GPT-5 family'. After writing each such file, run: bash ${self} --check <artifact> ${transcript_arg} ${model_arg}, replacing <artifact> with its path. A nonzero result blocks reporting completion or committing."
            story_json_context hook SessionStart "${ctx}"
            ;;

        cursor)
            story__mid_load_json
            input="$(cat)"
            story_json_read "${input}" model 'model_id|model'
            if [ -n "${model}" ]; then
                ctx="STORY provenance: this session's runtime-reported model id is ${model}. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
            else
                ctx="STORY provenance: the sessionStart payload carried no model id for this session. When you write ${target_desc}, copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
            fi
            story_json_context cursor sessionStart "${ctx}"
            ;;

        devin)
            story__mid_load_json
            if [ "${1:-}" = "--resolve" ]; then
                model="${3:-}"
                [ -n "${model}" ] && [ "${model}" != "auto" ] && printf '%s\n' "${model}"
                return 0
            fi
            input="$(cat)"
            story_json_read "${input}" model 'model'
            if [ -n "${model}" ]; then
                ctx="STORY provenance: this session's runtime-reported model id is ${model}. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
            else
                ctx="STORY provenance: the SessionStart payload carried no model id for this session. When you write ${target_desc}, copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
            fi
            story_json_context devin SessionStart "${ctx}"
            ;;

        dsh)
            story__mid_load_json
            if [ "${1:-}" = "--resolve" ]; then
                transcript="${2:-${DSH_SESSION_JSONL:-}}"
                [ -n "${transcript}" ] && [ -r "${transcript}" ] || return 0
                case "${transcript}" in
                    *.zst|*.zstd)
                        command -v zstd >/dev/null 2>&1 || return 0
                        resolved="$(zstd -dcq -- "${transcript}" 2>/dev/null | story_json_models dsh 2>/dev/null || true)" ;;
                    *)
                        resolved="$(story_json_models dsh < "${transcript}" 2>/dev/null || true)" ;;
                esac
                [ -n "${resolved}" ] && printf '%s\n' "${resolved}"
                return 0
            fi
            input="$(cat)"
            story_json_read "${input}" transcript 'transcript_path'
            self=".dsh/hooks/story_model_id.sh"
            printf -v transcript_arg '%q' "${transcript}"
            if [ -n "${transcript}" ]; then
                ctx="STORY provenance: read this session's model id when you record it, not from memory — DSH states no model at session start, and the route can change afterwards without saying so. Before you write ${target_desc}, run: bash ${self} --resolve ${transcript_arg} — then copy what it prints verbatim. If it prints nothing, copy the model id this session's own context states outright; write 'unrecorded' only when none is stated, and do not guess."
            else
                ctx="STORY provenance: DSH named no session log for this session, so the model id cannot be recovered from it. Before you write ${target_desc}, try: bash ${self} --resolve — with no argument it reads DSH_SESSION_JSONL from the shell environment. If it prints nothing, copy the model id this session's own context states outright; write 'unrecorded' only when none is stated, and do not guess."
            fi
            story_json_context hook SessionStart "${ctx}"
            ;;

        kimi|kimi-code)
            story__mid_load_json
            input="$(cat)"
            story__mid_kimi_dedup "${root}" "${input}" || return 0
            cfg="${KIMI_CODE_HOME:-${HOME}/.kimi-code}/config.toml"
            if [ -f "${cfg}" ]; then
                model="$(LC_ALL=C awk '
                    { sub(/\r$/, "") }
                    /^[[:space:]]*\[/ { exit }
                    /^[[:space:]]*default_model[[:space:]]*=/ {
                        sub(/^[^=]*=[[:space:]]*/, "")
                        q = sprintf("%c", 39)
                        if (substr($0, 1, 1) == "\"") {
                            sub(/^"/, ""); sub(/".*$/, "")
                        } else if (substr($0, 1, 1) == q) {
                            sub("^" q, ""); sub(q ".*$", "")
                        } else {
                            sub(/[[:space:]]*#.*$/, ""); sub(/[[:space:]]+$/, "")
                        }
                        print; exit
                    }' "${cfg}")"
            fi
            if [ -n "${model}" ]; then
                ctx="STORY provenance: this Kimi session's configured default model id is ${model}, read from config.toml. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If the model was overridden with kimi -m or /model, this string is the configured default, not the one writing."
            else
                ctx="STORY provenance: no Kimi default model could be read from config.toml. When you write ${target_desc}, copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
            fi
            printf '%s\n' "${ctx}"
            return 0
            ;;

        qwen)
            story__mid_load_json
            if [ "${1:-}" = "--resolve" ]; then
                transcript="${2:-}"
                model="${3:-}"
                if [ -n "${transcript}" ] && [ -r "${transcript}" ]; then
                    resolved="$(story_json_models qwen < "${transcript}" 2>/dev/null || true)"
                fi
                if [ -n "${resolved}" ]; then
                    printf '%s\n' "${resolved}"
                elif [ -n "${model}" ]; then
                    printf '%s\n' "${model}"
                fi
                return 0
            fi
            input="$(cat)"
            story_json_read "${input}" model 'model' transcript 'transcript_path'
            self=".qwen/hooks/story_model_id.sh"
            printf -v transcript_arg '%q' "${transcript}"
            printf -v model_arg '%q' "${model}"
            if [ -n "${transcript}" ]; then
                ctx="STORY provenance: read this session's model id when you record it, not from memory — the runtime states it at session start only, and /model changes it afterwards without saying so. Before you write ${target_desc}, run: bash ${self} --resolve ${transcript_arg}${model:+ ${model_arg}} — then copy what it prints verbatim. If it prints nothing, copy the model id this session's own context states outright; write 'unrecorded' only when none is stated, and do not guess."
            elif [ -n "${model}" ]; then
                ctx="STORY provenance: this session's runtime-reported model id is ${model}, and the runtime named no transcript to check it against later. When you write ${target_desc}, copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
            else
                ctx="STORY provenance: the SessionStart payload carried no model id for this session and named no transcript to recover it from. When you write ${target_desc}, copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
            fi
            story_json_context hook SessionStart "${ctx}"
            ;;

        *)
            printf '%s\n' "story_model_id_run: unknown harness '${harness}'" >&2
            return 2
            ;;
    esac
}
