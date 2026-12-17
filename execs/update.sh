#!/usr/bin/env bash
set -euo pipefail

# execs/update.sh — sync STORY-managed content from the upstream template (the
# shared skill source, shared runtime scripts under .agents/scripts/, the
# /story router and /story-auto procedure with their harness commands/prompts/
# plugins, all harness skill and hook trees, docs/mds/story-workflow/,
# AGENTS.md, .cursor/rules/, and every script under execs/), or install the
# STORY skeleton into an existing thesis repo with --adopt.

ORIG_ARGS=("$@")
STORY_REF="main"
SKILL_NAME=""
REF_SET=false
ADOPT=false
DIFF=false
FORCE=false
PRUNE_RETIRED=false
HARNESSES_ARG=""
CODEX_HOOKS_CHANGED=false
CODEX_PLUGINS_STATE=""
KIMI_HOOKS_CHANGED=false
KIMI_PLUGINS_STATE=""
DSH_HOOKS_CHANGED=false
DSH_COMMANDS_STATE=""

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

PI_SKILL_RUNTIME_PATHS=(
    ".pi/agents"
    ".pi/extensions/story-subagent"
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
        ".pi/extensions/"*)   return 0 ;;
    esac
    return 1
}

AGENT_DOCS=("AGENTS.md")
AGENT_RULES_TREE=".cursor/rules"

# Hook registration configs a thesis may have extended with custom settings;
# installed when missing, kept on ordinary updates (with structural JSON AST
# drift checks), and overwritten only with --force.
HOOK_CONFIGS=(
    ".agents/hooks.json"
    ".claude/settings.json"
    ".codex/hooks.json"
    ".cursor/hooks.json"
    ".devin/hooks.v1.json"
    ".dsh/hooks.json"
    ".qwen/settings.json"
)
# Project configs installed on the same terms.
PROJECT_CONFIGS=(
    ".pi/settings.json"
    ".agents/skills.json"
    ".devin/config.json"
    ".cursorignore"
)
# Writing-root configs (Q7): installed when missing on both ordinary updates
# and --adopt, kept on ordinary updates, overwritten only with --force.
WRITING_ROOT_CONFIGS=(
    "latexmkrc"
    ".latexindent.yaml"
    ".editorconfig"
    ".vscode/settings.json"
)
# Everything installed when missing and kept unless --force is passed.
HARNESS_FILES=(
    "${HOOK_CONFIGS[@]}"
    "${PROJECT_CONFIGS[@]}"
    "${WRITING_ROOT_CONFIGS[@]}"
)

# Known STORY artifacts retired in later releases. Reported in --diff and
# ordinary updates without deleting them; pass --prune-retired to remove any
# that remain absent from the target upstream ref.
RETIRED_STORY_PATHS=(
    ".agents/scripts/involve_common.sh"
    ".agents/scripts/memory_index.sh"
    ".agents/scripts/bash_gate_core.sh"
    ".agents/scripts/commit_guard_core.sh"
    ".agents/scripts/involve_core.sh"
    ".agents/scripts/memory_core.sh"
    ".gemini/antigravity-cli"
    "docs/mds/story-workflow/human-writing-guide.md"
    "docs/mds/story-workflow/memory_spec.md"
    "docs/mds/story-workflow/model_id_spec.md"
    "docs/mds/story-workflow/writing-workflow-conventions.zh-CN.md"
    "AGENTS.zh-CN.md"
)

ALL_HARNESSES=(agy claude codex cursor devin dsh kimi pi qwen)

log() {
    printf '[STORY update] %s\n' "$*"
}

fail() {
    printf '[STORY update] ERROR: %s\n' "$*" >&2
    exit 1
}

trim_ws() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "${s}"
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
        .agents/hooks.json|.agents/skills.json|.agy/*|.gemini/antigravity-cli|.gemini/antigravity-cli/*) printf 'agy' ;;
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

config_kind() { # $1 = config path (relative or absolute)
    local entry
    for entry in "${HOOK_CONFIGS[@]}"; do
        [[ "$1" == "${entry}" || "$1" == *"/${entry}" ]] && { printf 'hook registration'; return 0; }
    done
    for entry in "${WRITING_ROOT_CONFIGS[@]}"; do
        [[ "$1" == "${entry}" || "$1" == *"/${entry}" ]] && { printf 'writing config'; return 0; }
    done
    printf 'project config'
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
    if [[ -r "${SOURCE_DIR:-}/.agents/scripts/json.sh" ]]; then
        printf '%s' "${SOURCE_DIR}/.agents/scripts/json.sh"
    elif [[ -r "${ROOT_DIR}/.agents/scripts/json.sh" ]]; then
        printf '%s' "${ROOT_DIR}/.agents/scripts/json.sh"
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

# Grep fallback used only when a kept hook registration config cannot be parsed
# as JSON (for example, local JSONC comments or an older ref lacking json.sh).
missing_hooks() { # $1 = registration config path
    local entry is_hook_config=false
    for entry in "${HOOK_CONFIGS[@]}"; do
        [[ "$1" == *"/${entry}" ]] && is_hook_config=true
    done
    [[ "${is_hook_config}" == true ]] || return 0
    case "$1" in
        */.agents/hooks.json|*/.devin/hooks.v1.json) return 0 ;;
    esac

    local out=""
    grep -q 'story_model_id\.sh' "$1" 2>/dev/null || out="model-id provenance"
    grep -q 'story_memory\.sh' "$1" 2>/dev/null || out="${out:+${out}, }project memory"
    case "$1" in
        */.claude/settings.json|*/.codex/hooks.json|*/.qwen/settings.json)
            grep -q 'story_involve_gate\.sh' "$1" 2>/dev/null || out="${out:+${out}, }involve gate" ;;
    esac
    grep -q 'story_commit_guard\.sh' "$1" 2>/dev/null || out="${out:+${out}, }commit guard"
    case "$1" in
        */.claude/settings.json)
            grep -q 'story_bash_gate\.sh' "$1" 2>/dev/null || \
                out="${out:+${out}, }shell gate"
            grep -q 'SubagentStart' "$1" 2>/dev/null || \
                out="${out:+${out}, }SubagentStart delegate context" ;;
    esac
    printf '%s' "${out}"
}

