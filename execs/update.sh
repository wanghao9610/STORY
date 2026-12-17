#!/usr/bin/env bash
set -euo pipefail

# execs/update.sh — sync STORY-managed content from the upstream template (the
# shared skill source, shared runtime scripts under .agents/scripts/, the
# /story router and /story-auto procedure with their harness commands/prompts/
# plugins, all harness skill and hook trees, docs/mds/story-workflow/,
# AGENTS.md, and every script under execs/), or install the STORY skeleton into
# an existing thesis repo with --adopt.

ORIG_ARGS=("$@")
STORY_REF="main"
SKILL_NAME=""
REF_SET=false
ADOPT=false
DIFF=false
FORCE=false
HARNESSES_ARG=""

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd -P)"

SKILL_ROOTS=(
    ".agents/skills"
    ".claude/skills"
    ".cursor/skills"
    ".dsh/skills"
    ".kimi-code/skills"
    ".pi/skills"
    ".qwen/skills"
)
CODEX_MANIFEST_ROOT=".codex/skills"
HARNESS_ASSET_TREES=(
    ".agents/commands"
    ".claude/commands"
    ".cursor/commands"
    ".pi/agents"
    ".pi/extensions/story-plan-mode"
    ".pi/extensions/story-subagent"
    ".pi/prompts"
    ".qwen/commands"
)
DOCS_TREE="docs/mds/story-workflow"

HOOK_TREES=(
    ".agy/hooks"
    ".claude/hooks"
    ".codex/hooks"
    ".cursor/hooks"
    ".devin/hooks"
    ".dsh/hooks"
    ".kimi-code/hooks"
    ".pi/extensions/story-hooks"
    ".qwen/hooks"
)

SELF_PATH="execs/update.sh"
SYNC_FILES=(
    "execs/run.sh"
    "execs/scpts/import.sh"
    "execs/scpts/lint.sh"
    "execs/scpts/fmt.sh"
    "execs/scpts/inputs.sh"
    ".kimi-code/hooks.example.toml"
    ".dsh/cordis.patch.yml"
    ".pi/APPEND_SYSTEM.md"
    ".pi/extensions/story-permission-gate.ts"
    ".pi/extensions/story-questionnaire.ts"
    "${SELF_PATH}"
)