# Check a kept .agents/hooks.json for legacy .gemini/antigravity-cli paths or
# missing Antigravity CLI file matchers.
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

note_resolver_rule() { # $1 = config path relative to the project root
    local rule="" rc=0
    case "$1" in
        .claude/settings.json) rule='Bash(bash .claude/hooks/story_model_id.sh --resolve:*)' ;;
        .qwen/settings.json)   rule='Bash(bash .qwen/hooks/story_model_id.sh --resolve *)' ;;
        *) return 0 ;;
    esac
    [[ -e "${ROOT_DIR}/$1" ]] || return 0
    run_json_eval "${ROOT_DIR}/$1" '
        arr = at(r, "permissions.allow")
        if (type(arr) != "array") exit 1
        for (i = 0; i < size(arr); i++) {
            if (index(val(get(arr, i)), "story_model_id.sh --resolve")) exit 0
        }
        exit 1
    ' >/dev/null || rc=$?
    if (( rc == 0 )); then
        return 0
    elif (( rc == 2 )); then
        grep -q 'story_model_id\.sh --resolve' "${ROOT_DIR}/$1" 2>/dev/null && return 0
    fi
    log "NOTE: $1 does not allow the model-id resolver, so a delegate's model_id reads unrecorded."
    log "      Copy \"${rule}\" from upstream $1 into its permissions.allow."
}

note_pi_settings() { # $1 = config path relative to the project root
    [[ "$1" == ".pi/settings.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    local out="" missing="" has_excl=0 has_disable=0
    if out="$(run_json_eval "${ROOT_DIR}/$1" '
        excl = 0
        sk = get(r, "skills")
        if (type(sk) == "array") {
            for (i = 0; i < size(sk); i++) {
                if (val(get(sk, i)) == "!**/.agents/skills/**") { excl = 1; break }
            }
        }
        dis = (field(r, "enableSkillCommands") == "false") ? 1 : 0
        printf "%d\t%d\n", excl, dis
    ')"; then
        IFS=$'\t' read -r has_excl has_disable <<< "${out}"
    else
        grep -qF '!**/.agents/skills/**' "${ROOT_DIR}/$1" 2>/dev/null && has_excl=1
        grep -qE '"enableSkillCommands"[[:space:]]*:[[:space:]]*false' "${ROOT_DIR}/$1" 2>/dev/null && has_disable=1
    fi
    (( has_excl == 1 )) || missing='skills exclusion ("!**/.agents/skills/**")'
    (( has_disable == 1 )) || missing="${missing:+${missing} and }\"enableSkillCommands\": false"
    [[ -n "${missing}" ]] || return 0
    log "NOTE: $1 was kept and is missing ${missing}."
    log "      Merge those entries from upstream $1 to avoid duplicate skill discovery and command collisions in Pi."
}

note_agy_skills() { # $1 = config path relative to the project root
    [[ "$1" == ".agents/skills.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    local out="" has_old=0 has_new=0
    if out="$(run_json_eval "${ROOT_DIR}/$1" '
        old = 0; cur = 0
        entries = get(r, "entries")
        if (type(entries) == "array") {
            for (i = 0; i < size(entries); i++) {
                p = field(get(entries, i), "path")
                if (p == ".gemini/antigravity-cli/skills") old = 1
                if (p == ".agy/skills") cur = 1
            }
        }
        printf "%d\t%d\n", old, cur
    ')"; then
        IFS=$'\t' read -r has_old has_new <<< "${out}"
    else
        grep -qF '.gemini/antigravity-cli/skills' "${ROOT_DIR}/$1" 2>/dev/null && has_old=1
        grep -qF '.agy/skills' "${ROOT_DIR}/$1" 2>/dev/null && has_new=1
    fi
    if (( has_old == 1 )); then
        log "NOTE: $1 was kept and still registers the old .gemini/antigravity-cli/skills wrappers."
        log "      Replace that entry with {\"path\": \".agy/skills\"}, as upstream $1 does, then delete .gemini/antigravity-cli/."
        return 0
    fi
    (( has_new == 1 )) && return 0
    log "NOTE: $1 was kept and does not list .agy/skills, so Antigravity has no /story or /story-auto."
    log "      Add {\"path\": \".agy/skills\"} to its entries, as upstream $1 does."
}

note_devin_imports() { # $1 = config path relative to the project root
    [[ "$1" == ".devin/config.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    local key rc=0 off=true
    run_json_eval "${ROOT_DIR}/$1" '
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
        grep -qF '"read_config_from"' "${ROOT_DIR}/$1" 2>/dev/null || off=false
        for key in claude codex cursor; do
            grep -q "\"${key}\"[[:space:]]*:[[:space:]]*false" "${ROOT_DIR}/$1" 2>/dev/null || off=false
        done
        [[ "${off}" == true ]] && return 0
    fi
    log "NOTE: $1 was kept and does not disable all of Devin's claude, codex and cursor imports."
    log "      Add the read_config_from entries from upstream $1, or the .claude/ tree's hooks and skills run beside .devin's."
}

# True when a kept .codex/hooks.json still nests story_memory.sh (or
# story_model_id.sh) behind a SessionStart matcher (so /clear drops it).
codex_sessionstart_behind_matcher() { # $1 = path to .codex/hooks.json, $2 = hook basename
    local cfg="$1" hook="$2" rc=0 helper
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

note_codex_sessionstart() { # $1 = config path relative to the project root
    [[ "$1" == ".codex/hooks.json" && -e "${ROOT_DIR}/$1" ]] || return 0
    if codex_sessionstart_behind_matcher "${ROOT_DIR}/$1" story_memory.sh; then
        log "NOTE: $1 was kept and loads project memory only on the SessionStart sources its matcher names."
        log "      Move the story_memory.sh entry into a SessionStart group of its own with no matcher, as upstream $1 does."
    fi
    if codex_sessionstart_behind_matcher "${ROOT_DIR}/$1" story_model_id.sh; then
        log "NOTE: $1 was kept and runs story_model_id.sh behind a SessionStart matcher (lost after /clear)."
        log "      Move the story_model_id.sh entry into the un-matched SessionStart group, as upstream $1 does."
    fi
}

# Structural comparison of STORY hook registrations in all 7 kept HOOK_CONFIGS
# against upstream's canonical registrations. Emits one
# "<label> (missing | outdated registration | duplicate or stale entry)" per
# line, nothing when all STORY entries match (preserving custom project hooks
# and formatting), and exits nonzero when either file does not parse.
# $2 = layout:
#   0 = top-level events object (.devin/hooks.v1.json)
#   1 = top-level named groups, each holding events (.agents/hooks.json)
#   2 = top-level "hooks" wrapper holding events (.claude/settings.json,
#       .codex/hooks.json, .cursor/hooks.json, .dsh/hooks.json, .qwen/settings.json)
# $3 = extended regex the command must contain to count as STORY's.
story_hook_drift() { # $1 = config path, $2 = layout (0|1|2), $3 = command regex
    local helper
    helper="$(story_update_json_helper)"
    [[ -n "${helper}" ]] || return 2
    (
        # shellcheck disable=SC1090
        source "${helper}" 2>/dev/null && \
        story_json_awk '
            function hook(ev, matcher, hk, want,    cmd, s, rec, k) {
                cmd = field(hk, "command")
                if (!match(cmd, a(3))) return
                if (!match(cmd, /story_[A-Za-z_]+\.sh/)) return
                s = substr(cmd, RSTART, RLENGTH)
                rec = ev "\t" json(matcher) "\t" json(get(hk, "type")) "\t" json(get(hk, "timeout")) "\t" json(get(hk, "command"))
                if (want == "count") {
                    script_events[s]++
                    if (!((s, ev) in exp_ev)) {
                        exp_ev[s, ev] = rec
                        exp_ev_order[++nev] = s SUBSEP ev
                    }
                } else if (want == "local") {
                    if (!(s in script_events)) return
                    if (script_events[s] == 1) {
                        k = s
                    } else {
                        k = s " [" ev "]"
                        if (!(k in canon)) {
                            if (!(k in bad)) { bad[k] = 1; badlist[++nb] = k }
                            desc[k] = "duplicate or stale entry"
                            return
                        }
                    }
                    seen[k]++
                    if (seen[k] > 1) {
                        if (!(k in bad)) { bad[k] = 1; badlist[++nb] = k }
                        desc[k] = "duplicate or stale entry"
                    } else if (rec != canon[k]) {
                        if (!(k in bad)) { bad[k] = 1; badlist[++nb] = k }
                        desc[k] = "outdated registration"
                    }
                }
            }
            function events(root, want,    e, ev, arr, i, entry, h, j) {
                for (e = 1; e <= size(root); e++) {
                    ev = keys[root, e]; arr = get(root, ev)
                    if (type(arr) != "array") continue
                    for (i = 0; i < size(arr); i++) {
                        entry = get(arr, i); h = get(entry, "hooks")
                        if (type(h) == "array") {
                            for (j = 0; j < size(h); j++) hook(ev, get(entry, "matcher"), get(h, j), want)
                        } else if (has(entry, "command")) {
                            hook(ev, 0, entry, want)
                        }
                    }
                }
            }
            function registrations(root, want,    g, hroot) {
                if (a(2) == "1") {
                    for (g = 1; g <= size(root); g++) if (type(get(root, keys[root, g])) == "object") events(get(root, keys[root, g]), want)
                    return
                }
                if (a(2) == "2") {
                    if (!has(root, "hooks")) {
                        if (want == "count") exit 2
                        return
                    }
                    hroot = get(root, "hooks")
                    if (type(hroot) != "object") exit 2
                    events(hroot, want)
                    return
                }
                events(root, want)
            }
            END {
                r = document()
                expected = parse(a(1))
                if (type(r) != "object" || type(expected) != "object") exit 2
                registrations(expected, "count")
                for (idx = 1; idx <= nev; idx++) {
                    split(exp_ev_order[idx], pair, SUBSEP)
                    s = pair[1]; ev = pair[2]
                    k = (script_events[s] == 1) ? s : (s " [" ev "]")
                    canon[k] = exp_ev[s, ev]
                }
                registrations(r, "local")
                for (k in canon) if (!(k in seen) && !(k in bad)) { bad[k] = 1; badlist[++nb] = k; desc[k] = "missing" }
                for (x = 1; x <= nb; x++) for (y = x + 1; y <= nb; y++) if (badlist[y] < badlist[x]) { t = badlist[x]; badlist[x] = badlist[y]; badlist[y] = t }
                for (x = 1; x <= nb; x++) print badlist[x] " (" desc[badlist[x]] ")"
            }' \
            "$(cat "${SOURCE_DIR}/$1")" "$2" "$3" < "${ROOT_DIR}/$1" 2>/dev/null
    )
}

note_hook_drift() { # $1 = config path relative to the project root
    local layout="" regex="" drift="" fallback=""
    case "$1" in
        .agents/hooks.json)    layout=1; regex='(\.agy|\.gemini/antigravity-cli)/hooks/' ;;
        .devin/hooks.v1.json)  layout=0; regex='\.devin/hooks/' ;;
        .claude/settings.json) layout=2; regex='\.claude/hooks/' ;;
        .codex/hooks.json)     layout=2; regex='\.codex/hooks/' ;;
        .cursor/hooks.json)    layout=2; regex='\.cursor/hooks/' ;;
        .dsh/hooks.json)       layout=2; regex='\.dsh/hooks/' ;;
        .qwen/settings.json)   layout=2; regex='\.qwen/hooks/' ;;
        *) return 0 ;;
    esac
    [[ -e "${ROOT_DIR}/$1" && -e "${SOURCE_DIR}/$1" ]] || return 0
    note_agy_hooks "$1"
    note_codex_sessionstart "$1"
    if ! drift="$(story_hook_drift "$1" "${layout}" "${regex}")"; then
        log "NOTE: $1 was kept but could not be parsed; its STORY hook registrations were not validated."
        log "      Compare it against upstream $1 by hand; keep your custom hooks."
        fallback="$(missing_hooks "${ROOT_DIR}/$1")"
        if [[ -n "${fallback}" ]]; then
            log "NOTE: $1 was kept and does not register the STORY ${fallback} hook."
            log "      Merge the missing hook entry from upstream $1 to enable it."
        fi
        return 0
    fi
    [[ -n "${drift}" ]] || return 0
    drift="${drift//$'\n'/, }"
    log "NOTE: $1 was kept; outdated or missing STORY hook registrations: ${drift}."
    log "      Merge the affected STORY entries from upstream $1; keep your custom hooks."
}