is_optional_path() {
    case "$1" in
        .*/hooks*)            return 0 ;;
        "execs/scpts/fmt.sh"|"execs/scpts/inputs.sh") return 0 ;;
        ".dsh/commands")      return 0 ;;
        ".kimi-code/plugins") return 0 ;;
        ".agents/scripts")    return 0 ;;
        ".agy/skills")        return 0 ;;
        ".devin/rules")       return 0 ;;
        ".devin/skills")      return 0 ;;
        .devin/skills/*)      return 0 ;;
        ".pi/agents")         return 0 ;;
        .pi/extensions/*)     return 0 ;;
    esac
    return 1
}

AGENT_DOCS=("AGENTS.md")
AGENT_RULES_TREE=".cursor/rules"

HARNESS_FILES=(
    ".cursorignore"
    ".agents/hooks.json"
    ".agents/skills.json"
    ".claude/settings.json"
    ".codex/hooks.json"
    ".cursor/hooks.json"
    ".devin/hooks.v1.json"
    ".devin/config.json"
    ".dsh/hooks.json"
    ".pi/settings.json"
    ".qwen/settings.json"
)
HOOK_CONFIGS=(
    ".agents/hooks.json"
    ".claude/settings.json"
    ".codex/hooks.json"
    ".cursor/hooks.json"
    ".devin/hooks.v1.json"
    ".dsh/hooks.json"
    ".qwen/settings.json"
)

ALL_HARNESSES=(agy claude codex cursor devin dsh kimi pi qwen)

log() {
    printf '[STORY update] %s\n' "$*"
}

fail() {
    printf '[STORY update] ERROR: %s\n' "$*" >&2
    exit 1
}

link_codex_marketplace() {
    local dst="${ROOT_DIR}/.agents/plugins/marketplace.json"
    local src="${ROOT_DIR}/.codex/plugins/marketplace.json"

    [[ -f "${src}" ]] || fail "Missing Codex marketplace: .codex/plugins/marketplace.json."
    mkdir -p "$(dirname -- "${dst}")"
    if [[ -L "${dst}" ]] && [[ "$(readlink "${dst}")" == "../../.codex/plugins/marketplace.json" ]]; then
        return 0
    fi
    if [[ -e "${dst}" || -L "${dst}" ]]; then
        rm -f -- "${dst}"
    fi
    if ! ln -s "../../.codex/plugins/marketplace.json" "${dst}" 2>/dev/null; then
        cp -p "${src}" "${dst}"
        log "NOTE: symlinks are unavailable; installed .agents/plugins/marketplace.json as a real file."
    fi
}

path_harness() { # $1 = path relative to the project root
    case "$1" in
        .agents/plugins/marketplace.json|.codex/*) printf 'codex' ;;
        .agents/hooks.json|.agents/skills.json|.agy/*) printf 'agy' ;;
        .agents/*)               printf '' ;;
        .claude/*)               printf 'claude' ;;
        .cursor/*|.cursorignore) printf 'cursor' ;;
        .devin/*)                printf 'devin' ;;
        .dsh/*)                  printf 'dsh' ;;
        .kimi-code/*)            printf 'kimi' ;;
        .pi/*)                   printf 'pi' ;;
        .qwen/*)                 printf 'qwen' ;;
    esac
}

harness_dirs() { # $1 = harness name
    case "$1" in
        agy)    printf '.agy' ;;
        claude) printf '.claude' ;;
        codex)  printf '.codex' ;;
        cursor) printf '.cursor' ;;
        devin)  printf '.devin' ;;
        dsh)    printf '.dsh' ;;
        kimi)   printf '.kimi-code' ;;
        pi)     printf '.pi' ;;
        qwen)   printf '.qwen' ;;
    esac
}

is_selected() { # $1 = harness name
    local name
    for name in ${SELECTED_HARNESSES[@]+"${SELECTED_HARNESSES[@]}"}; do
        [[ "${name}" == "$1" ]] && return 0
    done
    return 1
}

path_selected() { # $1 = path relative to the project root
    local harness
    harness="$(path_harness "$1")"
    [[ -n "${harness}" ]] || return 0
    is_selected "${harness}"
}

FILTERED=()
filter_paths() { # $@ = paths relative to the project root
    local path
    FILTERED=()
    for path in "$@"; do
        if path_selected "${path}"; then
            FILTERED+=("${path}")
        fi
    done
}

harness_rels() {
    local rel
    for rel in "${HARNESS_FILES[@]}"; do
        if path_selected "${rel}" && [[ -f "${SOURCE_DIR}/${rel}" ]]; then
            printf '%s\n' "${rel}"
        fi
    done
}

story_update_json_helper() {
    if [[ -r "${ROOT_DIR}/.agents/scripts/json.sh" ]]; then
        printf '%s' "${ROOT_DIR}/.agents/scripts/json.sh"
    elif [[ -r "${SOURCE_DIR:-}/.agents/scripts/json.sh" ]]; then
        printf '%s' "${SOURCE_DIR}/.agents/scripts/json.sh"
    fi
}

run_json_eval() { # $1 = json file, $2 = awk program
    local file="$1" prog="$2" helper
    helper="$(story_update_json_helper)"
    [[ -n "${helper}" ]] || return 2
    (
        # shellcheck disable=SC1090
        source "${helper}"
        story_json_eval "${prog}" < "${file}" 2>/dev/null
    )
}

# Check a kept .agents/hooks.json using json.sh (falling back to grep if json.sh
# is unavailable on an older ref).
note_agy_hooks() { # $1 = config path relative to the project root
    [[ "$1" == ".agents/hooks.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    local cfg="${ROOT_DIR}/$1" out stale=false missing="" missing_matcher=false hook
    if out="$(run_json_eval "${cfg}" '
        stale = 0; matcher_ok = 0; cmds = ""
        sp = 1; stack[1] = r
        while (sp > 0) {
            node = stack[sp--]
            t = type(node)
            if (t == "object") {
                m = field(node, "matcher")
                if (index(m, "write_file|edit_file")) matcher_ok = 1
                cmd = field(node, "command")
                if (cmd != "") {
                    if (index(cmd, ".gemini/antigravity-cli")) stale = 1
                    cmds = cmds "\n" cmd
                }
                n = size(node)
                for (i = 1; i <= n; i++) stack[++sp] = get(node, keys[node, i])
            } else if (t == "array") {
                n = size(node)
                for (i = 0; i < n; i++) stack[++sp] = get(node, i)
            }
        }
        split("story_commit_guard.sh story_involve_gate.sh story_memory.sh story_model_id.sh", req, " ")
        miss = ""
        for (k = 1; k <= 4; k++) {
            if (!index(cmds, "../.agy/hooks/" req[k])) miss = miss (miss != "" ? ", " : "") req[k]
        }
        printf "%d\t%d\t%s\n", stale, matcher_ok, miss
    ')"; then
        local f_stale f_mok f_miss
        IFS=$'\t' read -r f_stale f_mok f_miss <<< "${out}"
        [[ "${f_stale}" == 1 ]] && stale=true
        [[ "${f_mok}" == 1 ]] || missing_matcher=true
        missing="${f_miss}"
    else
        grep -qF '.gemini/antigravity-cli' "${cfg}" 2>/dev/null && stale=true
        for hook in story_commit_guard.sh story_involve_gate.sh story_memory.sh story_model_id.sh; do
            grep -qF "../.agy/hooks/${hook}" "${cfg}" 2>/dev/null || missing+="${missing:+, }${hook}"
        done
        grep -qF 'write_file|edit_file' "${cfg}" 2>/dev/null || missing_matcher=true
    fi
    if [[ "${stale}" == true || -n "${missing}" ]]; then
        log "NOTE: $1 was kept and does not point at ../.agy/hooks/ for all STORY hooks${missing:+ (missing: ${missing})}."
        log "      Update its hook commands to ../.agy/hooks/ (or re-run with --force)."
    fi
    if [[ "${missing_matcher}" == true ]]; then
        log "NOTE: $1 was kept and does not match Antigravity CLI file tools (write_file|edit_file)."
        log "      Merge the story-involve-gate matcher from upstream $1 (or re-run with --force)."
    fi
}

note_agy_skills() { # $1 = config path relative to the project root
    [[ "$1" == ".agents/skills.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    local cfg="${ROOT_DIR}/$1" rc=0
    run_json_eval "${cfg}" '
        entries = get(r, "entries")
        if (type(entries) != "array") exit 1
        for (i = 0; i < size(entries); i++) {
            if (field(get(entries, i), "path") == ".agy/skills") exit 0
        }
        exit 1
    ' >/dev/null || rc=$?
    if (( rc == 2 )); then
        grep -qF '.agy/skills' "${cfg}" 2>/dev/null && return 0
    elif (( rc == 0 )); then
        return 0
    fi
    log "NOTE: $1 was kept and does not list .agy/skills, so Antigravity has no /story or /story-auto."
    log "      Add {\"path\": \".agy/skills\"} to its entries, as upstream $1 does."
}

note_devin_imports() { # $1 = config path relative to the project root
    [[ "$1" == ".devin/config.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    local cfg="${ROOT_DIR}/$1" rc=0 key off=true
    run_json_eval "${cfg}" '
        rcf = get(r, "read_config_from")
        if (type(rcf) != "object") exit 1
        if (field(rcf, "claude") != "false") exit 1
        if (field(rcf, "codex") != "false") exit 1
        if (field(rcf, "cursor") != "false") exit 1
        exit 0
    ' >/dev/null || rc=$?
    if (( rc == 0 )); then
        return 0
    elif (( rc == 2 )); then
        grep -qF '"read_config_from"' "${cfg}" 2>/dev/null || off=false
        for key in claude codex cursor; do
            grep -q "\"${key}\"[[:space:]]*:[[:space:]]*false" "${cfg}" 2>/dev/null || off=false
        done
        [[ "${off}" == true ]] && return 0
    fi
    log "NOTE: $1 was kept and does not disable all of Devin's claude, codex and cursor imports."
    log "      Add the read_config_from entries from upstream $1, or the .claude/ tree's hooks and skills run beside .devin's."
}

# True when a kept .codex/hooks.json still nests story_memory.sh (or
# story_model_id.sh) behind a SessionStart matcher (so /clear drops it).
codex_sessionstart_behind_matcher() { # $1 = path to .codex/hooks.json, $2 = hook basename
    local cfg="$1" hook="$2" rc=0
    local helper
    helper="$(story_update_json_helper)"
    [[ -n "${helper}" ]] || return 1
    (
        # shellcheck disable=SC1090
        source "${helper}"
        STORY_HOOK="${hook}" story_json_eval '
            want = ENVIRON["STORY_HOOK"]
            groups = at(r, "hooks.SessionStart")
            if (type(groups) != "array") exit 1
            for (i = 0; i < size(groups); i++) {
                g = get(groups, i)
                if (field(g, "matcher") == "") continue
                hs = get(g, "hooks")
                if (type(hs) != "array") continue
                for (j = 0; j < size(hs); j++) {
                    if (index(field(get(hs, j), "command"), want)) exit 0
                }
            }
            exit 1
        ' < "${cfg}" 2>/dev/null
    ) || rc=$?
    return "${rc}"
}

json_has_permission_allow() { # $1 = settings.json path, $2 = substring
    local cfg="$1" needle="$2" helper rc=0
    helper="$(story_update_json_helper)"
    if [[ -n "${helper}" ]]; then
        (
            # shellcheck disable=SC1090
            source "${helper}"
            STORY_NEEDLE="${needle}" story_json_eval '
                want = ENVIRON["STORY_NEEDLE"]
                arr = at(r, "permissions.allow")
                if (type(arr) != "array") exit 1
                for (i = 0; i < size(arr); i++) {
                    if (index(val(get(arr, i)), want)) exit 0
                }
                exit 1
            ' < "${cfg}" 2>/dev/null
        ) || rc=$?
        return "${rc}"
    fi
    grep -qF -- "${needle}" "${cfg}" 2>/dev/null
}

json_extract_all_commands() { # $1 = hook json file
    local cfg="$1"
    run_json_eval "${cfg}" '
        sp = 1; stack[1] = r
        while (sp > 0) {
            node = stack[sp--]
            t = type(node)
            if (t == "object") {
                if (field(node, "command") != "") print field(node, "command")
                n = size(node)
                for (i = 1; i <= n; i++) stack[++sp] = get(node, keys[node, i])
            } else if (t == "array") {
                n = size(node)
                for (i = 0; i < n; i++) stack[++sp] = get(node, i)
            }
        }
    '
}

report_unregistered_hooks() {
    local cfg missing hook label hooks cmds
    for cfg in "${HOOK_CONFIGS[@]}"; do
        path_selected "${cfg}" || continue
        [[ -e "${ROOT_DIR}/${cfg}" ]] || continue
        missing=""
        hooks=("story_memory.sh|project-memory" "story_model_id.sh|model-id provenance"
               "story_commit_guard.sh|commit guard")
        case "${cfg}" in
            .agents/hooks.json|.claude/settings.json|.codex/hooks.json|.devin/hooks.v1.json|.qwen/settings.json)
                hooks+=("story_involve_gate.sh|involve gate") ;;
        esac
        case "${cfg}" in
            .claude/settings.json|.devin/hooks.v1.json)
                hooks+=("story_bash_gate.sh|bash gate") ;;
        esac
        case "${cfg}" in
            .devin/hooks.v1.json)
                hooks+=("story_involve_record.sh|involve prompt recorder") ;;
            .claude/settings.json)
                hooks+=("story_model_id.sh --subagent|SubagentStart model-id" "story_memory.sh --subagent|SubagentStart memory") ;;
        esac
        cmds=""
        if ! cmds="$(json_extract_all_commands "${ROOT_DIR}/${cfg}")"; then
            cmds=""
        fi
        for hook in "${hooks[@]}"; do
            label="${hook#*|}"
            if [[ -n "${cmds}" ]]; then
                grep -qF -- "${hook%%|*}" <<< "${cmds}" || missing+="${missing:+, }${label}"
            else
                grep -qF -- "${hook%%|*}" "${ROOT_DIR}/${cfg}" 2>/dev/null || missing+="${missing:+, }${label}"
            fi
        done
        if [[ -n "${missing}" ]]; then
            log "NOTE: ${cfg} was kept and registers no STORY hook for: ${missing}."
            log "      Merge the hook entries from upstream ${cfg} to enable them."
        fi
        if [[ "${cfg}" == ".claude/settings.json" ]] && \
           ! json_has_permission_allow "${ROOT_DIR}/${cfg}" 'story_model_id.sh --resolve'; then
            log "NOTE: ${cfg} was kept and does not allow the read-only model-id resolver, so each provenance read asks first and a delegate, which cannot answer the prompt, loses the resolver's model id."
            log "      Copy \"Bash(bash .claude/hooks/story_model_id.sh --resolve:*)\" from upstream ${cfg} into its permissions.allow."
        fi
        if [[ "${cfg}" == ".qwen/settings.json" ]] && \
           ! json_has_permission_allow "${ROOT_DIR}/${cfg}" 'story_model_id.sh --resolve'; then
            log "NOTE: ${cfg} was kept and does not allow the read-only model-id resolver."
            log "      Copy \"Bash(bash .qwen/hooks/story_model_id.sh --resolve *)\" from upstream ${cfg} into its permissions.allow."
        fi
        if [[ -z "${missing}" && "${cfg}" == ".codex/hooks.json" ]]; then
            log "NOTE: ${cfg} is registered, but Codex runs a project hook only after you approve it."
            log "      Run /hooks in the Codex CLI and approve it — re-approve whenever it changes."
        fi
        if [[ "${cfg}" == ".codex/hooks.json" ]]; then
            if codex_sessionstart_behind_matcher "${ROOT_DIR}/${cfg}" story_memory.sh; then
                log "NOTE: ${cfg} was kept and loads project memory only on the SessionStart sources its matcher names."
                log "      Move the story_memory.sh entry into a SessionStart group of its own with no matcher, as upstream ${cfg} does."
            fi
            if codex_sessionstart_behind_matcher "${ROOT_DIR}/${cfg}" story_model_id.sh; then
                log "NOTE: ${cfg} was kept and runs story_model_id.sh behind a SessionStart matcher (lost after /clear)."
                log "      Move the story_model_id.sh entry into the un-matched SessionStart group, as upstream ${cfg} does."
            fi
        fi
        note_agy_hooks "${cfg}"
    done
    for cfg in .agents/skills.json .devin/config.json; do
        path_selected "${cfg}" || continue
        note_agy_skills "${cfg}"
        note_devin_imports "${cfg}"
    done
}

usage() {
    cat <<'EOF'
Usage: bash execs/update.sh [ref | --ref REF] [--harnesses LIST] [--skill NAME] [--force]
       bash execs/update.sh --diff [ref | --ref REF] [--harnesses LIST] [--skill NAME] [--force]
       bash execs/update.sh [ref | --ref REF] [--harnesses LIST] --adopt

Overwrite the STORY-managed content — AGENTS.md and .cursor/rules, the neutral
skill source plus harness entry trees, shared scripts under .agents/scripts/,
the /story and /story-auto commands/prompts/plugins, all hook trees,
docs/mds/story-workflow/, and every script under execs/ — with files from
upstream. An update deletes nothing: every local-only file is kept (and any
extra/obsolete files under managed trees are reported).

The default ref is main; a branch, tag, or commit SHA (7-40 hex chars, via
positional arg or --ref <sha>) may be supplied. Existing symlinks whose target
already matches upstream bytes are left intact without symlink-to-copy churn.
When execs/update.sh itself updates, it replaces itself atomically and
re-executes once so new upstream paths arrive in a single run.

Options:
  --ref REF           Upstream branch, tag, or commit SHA (same as positional ref).
  --harnesses LIST    Comma-separated harnesses (agy, claude, codex, cursor,
                      devin, dsh, kimi, pi, qwen), all, or none.
  --skill NAME        Update only one skill and its runtime helpers.
  --diff              Preview changes without writing. Exit 0 clean, 2 changes, 1 error.
  --force             Overwrite uncommitted edits and drifted harness configs.
  --adopt             Install STORY into an existing git repository (never overwrites).
  -h, --help          Show this help message.
EOF
}

while (( $# > 0 )); do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --ref)
            shift
            (( $# > 0 )) || fail "--ref requires a branch, tag, or commit SHA."
            [[ "${REF_SET}" == false ]] || fail "Only one ref may be supplied."
            STORY_REF="$1"
            REF_SET=true
            ;;
        --ref=*)
            [[ "${REF_SET}" == false ]] || fail "Only one ref may be supplied."
            STORY_REF="${1#*=}"
            [[ -n "${STORY_REF}" ]] || fail "--ref requires a branch, tag, or commit SHA."
            REF_SET=true
            ;;
        --skill)
            shift
            (( $# > 0 )) || fail "--skill requires a skill name."
            [[ -z "${SKILL_NAME}" ]] || fail "--skill may only be specified once."
            SKILL_NAME="$1"
            ;;
        --skill=*)
            [[ -z "${SKILL_NAME}" ]] || fail "--skill may only be specified once."
            SKILL_NAME="${1#*=}"
            [[ -n "${SKILL_NAME}" ]] || fail "--skill requires a skill name."
            ;;
        --harnesses)
            shift
            (( $# > 0 )) || fail "--harnesses requires a list of harnesses."
            [[ -z "${HARNESSES_ARG}" ]] || fail "--harnesses may only be specified once."
            HARNESSES_ARG="$1"
            ;;
        --harnesses=*)
            [[ -z "${HARNESSES_ARG}" ]] || fail "--harnesses may only be specified once."
            HARNESSES_ARG="${1#*=}"
            [[ -n "${HARNESSES_ARG}" ]] || fail "--harnesses requires a list of harnesses."
            ;;
        --adopt)
            ADOPT=true
            ;;
        --diff)
            DIFF=true
            ;;
        --force)
            FORCE=true
            ;;
        -*)
            fail "Unknown option: $1"
            ;;
        *)
            [[ "${REF_SET}" == false ]] || fail "Only one ref may be supplied."
            STORY_REF="$1"
            REF_SET=true
            ;;
    esac
    shift
done

ENV_DIR="${ROOT_DIR}"
[[ "${ADOPT}" == false ]] || ENV_DIR="$(pwd -P)"

# Standalone byte-safe .env reader (update.sh may run from /tmp during --adopt).
env_value() {
    local key="$1" file="${ENV_DIR}/.env"
    [[ -f "${file}" && -r "${file}" ]] || return 0
    STORY_ENV_KEY="${key}" LC_ALL=C awk '
        BEGIN { key = ENVIRON["STORY_ENV_KEY"]; found = 0; last = "" }
        {
            line = $0
            sub(/\r$/, "", line)
            if (NR == 1) sub(/^\357\273\277/, "", line)
            sub(/^[[:space:]]+/, "", line)
            if (line ~ /^export[[:space:]]+/) sub(/^export[[:space:]]+/, "", line)
            if (index(line, key "=") != 1) next
            val = substr(line, length(key) + 2)
            sub(/^[[:space:]]+/, "", val)
            if (substr(val, 1, 1) == "\"") {
                out = ""; closed = 0
                for (i = 2; i <= length(val); i++) {
                    c = substr(val, i, 1)
                    if (c == "\\" && i < length(val)) {
                        nx = substr(val, i + 1, 1)
                        if (nx == "\"" || nx == "\\") { out = out nx; i++; continue }
                    }
                    if (c == "\"") {
                        tail = substr(val, i + 1)
                        if (tail ~ /^[[:space:]]*(#.*)?$/) { val = out; closed = 1; break }
                    }
                    out = out c
                }
                if (!closed) sub(/[[:space:]]+$/, "", val)
            } else if (substr(val, 1, 1) == "\047") {
                rest = substr(val, 2)
                endq = index(rest, "\047")
                if (endq > 0 && substr(rest, endq + 1) ~ /^[[:space:]]*(#.*)?$/) {
                    val = substr(rest, 1, endq - 1)
                } else {
                    sub(/[[:space:]]+$/, "", val)
                }
            } else {
                if (substr(val, 1, 1) == "#") { val = "" }
                else { sub(/[[:space:]]+#.*$/, "", val); sub(/[[:space:]]+$/, "", val) }
            }
            last = val; found = 1
        }
        END { if (found) printf "%s", last }
    ' "${file}"
}

trim_ws() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "${s}"
}

HARNESSES_SPEC="${HARNESSES_ARG}"
HARNESSES_SOURCE="--harnesses"
if [[ -z "${HARNESSES_SPEC}" ]]; then
    HARNESSES_SPEC="${STORY_HARNESSES:-}"
    HARNESSES_SOURCE="the STORY_HARNESSES environment variable"
fi
if [[ -z "${HARNESSES_SPEC}" ]]; then
    HARNESSES_SPEC="$(env_value STORY_HARNESSES)"
    HARNESSES_SOURCE="STORY_HARNESSES in .env"
fi
HARNESSES_SPEC="$(trim_ws "${HARNESSES_SPEC}")"
if [[ -z "${HARNESSES_SPEC}" ]]; then
    HARNESSES_SPEC="all"
    HARNESSES_SOURCE="the default"
fi

SELECTED_HARNESSES=()
if [[ "${HARNESSES_SPEC}" == all ]]; then
    SELECTED_HARNESSES=("${ALL_HARNESSES[@]}")
elif [[ "${HARNESSES_SPEC}" != none ]]; then
    while IFS= read -r name; do
        name="${name//[[:space:]]/}"
        [[ -n "${name}" ]] || continue
        known=false
        for harness in "${ALL_HARNESSES[@]}"; do
            [[ "${name}" == "${harness}" ]] && known=true
        done
        [[ "${known}" == true ]] || \
            fail "Unknown harness '${name}' in ${HARNESSES_SOURCE}. Valid: ${ALL_HARNESSES[*]}, all, none."
        is_selected "${name}" || SELECTED_HARNESSES+=("${name}")
    done < <(tr ',' '\n' <<<"${HARNESSES_SPEC}")
    (( ${#SELECTED_HARNESSES[@]} > 0 )) || \
        fail "${HARNESSES_SOURCE} names no harness. Use 'none' to update shared paths only."
fi

if (( ${#SELECTED_HARNESSES[@]} < ${#ALL_HARNESSES[@]} )); then
    untouched=()
    for harness in "${ALL_HARNESSES[@]}"; do
        is_selected "${harness}" || untouched+=("${harness}")
    done
    selected_label="none"
    (( ${#SELECTED_HARNESSES[@]} == 0 )) || selected_label="${SELECTED_HARNESSES[*]}"
    log "Harnesses (${HARNESSES_SOURCE}): ${selected_label}."
    log "Left alone, neither written nor deleted: ${untouched[*]}."
fi

if [[ "${ADOPT}" == true ]]; then
    [[ -z "${SKILL_NAME}" ]] || fail "--adopt cannot be combined with --skill."
    [[ "${DIFF}" == false ]] || fail "--adopt cannot be combined with --diff."
    [[ "${FORCE}" == false ]] || fail "--adopt cannot be combined with --force."

    ROOT_DIR="$(pwd -P)"
    git -C "${ROOT_DIR}" rev-parse --git-dir >/dev/null 2>&1 || \
        fail "--adopt must run inside a git repository. Run 'git init' first."
    [[ -e "${ROOT_DIR}/.git" ]] || \
        fail "--adopt must run at the repository root, not in a subdirectory."

    ADOPT_TREES=(
        "${SKILL_ROOTS[@]}"
        "${CODEX_MANIFEST_ROOT}"
        ".codex/plugins"
        ".kimi-code/plugins"
        ".dsh/commands"
        ".agents/scripts"
        ".agy/skills"
        ".devin/skills"
        ".devin/rules"
        "${HARNESS_ASSET_TREES[@]}"
        "${HOOK_TREES[@]}"
        "${AGENT_RULES_TREE}"
        "${DOCS_TREE}"
        "degree"
        "notes"
        "manus/fronts"
        "manus/chaps"
        "manus/backs"
        "miles"
    )
    ADOPT_FILES=(
        "${AGENT_DOCS[@]}"
        ".agents/plugins/marketplace.json"
        "${HARNESS_FILES[@]}"
        ".kimi-code/hooks.example.toml"
        ".dsh/cordis.patch.yml"
        ".pi/APPEND_SYSTEM.md"
        ".pi/extensions/story-permission-gate.ts"
        ".pi/extensions/story-questionnaire.ts"
        ".story/memory/.gitkeep"
        ".env.example"
        ".gitignore"
        "latexmkrc"
        ".latexindent.yaml"
        ".editorconfig"
        "execs/run.sh"
        "execs/update.sh"
        "execs/scpts/import.sh"
        "execs/scpts/lint.sh"
        "execs/scpts/fmt.sh"
        "execs/scpts/inputs.sh"
        "manus/main.tex"
        "manus/main-zh.tex"
        "manus/stys/story.cls"
        "manus/stys/story.sty"
        "manus/stys/story.bst"
        "manus/.gitkeep"
        "manus/bibs/.gitkeep"
        "manus/figs/.gitkeep"
        "manus/figs/srcs/.gitkeep"
        "manus/stys/.gitkeep"
        "manus/tabs/.gitkeep"
        "mates/MANIFEST.md"
        "mates/manual/.gitkeep"
        "tasks/.gitkeep"
        "wkdrs/.gitkeep"
    )
    ADOPT_DIRS=(
        "manus/fronts"
        "manus/chaps"
        "manus/backs"
        "manus/figs/srcs"
        "manus/tabs"
        "manus/bibs"
        "manus/stys"
        "mates/manual"
        "notes/refs"
        "degree"
        "miles"
        "tasks"
        "wkdrs"
        "execs/scpts"
    )
    filter_paths "${ADOPT_TREES[@]}"
    ADOPT_TREES=("${FILTERED[@]}")
    filter_paths "${ADOPT_FILES[@]}"
    ADOPT_FILES=("${FILTERED[@]}")
elif [[ -n "${SKILL_NAME}" ]]; then
    [[ "${SKILL_NAME}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || \
        fail "Invalid skill name '${SKILL_NAME}'."

    SYNC_PATHS=()
    for root in "${SKILL_ROOTS[@]}"; do
        SYNC_PATHS+=("${root}/${SKILL_NAME}")
    done
    SYNC_PATHS+=("${CODEX_MANIFEST_ROOT}/${SKILL_NAME}" ".pi/prompts/${SKILL_NAME}.md")
    SYNC_PATHS+=(".devin/skills/${SKILL_NAME}")
    case "${SKILL_NAME}" in
        story-flow-status|story-outl-planner|story-chap-drafter|story-figs-designer|story-tabs-builder|story-refs-curator|story-cite-auditor)
            SYNC_PATHS+=("execs/scpts/inputs.sh" ".agents/scripts") ;;
    esac
    filter_paths "${SYNC_PATHS[@]}"
    SYNC_PATHS=("${FILTERED[@]}")

    SPARSE_PATHS=()
    for path in "${SYNC_PATHS[@]}"; do
        case "${path}" in
            .pi/prompts/*.md|execs/scpts/inputs.sh) SPARSE_PATHS+=("$(dirname -- "${path}")") ;;
            *)                SPARSE_PATHS+=("${path}") ;;
        esac
    done
    SPARSE_PATHS+=(".agents/skills/${SKILL_NAME}" "${CODEX_MANIFEST_ROOT}/${SKILL_NAME}")

    if [[ "${DIFF}" == true ]]; then
        log "Diffing skill: ${SKILL_NAME}"
    else
        log "Updating skill: ${SKILL_NAME}"
    fi
else
    SYNC_PATHS=(
        "${AGENT_DOCS[@]}"
        "${AGENT_RULES_TREE}"
        "${SKILL_ROOTS[@]}"
        "${CODEX_MANIFEST_ROOT}"
        ".codex/plugins"
        ".dsh/commands"
        ".kimi-code/plugins"
        ".agents/plugins/marketplace.json"
        ".agents/scripts"
        ".agy/skills"
        ".devin/skills"
        ".devin/rules"
        "${HARNESS_ASSET_TREES[@]}"
        "${HOOK_TREES[@]}"
        "${DOCS_TREE}"
        "${SYNC_FILES[@]}"
    )
    filter_paths "${SYNC_PATHS[@]}"
    SYNC_PATHS=("${FILTERED[@]}")

    SPARSE_PATHS=("${DOCS_TREE}" execs .agents "${CODEX_MANIFEST_ROOT}")
    for harness in ${SELECTED_HARNESSES[@]+"${SELECTED_HARNESSES[@]}"}; do
        read -ra harness_roots <<<"$(harness_dirs "${harness}")"
        SPARSE_PATHS+=("${harness_roots[@]}")
    done
fi

if [[ "${ADOPT}" == false ]]; then
    [[ -f "${ROOT_DIR}/execs/run.sh" ]] || \
        fail "${ROOT_DIR} is not a STORY project (no execs/run.sh). This script updates the project it lives in: copy it to <thesis>/execs/update.sh and run it there, or pass --adopt to install STORY into the current directory."
fi

if [[ -z "${STORY_REPOSITORY:-}" ]]; then
    STORY_REPOSITORY="$(env_value STORY_REPOSITORY)"
fi
STORY_REPOSITORY="${STORY_REPOSITORY:-https://github.com/wanghao9610/STORY.git}"

command -v git >/dev/null 2>&1 || fail "git is required."
command -v tar >/dev/null 2>&1 || fail "tar is required."

TEMP_DIR="$(mktemp -d)"
SELF_TMP=""
cleanup() {
    rm -rf -- "${TEMP_DIR}"
    [[ -z "${SELF_TMP}" ]] || rm -f -- "${SELF_TMP}"
}
trap cleanup EXIT

SOURCE_DIR="${TEMP_DIR}/repository"
ARCHIVE_FILE="${TEMP_DIR}/story-content.tar"

log "Fetching ${STORY_REF} from ${STORY_REPOSITORY}"

fetch_upstream() {
    if [[ "${STORY_REF}" =~ ^[0-9a-fA-F]{7,40}$ ]]; then
        git -c core.symlinks=true init -q "${SOURCE_DIR}"
        git -C "${SOURCE_DIR}" remote add origin "${STORY_REPOSITORY}"
        if [[ "${ADOPT}" == false ]]; then
            git -C "${SOURCE_DIR}" config core.sparseCheckout true
            git -C "${SOURCE_DIR}" sparse-checkout init --cone
            git -C "${SOURCE_DIR}" sparse-checkout set "${SPARSE_PATHS[@]}"
        fi
        if ! git -C "${SOURCE_DIR}" -c core.symlinks=true fetch --quiet --depth 1 origin "${STORY_REF}" 2>/dev/null; then
            git -C "${SOURCE_DIR}" -c core.symlinks=true fetch --quiet origin || return 1
        fi
        git -C "${SOURCE_DIR}" -c core.symlinks=true checkout --quiet --detach "${STORY_REF}" || return 1
        return 0
    fi
    local clone_args=(-c core.symlinks=true --quiet --depth 1 --branch "${STORY_REF}" --single-branch)
    if [[ "${ADOPT}" == false ]]; then
        clone_args+=(--filter=blob:none --sparse)
    fi
    git clone "${clone_args[@]}" "${STORY_REPOSITORY}" "${SOURCE_DIR}" || return 1
    if [[ "${ADOPT}" == false ]]; then
        git -C "${SOURCE_DIR}" sparse-checkout init --cone
        git -C "${SOURCE_DIR}" sparse-checkout set "${SPARSE_PATHS[@]}"
    fi
}

fetch_upstream || fail "Unable to fetch ref '${STORY_REF}' from ${STORY_REPOSITORY}. Check that the branch, tag, or commit SHA exists, that the network is reachable, and that git is 2.25 or newer — currently $(git --version 2>/dev/null || echo 'unknown')."

if [[ "${ADOPT}" == false ]]; then
    SYNCED=()
    for path in "${SYNC_PATHS[@]}"; do
        if [[ -e "${SOURCE_DIR}/${path}" ]]; then
            SYNCED+=("${path}")
        elif is_optional_path "${path}"; then
            log "Skipping ${path}: not present in ref '${STORY_REF}'."
        else
            fail "Upstream ref is missing ${path}."
        fi
    done

    if [[ "${DIFF}" == true ]]; then
        changed=0
        added=0
        kept=0

        while IFS= read -r rel; do
            if [[ ! -e "${ROOT_DIR}/${rel}" && ! -L "${ROOT_DIR}/${rel}" ]]; then
                printf '  new      %s\n' "${rel}"
                added=$(( added + 1 ))
            elif ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                printf '  differs  %s\n' "${rel}"
                changed=$(( changed + 1 ))
            fi
        done < <(cd "${SOURCE_DIR}" && find -L "${SYNCED[@]}" -type f | LC_ALL=C sort)

        while IFS= read -r rel; do
            if [[ ! -e "${SOURCE_DIR}/${rel}" ]]; then
                printf '  extra    %s (not in upstream ref; update keeps it)\n' "${rel}"
                kept=$(( kept + 1 ))
            fi
        done < <(cd "${ROOT_DIR}" && find -L "${SYNCED[@]}" -type f 2>/dev/null | LC_ALL=C sort)

        if [[ -z "${SKILL_NAME}" ]]; then
            while IFS= read -r rel; do
                if [[ ! -e "${ROOT_DIR}/${rel}" && ! -L "${ROOT_DIR}/${rel}" ]]; then
                    printf '  new      %s (harness config)\n' "${rel}"
                    added=$(( added + 1 ))
                elif ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                    if [[ "${FORCE}" == true ]]; then
                        printf '  differs  %s (harness config; --force overwrites it)\n' "${rel}"
                        changed=$(( changed + 1 ))
                    else
                        printf '  config   %s (differs from upstream; update never overwrites it)\n' "${rel}"
                    fi
                fi
            done < <(harness_rels)
            if [[ "${FORCE}" == false ]]; then
                report_unregistered_hooks
            fi
        fi

        if (( changed + added > 0 )); then
            hint="bash execs/update.sh"
            [[ "${REF_SET}" == false ]] || hint="${hint} ${STORY_REF}"
            [[ -z "${SKILL_NAME}" ]] || hint="${hint} --skill ${SKILL_NAME}"
            [[ -z "${HARNESSES_ARG}" ]] || hint="${hint} --harnesses ${HARNESSES_ARG}"
            [[ "${FORCE}" == false ]] || hint="${hint} --force"
            log "${changed} differ, ${added} new upstream, ${kept} extra local."
            log "'differs' is direction-blind: it includes files you edited yourself."
            log "Run '${hint}' to apply the upstream versions."
            exit 2
        fi
        log "Everything STORY manages matches upstream ref '${STORY_REF}'. Nothing to update."
        exit 0
    fi

    if git -C "${ROOT_DIR}" rev-parse --git-dir >/dev/null 2>&1; then
        DIRTY_PATHS=("${SYNCED[@]}")
        if [[ "${FORCE}" == true && -z "${SKILL_NAME}" ]]; then
            filter_paths "${HARNESS_FILES[@]}"
            DIRTY_PATHS+=(${FILTERED[@]+"${FILTERED[@]}"})
        fi
        DIRTY=""
        while IFS= read -r -d '' entry; do
            dirty_status="${entry:0:2}"; dirty_path="${entry:3}"
            case "${dirty_status}" in R*|C*) IFS= read -r -d '' _ || true ;; esac
            [[ -e "${SOURCE_DIR}/${dirty_path}" || -L "${SOURCE_DIR}/${dirty_path}" ]] || continue
            [[ -f "${ROOT_DIR}/${dirty_path}" ]] && cmp -s "${SOURCE_DIR}/${dirty_path}" "${ROOT_DIR}/${dirty_path}" && continue
            DIRTY="${DIRTY}${dirty_status} ${dirty_path}"$'\n'
        done < <(git -C "${ROOT_DIR}" status --porcelain -z --untracked-files=all -- "${DIRTY_PATHS[@]}" 2>/dev/null || true)
        DIRTY="${DIRTY%$'\n'}"
        if [[ -n "${DIRTY}" ]]; then
            printf '%s\n' "${DIRTY}" | sed 's/^/      /' >&2
            if [[ "${FORCE}" == true ]]; then
                log "--force: the uncommitted changes above are being overwritten with no way back."
            else
                fail "The paths above have uncommitted changes and would be overwritten with no way back. Commit or stash them first, or preview with 'bash execs/update.sh --diff'."
            fi
        fi
    else
        log "NOTE: not a git repository, so an update cannot be undone. Back up the STORY-managed trees first if you have local edits."
    fi

    # Self-update first and auto re-exec once so updated SYNC_PATHS take effect
    # in the same run without hitting a dirty-tree catch-22 on a second pass.
    if [[ -z "${SKILL_NAME}" && "${_STORY_UPDATE_REEXEC:-0}" != 1 ]] && \
       [[ -f "${SOURCE_DIR}/${SELF_PATH}" ]] && \
       ! cmp -s "${SOURCE_DIR}/${SELF_PATH}" "${ROOT_DIR}/${SELF_PATH}"; then
        SELF_TMP="${ROOT_DIR}/${SELF_PATH}.incoming.$$"
        cp -p "${SOURCE_DIR}/${SELF_PATH}" "${SELF_TMP}"
        mv -f "${SELF_TMP}" "${ROOT_DIR}/${SELF_PATH}"
        SELF_TMP=""
        log "Updated ${SELF_PATH} from upstream; re-executing with the new updater to finish syncing in one pass."
        rm -rf -- "${TEMP_DIR}"
        exec env _STORY_UPDATE_REEXEC=1 bash "${ROOT_DIR}/${SELF_PATH}" ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}
    fi

    TAR_PATHS=()
    for path in "${SYNCED[@]}"; do
        case "${path}" in
            "${SELF_PATH}"|".agents/plugins/marketplace.json") ;;
            *) TAR_PATHS+=("${path}") ;;
        esac
    done

    TAR_CREATE_ARGS=(-ch)
    TAR_HELP="$(tar --help 2>/dev/null || true)"
    case "${TAR_HELP}" in
        *--hard-dereference*) TAR_CREATE_ARGS+=(--hard-dereference) ;;
    esac

    PLUGIN_REINSTALL=()
    if [[ -z "${SKILL_NAME}" ]]; then
        for plugin_harness in codex kimi; do
            is_selected "${plugin_harness}" || continue
            case "${plugin_harness}" in
                codex) plugin_tree=".codex/plugins/story" ;;
                kimi)  plugin_tree=".kimi-code/plugins/story" ;;
            esac
            [[ -d "${SOURCE_DIR}/${plugin_tree}" ]] || continue
            if [[ ! -d "${ROOT_DIR}/${plugin_tree}" ]]; then
                PLUGIN_REINSTALL+=("${plugin_harness}-new")
                continue
            fi
            while IFS= read -r rel; do
                if ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                    PLUGIN_REINSTALL+=("${plugin_harness}")
                    break
                fi
            done < <(cd "${SOURCE_DIR}" && find -L "${plugin_tree}" -type f | LC_ALL=C sort)
        done
        if is_selected dsh && [[ -d "${SOURCE_DIR}/.dsh/commands/story" && ! -d "${ROOT_DIR}/.dsh/commands/story" ]]; then
            PLUGIN_REINSTALL+=("dsh-new")
        fi
    fi

    # Extract only files that are new or actually differ (in bytes or exec bit),
    # updating .agents/ first so existing symlinks into .agents/ whose target
    # already matches upstream stay symlinks with zero symlink-to-copy churn.
    files_match() {
        local src="$1" dst="$2"
        [[ -f "${dst}" ]] || return 1
        cmp -s "${src}" "${dst}" || return 1
        if [[ -x "${src}" ]]; then
            [[ -x "${dst}" ]] || return 1
        else
            [[ ! -x "${dst}" ]] || return 1
        fi
        return 0
    }

    extract_changed_list() {
        local list_file="$1" rel
        [[ -s "${list_file}" ]] || return 0
        while IFS= read -r rel; do
            [[ -n "${rel}" ]] || continue
            # Never write through a stale symlink; replace it with a materialized copy.
            if [[ -L "${ROOT_DIR}/${rel}" ]]; then
                rm -f -- "${ROOT_DIR}/${rel}"
            fi
        done < "${list_file}"
        COPYFILE_DISABLE=1 tar -C "${SOURCE_DIR}" "${TAR_CREATE_ARGS[@]}" -f "${ARCHIVE_FILE}" -T "${list_file}"
        COPYFILE_DISABLE=1 tar -C "${ROOT_DIR}" -xf "${ARCHIVE_FILE}"
        rm -f -- "${ARCHIVE_FILE}"
    }

    SHARED_TAR_PATHS=()
    OTHER_TAR_PATHS=()
    for path in ${TAR_PATHS[@]+"${TAR_PATHS[@]}"}; do
        case "${path}" in
            .agents/*|AGENTS.md|docs/*|execs/*) SHARED_TAR_PATHS+=("${path}") ;;
            *) OTHER_TAR_PATHS+=("${path}") ;;
        esac
    done

    SHARED_LIST="${TEMP_DIR}/shared.list"
    : > "${SHARED_LIST}"
    if (( ${#SHARED_TAR_PATHS[@]} > 0 )); then
        while IFS= read -r rel; do
            [[ -n "${rel}" ]] || continue
            files_match "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}" || printf '%s\n' "${rel}" >> "${SHARED_LIST}"
        done < <(cd "${SOURCE_DIR}" && find -L "${SHARED_TAR_PATHS[@]}" -type f | LC_ALL=C sort)
        extract_changed_list "${SHARED_LIST}"
    fi

    OTHER_LIST="${TEMP_DIR}/other.list"
    : > "${OTHER_LIST}"
    if (( ${#OTHER_TAR_PATHS[@]} > 0 )); then
        while IFS= read -r rel; do
            [[ -n "${rel}" ]] || continue
            files_match "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}" || printf '%s\n' "${rel}" >> "${OTHER_LIST}"
        done < <(cd "${SOURCE_DIR}" && find -L "${OTHER_TAR_PATHS[@]}" -type f | LC_ALL=C sort)
        extract_changed_list "${OTHER_LIST}"
    fi

    if [[ -z "${SKILL_NAME}" ]] && is_selected codex; then
        link_codex_marketplace
    fi

    # Fallback self-update when re-exec was already performed (e.g. --skill skipped).
    if [[ -z "${SKILL_NAME}" ]] && [[ -f "${SOURCE_DIR}/${SELF_PATH}" ]] && \
       ! cmp -s "${SOURCE_DIR}/${SELF_PATH}" "${ROOT_DIR}/${SELF_PATH}"; then
        SELF_TMP="${ROOT_DIR}/${SELF_PATH}.incoming.$$"
        cp -p "${SOURCE_DIR}/${SELF_PATH}" "${SELF_TMP}"
        mv -f "${SELF_TMP}" "${ROOT_DIR}/${SELF_PATH}"
        SELF_TMP=""
        log "Replaced ${SELF_PATH} with upstream's copy."
    fi

    # Report extra/obsolete files under managed trees (never deleted automatically).
    EXTRA_LOCAL=()
    while IFS= read -r rel; do
        [[ -n "${rel}" ]] || continue
        if [[ ! -e "${SOURCE_DIR}/${rel}" ]]; then
            EXTRA_LOCAL+=("${rel}")
        fi
    done < <(cd "${ROOT_DIR}" && find -L "${SYNCED[@]}" -type f 2>/dev/null | LC_ALL=C sort)
    if (( ${#EXTRA_LOCAL[@]} > 0 )); then
        log "NOTE: ${#EXTRA_LOCAL[@]} extra/obsolete file(s) under STORY-managed paths are not in upstream ref '${STORY_REF}' (kept; remove manually if obsolete):"
        for rel in "${EXTRA_LOCAL[@]}"; do
            log "      ${rel}"
        done
    fi

    if [[ -z "${SKILL_NAME}" ]]; then
        harness_kept=0
        while IFS= read -r rel; do
            if [[ ! -e "${ROOT_DIR}/${rel}" && ! -L "${ROOT_DIR}/${rel}" ]]; then
                mkdir -p "$(dirname -- "${ROOT_DIR}/${rel}")"
                cp -p "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"
                log "Installed ${rel} (harness config, was missing)"
            elif cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                continue
            elif [[ "${FORCE}" == true ]]; then
                cp -p "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"
                log "Overwrote ${rel} (harness config; --force), including any edits you made to it."
            else
                harness_kept=$(( harness_kept + 1 ))
            fi
        done < <(harness_rels)

        if (( harness_kept > 0 )); then
            log "NOTE: ${harness_kept} harness config file(s) differ from upstream and were kept."
            log "      See which with 'bash execs/update.sh --diff'; take upstream's with --force."
        fi
        report_unregistered_hooks
    fi

    log "Updated: ${SYNCED[*]}"
    for plugin_harness in ${PLUGIN_REINSTALL[@]+"${PLUGIN_REINSTALL[@]}"}; do
        case "${plugin_harness}" in
            codex) log "NOTE: .codex/plugins/story changed. Codex runs the copy made at install: run 'codex plugin remove story@story' then 'codex plugin add story@story', and start a new session." ;;
            kimi)  log "NOTE: .kimi-code/plugins/story changed. Kimi Code runs the copy made at install: run '/plugins install ./.kimi-code/plugins/story' in its prompt again, then '/reload'." ;;
            codex-new) log "NOTE: .codex/plugins/story arrived. Codex only: run 'codex plugin marketplace add .' then 'codex plugin add story@story', and start a new session." ;;
            kimi-new)  log "NOTE: .kimi-code/plugins/story arrived. Kimi Code only: run '/plugins install ./.kimi-code/plugins/story' in its prompt, then '/reload'." ;;
            dsh-new)   log "NOTE: .dsh/commands/story arrived. DSH only: run 'dsh plugin --profile YOUR_PROFILE add ./.dsh/commands/story' to register /story and /story-auto." ;;
        esac
    done
    log "Review the changes with git status and git diff before committing them."
    exit 0
fi

# --adopt: install into an existing thesis repo, never overwriting anything.
installed=0
skipped=0

install_file() {
    local rel="$1"
    local src="${SOURCE_DIR}/${rel}"
    local dst="${ROOT_DIR}/${rel}"

    [[ -e "${src}" ]] || return 0
    if [[ -e "${dst}" || -L "${dst}" ]]; then
        printf '  kept    %s (already present)\n' "${rel}"
        skipped=$(( skipped + 1 ))
        return 0
    fi
    if [[ "${rel}" == ".agents/plugins/marketplace.json" ]]; then
        link_codex_marketplace
        if [[ -L "${dst}" ]]; then
            printf '  added   %s -> %s\n' "${rel}" "../../.codex/plugins/marketplace.json"
        else
            printf '  added   %s\n' "${rel}"
        fi
        installed=$(( installed + 1 ))
        return 0
    fi
    mkdir -p "$(dirname -- "${dst}")"
    cp -p "${src}" "${dst}"
    printf '  added   %s\n' "${rel}"
    installed=$(( installed + 1 ))
}

for tree in "${ADOPT_TREES[@]}"; do
    if [[ ! -d "${SOURCE_DIR}/${tree}" ]]; then
        if is_optional_path "${tree}"; then
            log "Skipping ${tree}: not present in ref '${STORY_REF}'."
            continue
        fi
        fail "Upstream ref is missing ${tree}."
    fi
    while IFS= read -r rel; do
        install_file "${rel}"
    done < <(cd "${SOURCE_DIR}" && find -L "${tree}" -type f | LC_ALL=C sort)
done

for file in "${ADOPT_FILES[@]}"; do
    install_file "${file}"
done

for dir in "${ADOPT_DIRS[@]}"; do
    if [[ -e "${ROOT_DIR}/${dir}" || -L "${ROOT_DIR}/${dir}" ]]; then
        printf '  kept    %s/ (already present)\n' "${dir}"
        skipped=$(( skipped + 1 ))
    else
        mkdir -p "${ROOT_DIR}/${dir}"
        printf '  added   %s/\n' "${dir}"
        installed=$(( installed + 1 ))
    fi
done

log "Adopted into ${ROOT_DIR}: ${installed} added, ${skipped} left alone."
if (( skipped > 0 )); then
    log "Nothing that was already there was modified. Review the kept lines above."
fi

if [[ -e "${ROOT_DIR}/AGENTS.md" ]] && \
   ! cmp -s "${SOURCE_DIR}/AGENTS.md" "${ROOT_DIR}/AGENTS.md"; then
    log "NOTE: your AGENTS.md was kept, so STORY's writing conventions are not in it."
    log "      Compare against ${STORY_REPOSITORY} AGENTS.md and merge what you want."
    log "      Adopt keeps it, but a later 'bash execs/update.sh' overwrites it."
fi
if [[ -e "${ROOT_DIR}/.gitignore" ]] && \
   ! cmp -s "${SOURCE_DIR}/.gitignore" "${ROOT_DIR}/.gitignore"; then
    git init -q --bare --template= "${TEMP_DIR}/ignore-probe.git"
    kept_rules_ignore() {
        GIT_DIR="${TEMP_DIR}/ignore-probe.git" GIT_WORK_TREE="${ROOT_DIR}" \
            git -C "${ROOT_DIR}" -c core.excludesFile=/dev/null check-ignore -q --no-index -- "$1"
    }
    unignored=()
    for probe in ".env" "wkdrs/probe" ".story/memory/local/probe"; do
        kept_rules_ignore "${probe}" || unignored+=("${probe%probe}")
    done
    if (( ${#unignored[@]} > 0 )); then
        log "NOTE: your .gitignore was kept and does not ignore ${unignored[*]}."
        log "      Add them before committing, or machine-local config, builds, reports, or one machine's own notes enter history."
    fi
    if kept_rules_ignore "mates/manual/probe.log"; then
        log "NOTE: your .gitignore was kept and ignores evidence under mates/ (mates/manual/probe.log matches)."
        log "      Add '!/mates/**' after its LaTeX build-file rules and before any .DS_Store rule, with a .env line right after it, or a registered log or output file never enters history."
    fi
fi
report_unregistered_hooks

log "Next: confirm degree_level in degree/profile.tex, copy .env.example to .env, then run story-proj-adopt in your agent to wire the thesis up."
if is_selected codex; then
    log "      Codex only: run 'codex plugin marketplace add .' then 'codex plugin add story@story', and start a new session."
fi
if is_selected dsh; then
    log "      DSH only: 'bash .dsh/hooks/install.sh' registers the DSH hook bridge once per machine; 'dsh plugin --profile YOUR_PROFILE add ./.dsh/commands/story' adds /story and /story-auto."
fi
if is_selected kimi; then
    log "      Kimi Code only: 'bash .kimi-code/hooks/install.sh' registers all three Kimi hooks once per machine; '/plugins install ./.kimi-code/plugins/story' then '/reload' adds /story and /story-auto."
fi