note_kept_config() { # $1 = config path relative to the project root
    note_hook_drift "$1"
    note_resolver_rule "$1"
    note_agy_skills "$1"
    note_devin_imports "$1"
    note_pi_settings "$1"
}

instruction_body() { # $1 = file path, $2 = agents|cursor
    if [[ "$2" == "cursor" ]]; then
        awk '
            NR == 1 && $0 == "---" { fm = 1; next }
            fm && $0 == "---" { fm = 0; skip = 1; next }
            fm { next }
            skip && /^[[:space:]]*$/ { next }
            { skip = 0; print }
        ' "$1"
    else
        cat "$1"
    fi
}

note_instruction_pair_drift() {
    path_selected ".cursor/rules/agent-instructions.mdc" || return 0
    [[ -f "${ROOT_DIR}/AGENTS.md" && -f "${ROOT_DIR}/.cursor/rules/agent-instructions.mdc" ]] || return 0
    if ! diff -q <(instruction_body "${ROOT_DIR}/AGENTS.md" agents) \
                 <(instruction_body "${ROOT_DIR}/.cursor/rules/agent-instructions.mdc" cursor) >/dev/null 2>&1; then
        log "NOTE: AGENTS.md and .cursor/rules/agent-instructions.mdc have diverged from each other; keep their instruction bodies in sync."
    fi
}

FOUND_RETIRED=()
detect_retired_paths() {
    local rel
    FOUND_RETIRED=()
    for rel in "${RETIRED_STORY_PATHS[@]}"; do
        [[ -e "${ROOT_DIR}/${rel}" || -L "${ROOT_DIR}/${rel}" ]] || continue
        path_selected "${rel}" || continue
        [[ ! -e "${SOURCE_DIR}/${rel}" && ! -L "${SOURCE_DIR}/${rel}" ]] || continue
        FOUND_RETIRED+=("${rel}")
    done
}

is_retired_match() { # $1 = relative path; true if covered by FOUND_RETIRED
    local p="$1" r
    for r in ${FOUND_RETIRED[@]+"${FOUND_RETIRED[@]}"}; do
        if [[ "${p}" == "${r}" || "${p}" == "${r}/"* ]]; then
            return 0
        fi
    done
    return 1
}

source_tree_differs() { # $@ = relative paths in SOURCE_DIR; returns 0 if any file is new or differs in ROOT_DIR
    local p rel
    for p in "$@"; do
        [[ -e "${SOURCE_DIR}/${p}" ]] || continue
        while IFS= read -r rel; do
            if [[ ! -e "${ROOT_DIR}/${rel}" && ! -L "${ROOT_DIR}/${rel}" ]]; then
                return 0
            elif ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                return 0
            fi
        done < <(cd "${SOURCE_DIR}" && find -L "${p}" -type f)
    done
    return 1
}

emit_harness_post_notices() {
    if [[ "${CODEX_HOOKS_CHANGED}" == true ]]; then
        log "NOTE: Codex hooks were installed or updated (.codex/hooks*), and Codex runs a project hook only after you approve it."
        log "      Run /hooks in the Codex CLI and approve them — re-approve whenever a hook changes."
    fi
    if [[ "${CODEX_PLUGINS_STATE}" == "new" ]]; then
        log "NOTE: .codex/plugins/story arrived."
        log "      In Codex CLI, run 'codex plugin marketplace add .' then 'codex plugin add story@story', and start a new session."
    elif [[ "${CODEX_PLUGINS_STATE}" == "changed" ]]; then
        log "NOTE: .codex/plugins/story changed."
        log "      Codex runs the copy made at install: run 'codex plugin remove story@story' then 'codex plugin add story@story', and start a new session."
    fi
    if [[ "${KIMI_HOOKS_CHANGED}" == true ]]; then
        log "NOTE: Kimi Code hooks were installed or updated (.kimi-code/hooks/)."
        log "      Run 'bash .kimi-code/hooks/install.sh' to register or refresh STORY's global hooks in ~/.kimi-code/config.toml."
    fi
    if [[ "${KIMI_PLUGINS_STATE}" == "new" ]]; then
        log "NOTE: .kimi-code/plugins/story arrived."
        log "      In Kimi Code, run '/plugins install ./.kimi-code/plugins/story' and '/reload' (or '/new') to register /story and /story-auto."
    elif [[ "${KIMI_PLUGINS_STATE}" == "changed" ]]; then
        log "NOTE: .kimi-code/plugins/story changed."
        log "      In Kimi Code, run '/plugins install ./.kimi-code/plugins/story' and '/reload' (or '/new') to refresh /story and /story-auto."
    fi
    if [[ "${DSH_HOOKS_CHANGED}" == true ]]; then
        log "NOTE: DSH hooks were installed or updated (.dsh/hooks/)."
        log "      Run 'bash .dsh/hooks/install.sh' to register the hook bridge in \$DSH_HOME/cordis.patch.yml (and ensure @deepseek-ai/dsh-hooks-claude-code is in your profile)."
    fi
    if [[ "${DSH_COMMANDS_STATE}" == "new" ]]; then
        log "NOTE: .dsh/commands/story arrived."
        log "      Install into each DSH profile with 'dsh plugin --profile <name> add ./.dsh/commands/story' and restart that profile."
    elif [[ "${DSH_COMMANDS_STATE}" == "changed" ]]; then
        log "NOTE: .dsh/commands/story changed."
        log "      Reinstall into each DSH profile with 'dsh plugin --profile <name> add ./.dsh/commands/story' and restart that profile."
    fi
}

usage() {
    cat <<'EOF'
Usage: bash execs/update.sh [REF | --ref REF] [--harnesses LIST] [--skill NAME] [--force] [--prune-retired]
       bash execs/update.sh --diff|--dry-run [REF | --ref REF] [--harnesses LIST] [--skill NAME] [--force] [--prune-retired]
       bash update.sh [REF | --ref REF] [--harnesses LIST] --adopt

Overwrite STORY-managed content — AGENTS.md and .cursor/rules/, all skill trees,
.agents/scripts/, router plugins/commands/prompts, session hook scripts,
docs/mds/story-workflow/, and every script under execs/ — with files from upstream.
Every local-only file, the thesis's own included, is kept (and extra/obsolete files
under managed paths are reported).

The default ref is main; a branch, tag, or 7–40 hex commit SHA may be supplied
(positionally or via --ref REF). Existing symlinks whose target already matches
upstream bytes and mode are left intact without symlink-to-copy churn. When a
non-diff update replaces this script, it replaces itself atomically and re-execs
once (guarded by STORY_UPDATE_REEXEC=1) so the updated path list takes effect in
the same run.

Hook registration configs (.agents/hooks.json, .claude/settings.json, .codex/hooks.json,
.cursor/hooks.json, .devin/hooks.v1.json, .dsh/hooks.json, .qwen/settings.json),
project configs (.pi/settings.json, .agents/skills.json, .devin/config.json,
.cursorignore), and writing-root configs (latexmkrc, .latexindent.yaml, .editorconfig,
.vscode/settings.json) are installed when missing, kept on ordinary updates (with
structural JSON AST drift notes for hook and project configs), and overwritten only
when --force is passed.

Options:
  --ref REF           Upstream branch, tag, or commit SHA (same as positional REF).
  --harnesses LIST    Comma-separated harnesses (agy, claude, codex, cursor,
                      devin, dsh, kimi, pi, qwen), all, or none.
  --skill NAME        Update only one skill and its runtime helpers.
  --diff, --dry-run   Preview changes without writing. Exit 0 clean, 2 changes, 1 error.
  --prune-retired     Remove known retired STORY artifacts absent from the target ref.
  --force             Overwrite uncommitted edits and kept hook/project/writing configs.
  --adopt             Install STORY into an existing git repository (never overwrites).
  -h, --help          Show this help message.

Upstream repository: STORY_REPOSITORY (environment first, then .env);
default https://github.com/wanghao9610/STORY.git.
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
        --diff|--dry-run)
            DIFF=true
            ;;
        --force)
            FORCE=true
            ;;
        --prune-retired)
            PRUNE_RETIRED=true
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

parse_env_literal() { # $1 = key, $2 = raw value; print a literal without evaluating shell code
    local key="$1" raw="$2" value="" state=unquoted char next i
    raw="${raw#"${raw%%[![:space:]]*}"}"
    if [[ "${raw}" == "'"* ]]; then
        state=single
        raw="${raw:1}"
    elif [[ "${raw}" == '"'* ]]; then
        state=double
        raw="${raw:1}"
    fi

    for (( i = 0; i < ${#raw}; i++ )); do
        char="${raw:i:1}"
        case "${state}" in
            single)
                if [[ "${char}" == "'" ]]; then state=closed; else value+="${char}"; fi ;;
            double)
                case "${char}" in
                    '"') state=closed ;;
                    '$'|'`')
                        fail "Invalid ${key} in ${ENV_DIR}/.env: shell expansion is unsupported; use single quotes for a literal value." ;;
                    $'\\')
                        (( ++i < ${#raw} )) || fail "Invalid ${key} in ${ENV_DIR}/.env: trailing backslash in a double-quoted value."
                        next="${raw:i:1}"
                        case "${next}" in
                            '$'|'`'|'"'|$'\\') value+="${next}" ;;
                            *) value+="\\${next}" ;;
                        esac ;;
                    $'\r'|$'\n')
                        fail "Invalid ${key} in ${ENV_DIR}/.env: values must stay on one line." ;;
                    *) value+="${char}" ;;
                esac ;;
            unquoted)
                case "${char}" in
                    '$'|'`')
                        fail "Invalid ${key} in ${ENV_DIR}/.env: shell expansion is unsupported; use single quotes for a literal value." ;;
                    '~')
                        if [[ -z "${value}" || "${value}" == *: ]]; then
                            fail "Invalid ${key} in ${ENV_DIR}/.env: unquoted tilde expansion is unsupported; quote or escape the literal value."
                        fi
                        value+="${char}" ;;
                    ';'|'&'|'|'|'<'|'>'|'('|')')
                        fail "Invalid ${key} in ${ENV_DIR}/.env: unquoted shell syntax is unsupported; quote or escape the literal value." ;;
                    "'"|'"')
                        fail "Invalid ${key} in ${ENV_DIR}/.env: quotes must enclose the whole value." ;;
                    $'\\')
                        (( ++i < ${#raw} )) || fail "Invalid ${key} in ${ENV_DIR}/.env: trailing backslash in an unquoted value."
                        value+="${raw:i:1}" ;;
                    ' '|$'\t') state=after ;;
                    $'\r'|$'\n')
                        fail "Invalid ${key} in ${ENV_DIR}/.env: values must stay on one line." ;;
                    *) value+="${char}" ;;
                esac ;;
            closed)
                case "${char}" in
                    ' '|$'\t') state=after ;;
                    *) fail "Invalid ${key} in ${ENV_DIR}/.env: unexpected text after the quoted value." ;;
                esac ;;
            after)
                case "${char}" in
                    ' '|$'\t') ;;
                    '#') break ;;
                    *) fail "Invalid ${key} in ${ENV_DIR}/.env: unexpected text after the literal value." ;;
                esac ;;
        esac
    done
    case "${state}" in
        single|double)
            fail "Invalid ${key} in ${ENV_DIR}/.env: unterminated ${state}-quoted value." ;;
    esac
    printf '%s' "${value}"
}

env_value() { # $1 = key; its last assignment in the target .env, empty when it has none
    local key="$1" line="" current found=false first=true
    local bom
    bom="$(printf '\357\273\277')"
    [[ -f "${ENV_DIR}/.env" && -r "${ENV_DIR}/.env" ]] || return 0
    while IFS= read -r current || [[ -n "${current}" ]]; do
        current="${current%$'\r'}"
        if [[ "${first}" == true ]]; then
            first=false
            current="${current#"${bom}"}"
        fi
        current="${current#"${current%%[![:space:]]*}"}"
        case "${current}" in
            export[[:space:]]*) current="${current#export}"; current="${current#"${current%%[![:space:]]*}"}" ;;
        esac
        if [[ "${current}" == "${key}="* ]]; then
            line="${current#*=}"
            found=true
        fi
    done < "${ENV_DIR}/.env"
    [[ "${found}" == true ]] || return 0
    parse_env_literal "${key}" "${line}"
}

# Reject malformed effective file values before fetching or writing.
if [[ -z "${HARNESSES_ARG}" && -z "${STORY_HARNESSES:-}" ]]; then
    env_value STORY_HARNESSES >/dev/null
fi
if [[ -z "${STORY_REPOSITORY:-}" ]]; then
    env_value STORY_REPOSITORY >/dev/null
fi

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
if [[ "${HARNESSES_SPEC}" == "all" ]]; then
    SELECTED_HARNESSES=("${ALL_HARNESSES[@]}")
elif [[ "${HARNESSES_SPEC}" != "none" ]]; then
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
    [[ "${DIFF}" == false ]] || fail "--adopt cannot be combined with --diff/--dry-run."
    [[ "${FORCE}" == false ]] || fail "--adopt cannot be combined with --force."
    [[ "${PRUNE_RETIRED}" == false ]] || fail "--adopt cannot be combined with --prune-retired."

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
    [[ "${PRUNE_RETIRED}" == false ]] || fail "--prune-retired cannot be combined with --skill."
    [[ "${SKILL_NAME}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || \
        fail "Invalid skill name '${SKILL_NAME}'."

    SYNC_PATHS=(".agents/scripts")
    for root in "${SKILL_ROOTS[@]}"; do
        SYNC_PATHS+=("${root}/${SKILL_NAME}")
    done
    SYNC_PATHS+=("${CODEX_MANIFEST_ROOT}/${SKILL_NAME}" ".pi/prompts/${SKILL_NAME}.md")
    SYNC_PATHS+=(".devin/skills/${SKILL_NAME}")
    SYNC_PATHS+=("${PI_SKILL_RUNTIME_PATHS[@]}")
    case "${SKILL_NAME}" in
        story-flow-status|story-outl-planner|story-chap-drafter|story-figs-designer|story-tabs-builder|story-refs-curator|story-cite-auditor|story-clms-auditor|story-depo-packer)
            SYNC_PATHS+=("execs/scpts/inputs.sh") ;;
    esac
    filter_paths "${SYNC_PATHS[@]}"
    SYNC_PATHS=("${FILTERED[@]}")

    SPARSE_PATHS=()
    for path in "${SYNC_PATHS[@]}"; do
        case "${path}" in
            *.sh|*.md) SPARSE_PATHS+=("$(dirname -- "${path}")") ;;
            *)         SPARSE_PATHS+=("${path}") ;;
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

    SPARSE_PATHS=("${DOCS_TREE}" execs .agents "${CODEX_MANIFEST_ROOT}" .vscode)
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
            [[ "${path}" == .devin/skills/* ]] || \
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
        done < <(cd "${SOURCE_DIR}" && find -L "${SYNCED[@]}" -type f | LC_ALL=C sort -u)

        if [[ -z "${SKILL_NAME}" ]]; then
            detect_retired_paths
        else
            FOUND_RETIRED=()
        fi

        while IFS= read -r rel; do
            if [[ ! -e "${SOURCE_DIR}/${rel}" ]]; then
                is_retired_match "${rel}" && continue
                printf '  extra    %s (not in upstream ref; update keeps it)\n' "${rel}"
                kept=$(( kept + 1 ))
            fi
        done < <(cd "${ROOT_DIR}" && find -L "${SYNCED[@]}" -type f 2>/dev/null | LC_ALL=C sort -u)

        if [[ -z "${SKILL_NAME}" ]]; then
            while IFS= read -r rel; do
                if [[ ! -e "${ROOT_DIR}/${rel}" && ! -L "${ROOT_DIR}/${rel}" ]]; then
                    printf '  new      %s (%s)\n' "${rel}" "$(config_kind "${rel}")"
                    added=$(( added + 1 ))
                elif ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                    if [[ "${FORCE}" == true ]]; then
                        printf '  differs  %s (%s; --force overwrites it)\n' "${rel}" "$(config_kind "${rel}")"
                        changed=$(( changed + 1 ))
                    else
                        printf '  config   %s (differs from upstream; update never overwrites it)\n' "${rel}"
                        note_kept_config "${rel}"
                    fi
                fi
            done < <(harness_rels)

            for rel in ${FOUND_RETIRED[@]+"${FOUND_RETIRED[@]}"}; do
                if [[ "${PRUNE_RETIRED}" == true ]]; then
                    printf '  retired  %s (retired STORY artifact; --prune-retired removes it)\n' "${rel}"
                    changed=$(( changed + 1 ))
                else
                    printf '  retired  %s (retired STORY artifact; remove manually or re-run with --prune-retired)\n' "${rel}"
                fi
            done
        fi

        if (( changed + added > 0 )); then
            hint="bash execs/update.sh"
            [[ "${REF_SET}" == false ]] || hint="${hint} ${STORY_REF}"
            [[ -z "${SKILL_NAME}" ]] || hint="${hint} --skill ${SKILL_NAME}"
            [[ -z "${HARNESSES_ARG}" ]] || hint="${hint} --harnesses ${HARNESSES_ARG}"
            [[ "${FORCE}" == false ]] || hint="${hint} --force"
            [[ "${PRUNE_RETIRED}" == false ]] || hint="${hint} --prune-retired"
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

    # Self-update atomically first and re-exec once (STORY_UPDATE_REEXEC=1) so any
    # newly added upstream paths take effect in the same run.
    TAR_PATHS=()
    SELF_SYNCED=false
    for path in "${SYNCED[@]}"; do
        if [[ "${path}" == "${SELF_PATH}" ]]; then
            SELF_SYNCED=true
        elif [[ "${path}" == ".agents/plugins/marketplace.json" ]]; then
            continue
        else
            TAR_PATHS+=("${path}")
        fi
    done

    SELF_REPLACED=false
    if [[ "${SELF_SYNCED}" == true ]] && \
       ! cmp -s "${SOURCE_DIR}/${SELF_PATH}" "${ROOT_DIR}/${SELF_PATH}"; then
        SELF_TMP="${ROOT_DIR}/${SELF_PATH}.new.$$"
        cp -p "${SOURCE_DIR}/${SELF_PATH}" "${SELF_TMP}"
        mv -f "${SELF_TMP}" "${ROOT_DIR}/${SELF_PATH}"
        SELF_TMP=""
        SELF_REPLACED=true
        if [[ "${STORY_UPDATE_REEXEC:-0}" != "1" && "${_STORY_UPDATE_REEXEC:-0}" != "1" ]]; then
            log "Updated ${SELF_PATH} from upstream; re-executing with the new updater to finish syncing in one pass."
            rm -rf -- "${TEMP_DIR}"
            trap - EXIT
            exec env STORY_UPDATE_REEXEC=1 "${BASH:-bash}" "${ROOT_DIR}/${SELF_PATH}" ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}
        fi
    fi

    TAR_CREATE_ARGS=(-ch)
    TAR_HELP="$(tar --help 2>/dev/null || true)"
    case "${TAR_HELP}" in
        *--hard-dereference*) TAR_CREATE_ARGS+=(--hard-dereference) ;;
    esac

    if [[ -z "${SKILL_NAME}" ]]; then
        if is_selected codex; then
            if source_tree_differs ".codex/hooks"; then
                CODEX_HOOKS_CHANGED=true
            fi
            if [[ -d "${SOURCE_DIR}/.codex/plugins/story" ]]; then
                if [[ ! -d "${ROOT_DIR}/.codex/plugins/story" ]]; then
                    CODEX_PLUGINS_STATE="new"
                elif source_tree_differs ".codex/plugins/story"; then
                    CODEX_PLUGINS_STATE="changed"
                fi
            fi
        fi
        if is_selected kimi; then
            if source_tree_differs ".kimi-code/hooks" ".kimi-code/hooks.example.toml"; then
                KIMI_HOOKS_CHANGED=true
            fi
            if [[ -d "${SOURCE_DIR}/.kimi-code/plugins/story" ]]; then
                if [[ ! -d "${ROOT_DIR}/.kimi-code/plugins/story" ]]; then
                    KIMI_PLUGINS_STATE="new"
                elif source_tree_differs ".kimi-code/plugins/story"; then
                    KIMI_PLUGINS_STATE="changed"
                fi
            fi
        fi
        if is_selected dsh; then
            if source_tree_differs ".dsh/hooks" ".dsh/cordis.patch.yml"; then
                DSH_HOOKS_CHANGED=true
            fi
            if [[ -d "${SOURCE_DIR}/.dsh/commands/story" ]]; then
                if [[ ! -d "${ROOT_DIR}/.dsh/commands/story" ]]; then
                    DSH_COMMANDS_STATE="new"
                elif source_tree_differs ".dsh/commands/story"; then
                    DSH_COMMANDS_STATE="changed"
                fi
            fi
        fi
    fi

    # 3-stage delta extraction with zero symlink-to-copy churn:
    #   Pass 0: .codex/skills (target of .agents/skills/*/agents/openai.yaml symlinks)
    #   Pass 1: shared paths (.agents/*, AGENTS.md, docs/*, execs/*)
    #   Pass 2: remaining harness trees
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
            if [[ -L "${ROOT_DIR}/${rel}" ]]; then
                rm -f -- "${ROOT_DIR}/${rel}"
            fi
        done < "${list_file}"
        COPYFILE_DISABLE=1 tar -C "${SOURCE_DIR}" "${TAR_CREATE_ARGS[@]}" -f "${ARCHIVE_FILE}" -T "${list_file}"
        COPYFILE_DISABLE=1 tar -C "${ROOT_DIR}" -xf "${ARCHIVE_FILE}"
        rm -f -- "${ARCHIVE_FILE}"
    }

    sync_path_stage() {
        local list_file="$1" rel
        shift
        (( $# > 0 )) || return 0
        : > "${list_file}"
        while IFS= read -r rel; do
            [[ -n "${rel}" ]] || continue
            files_match "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}" || printf '%s\n' "${rel}" >> "${list_file}"
        done < <(cd "${SOURCE_DIR}" && find -L "$@" -type f | LC_ALL=C sort -u)
        extract_changed_list "${list_file}"
    }

    CODEX_SKILL_PATHS=()
    SHARED_TAR_PATHS=()
    OTHER_TAR_PATHS=()
    for path in ${TAR_PATHS[@]+"${TAR_PATHS[@]}"}; do
        case "${path}" in
            .codex/skills|.codex/skills/*) CODEX_SKILL_PATHS+=("${path}") ;;
            .agents/*|AGENTS.md|docs/*|execs/*) SHARED_TAR_PATHS+=("${path}") ;;
            *) OTHER_TAR_PATHS+=("${path}") ;;
        esac
    done

    sync_path_stage "${TEMP_DIR}/codex-skills.list" ${CODEX_SKILL_PATHS[@]+"${CODEX_SKILL_PATHS[@]}"}
    sync_path_stage "${TEMP_DIR}/shared.list" ${SHARED_TAR_PATHS[@]+"${SHARED_TAR_PATHS[@]}"}
    sync_path_stage "${TEMP_DIR}/other.list" ${OTHER_TAR_PATHS[@]+"${OTHER_TAR_PATHS[@]}"}

    if [[ -z "${SKILL_NAME}" ]] && is_selected codex; then
        link_codex_marketplace
    fi

    if [[ -z "${SKILL_NAME}" ]]; then
        while IFS= read -r rel; do
            if [[ ! -e "${ROOT_DIR}/${rel}" && ! -L "${ROOT_DIR}/${rel}" ]]; then
                mkdir -p "$(dirname -- "${ROOT_DIR}/${rel}")"
                cp -p "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"
                log "Installed ${rel} ($(config_kind "${rel}"))"
                [[ "${rel}" != ".codex/hooks.json" ]] || CODEX_HOOKS_CHANGED=true
                [[ "${rel}" != ".dsh/hooks.json" ]] || DSH_HOOKS_CHANGED=true
            elif [[ "${FORCE}" == true ]]; then
                if ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                    [[ "${rel}" != ".codex/hooks.json" ]] || CODEX_HOOKS_CHANGED=true
                    [[ "${rel}" != ".dsh/hooks.json" ]] || DSH_HOOKS_CHANGED=true
                fi
                cp -p "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"
                log "Overwrote ${rel} ($(config_kind "${rel}"); --force), including any settings you added to it."
            elif ! cmp -s "${SOURCE_DIR}/${rel}" "${ROOT_DIR}/${rel}"; then
                note_kept_config "${rel}"
            fi
        done < <(harness_rels)

        detect_retired_paths
        if (( ${#FOUND_RETIRED[@]} > 0 )); then
            if [[ "${PRUNE_RETIRED}" == true ]]; then
                for rel in "${FOUND_RETIRED[@]}"; do
                    rm -rf -- "${ROOT_DIR:?}/${rel:?}"
                    log "Removed retired STORY path: ${rel}"
                done
            else
                log "NOTE: retired STORY artifacts are present and were left untouched: ${FOUND_RETIRED[*]}."
                log "      Remove them manually or re-run with 'bash execs/update.sh --prune-retired'."
            fi
        fi
    fi

    # Report extra/obsolete local files under managed trees (never deleted automatically;
    # retired paths already reported/pruned above are excluded to avoid duplicate noise).
    EXTRA_LOCAL=()
    while IFS= read -r rel; do
        [[ -n "${rel}" ]] || continue
        if [[ ! -e "${SOURCE_DIR}/${rel}" ]]; then
            is_retired_match "${rel}" && continue
            EXTRA_LOCAL+=("${rel}")
        fi
    done < <(cd "${ROOT_DIR}" && find -L "${SYNCED[@]}" -type f 2>/dev/null | LC_ALL=C sort -u)
    if (( ${#EXTRA_LOCAL[@]} > 0 )); then
        log "NOTE: ${#EXTRA_LOCAL[@]} extra/obsolete file(s) under STORY-managed paths are not in upstream ref '${STORY_REF}' (kept; remove manually if obsolete):"
        for rel in "${EXTRA_LOCAL[@]}"; do
            log "      ${rel}"
        done
    fi

    log "Updated: ${SYNCED[*]}"
    emit_harness_post_notices
    if [[ "${SELF_REPLACED}" == true ]]; then
        log "NOTE: ${SELF_PATH} itself changed again during the re-run."
        log "      Run it once more if upstream moved during this update."
    fi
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
    case "${rel}" in
        .codex/hooks/*|.codex/hooks.json) CODEX_HOOKS_CHANGED=true ;;
        .codex/plugins/story/*) CODEX_PLUGINS_STATE="new" ;;
        .kimi-code/hooks/*|.kimi-code/hooks.example.toml) KIMI_HOOKS_CHANGED=true ;;
        .kimi-code/plugins/story/*) KIMI_PLUGINS_STATE="new" ;;
        .dsh/hooks/*|.dsh/hooks.json|.dsh/cordis.patch.yml) DSH_HOOKS_CHANGED=true ;;
        .dsh/commands/story/*) DSH_COMMANDS_STATE="new" ;;
    esac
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
if path_selected ".cursor/rules/agent-instructions.mdc" && \
   [[ -e "${ROOT_DIR}/.cursor/rules/agent-instructions.mdc" && -e "${SOURCE_DIR}/.cursor/rules/agent-instructions.mdc" ]] && \
   ! cmp -s "${SOURCE_DIR}/.cursor/rules/agent-instructions.mdc" "${ROOT_DIR}/.cursor/rules/agent-instructions.mdc"; then
    log "NOTE: your .cursor/rules/agent-instructions.mdc was kept and differs from upstream."
    log "      Compare against upstream .cursor/rules/agent-instructions.mdc and merge what you want."
    log "      Adopt keeps it, but a later 'bash execs/update.sh' overwrites it."
fi
note_instruction_pair_drift

if [[ -e "${ROOT_DIR}/.gitignore" ]] && \
   ! cmp -s "${SOURCE_DIR}/.gitignore" "${ROOT_DIR}/.gitignore"; then
    git init -q --bare --template= "${TEMP_DIR}/ignore-probe.git"
    kept_rules_ignore() {
        GIT_DIR="${TEMP_DIR}/ignore-probe.git" GIT_WORK_TREE="${ROOT_DIR}" \
            git -C "${ROOT_DIR}" -c core.excludesFile=/dev/null check-ignore -q --no-index -- "$1"
    }
    unignored=()
    kept_rules_ignore ".env" || unignored+=(".env")
    gitignore_trees=(wkdrs .story/memory/local)
    if is_selected pi; then
        gitignore_trees+=(.pi/npm .pi/git .pi/sessions)
    fi
    for tree in "${gitignore_trees[@]}"; do
        kept_rules_ignore "${tree}/probe" || unignored+=("${tree}/")
    done
    if (( ${#unignored[@]} > 0 )); then
        log "NOTE: your .gitignore was kept and does not ignore ${unignored[*]}."
        log "      Add them before committing, or machine-local config, builds, reports, Pi runtime files, or one machine's own notes enter history."
    fi
    if kept_rules_ignore "mates/manual/probe.log"; then
        log "NOTE: your .gitignore was kept and ignores evidence under mates/ (mates/manual/probe.log matches)."
        log "      Add '!/mates/**' after its LaTeX build-file rules and before any .DS_Store rule, with a .env line right after it, or a registered log or output file never enters history."
    fi
fi

for cfg in "${HARNESS_FILES[@]}"; do
    if ! path_selected "${cfg}" || [[ ! -e "${ROOT_DIR}/${cfg}" ]]; then
        continue
    fi
    if [[ -e "${SOURCE_DIR}/${cfg}" ]] && ! cmp -s "${SOURCE_DIR}/${cfg}" "${ROOT_DIR}/${cfg}"; then
        note_kept_config "${cfg}"
    fi
done
emit_harness_post_notices

log "Next: confirm degree_level in degree/profile.tex, copy .env.example to .env, then run story-proj-adopt in your agent to wire the thesis up."
