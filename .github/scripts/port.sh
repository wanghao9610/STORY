#!/usr/bin/env bash
# Materialize the six harness-owned skill trees, Pi prompt templates, Devin
# explicit-only wrappers, and Cursor's mirrored AGENTS.md rule from the neutral
# source under .agents/skills and AGENTS.md. Byte-identical files are relative
# symlinks back to .agents; SKILL.md frontmatter stays harness-owned wherever a
# tree needs the slash-only guard, the argument-hint only .claude and .qwen
# read, or a Claude-only field.
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
cd "${ROOT_DIR}"

MODE="check"
PRINT_SKILL=""
case "${1:-}" in
    "") ;;
    --check)
        if (( $# > 1 )); then
            printf 'port.sh: unexpected extra argument: %s\n' "$2" >&2
            exit 2
        fi
        MODE="check"
        ;;
    --write)
        if (( $# > 1 )); then
            printf 'port.sh: unexpected extra argument: %s\n' "$2" >&2
            exit 2
        fi
        MODE="write"
        ;;
    --print-claude-frontmatter)
        if (( $# > 2 )); then
            printf 'port.sh: unexpected extra argument: %s\n' "$3" >&2
            exit 2
        fi
        MODE="print-claude-frontmatter"
        PRINT_SKILL="${2:-}"
        ;;
    -h|--help)
        printf 'Usage: bash .github/scripts/port.sh [--check | --write | --print-claude-frontmatter [SKILL] | -h | --help]\n\n'
        sed -n '2,7p' "${BASH_SOURCE[0]}"
        printf '\nOptions:\n'
        printf '  --check                             Verify generated manifests, Pi prompts, Devin wrappers, Cursor rule, links, and stale files (default).\n'
        printf '  --write                             Regenerate harness trees, links, wrappers, and Cursor rule, and prune stale generated entries.\n'
        printf '  --print-claude-frontmatter [SKILL]  Print Claude-only frontmatter lines for SKILL (or `<skill><tab><line>` for all skills).\n'
        printf '  -h, --help                          Show this help message.\n'
        exit 0
        ;;
    *)
        printf 'port.sh: unknown option: %s\n' "$1" >&2
        exit 2
        ;;
esac

SOURCE_ROOT=".agents/skills"
CODEX_ROOT=".codex/skills"
DEVIN_ROOT=".devin/skills"
CURSOR_RULE=".cursor/rules/agent-instructions.mdc"
TREES=(.claude/skills .cursor/skills .dsh/skills .kimi-code/skills .pi/skills .qwen/skills)
FAILURES=0
WRITTEN=0
PORT_TEMPS=()

cleanup_temps() {
    local f
    for f in ${PORT_TEMPS[@]+"${PORT_TEMPS[@]}"}; do
        rm -f -- "${f}"
    done
}
trap cleanup_temps EXIT

make_temp_for() { # $1 = destination path; sets PORT_TMP (beside destination in write mode, TMPDIR in check mode)
    local destination="$1"
    if [[ "${MODE}" == "write" ]]; then
        mkdir -p "${destination%/*}"
        PORT_TMP="$(mktemp "${destination}.tmp.XXXXXX")"
    else
        PORT_TMP="$(mktemp "${TMPDIR:-/tmp}/story-port.XXXXXX")"
    fi
    PORT_TEMPS+=("${PORT_TMP}")
}

fail() {
    printf 'FAIL  %s\n' "$*"
    FAILURES=$((FAILURES + 1))
}

list_skills() {
    find "${SOURCE_ROOT}" -mindepth 1 -maxdepth 1 -type d -name 'story-*' -exec basename {} \; | sort
}

has_line() { # $1 = newline-separated list, $2 = exact line to search
    [[ -n "$1" ]] && printf '%s\n' "$1" | grep -qxF -- "$2"
}

is_slash_only() {
    grep -Eq '^[[:space:]]*allow_implicit_invocation:[[:space:]]*false[[:space:]]*$' \
        "${CODEX_ROOT}/$1/agents/openai.yaml"
}

# Only Claude Code and Qwen Code read argument-hint from skill frontmatter. It is
# kept out of the neutral source because .agents is Codex's discovery root, whose
# manifest validator rejects the key outright, and because Cursor, Kimi, DSH, and
# Pi would carry an inert field nothing reports. See .github/CONTRIBUTING.md.
takes_argument_hint() { # $1 = tree
    case "$1" in
        .claude/skills|.qwen/skills) return 0 ;;
        *) return 1 ;;
    esac
}

# One shape for the whole roster: <skill> [TARGET] [DESCRIPTION] [involve=<level>]
# (writing workflow conventions §7), written as STAR and STAGE write theirs.
# Uppercase placeholders are positional values the author supplies, lowercase
# words are literal modes, and a <lowercase> placeholder is the value after a
# key= or a mode; [] marks what may be left out, ... a repeat. The manifest is
# English only, so the hint is too. The involve token names the level worth
# switching to for this skill (low to ask less, high to weigh each call), or
# <level> where no level is suggested; the default still comes from INVOLVE in
# .env. This table holds the target part and that level.
argument_hint() { # $1 = skill
    local target level
    case "$1" in
        story-chap-drafter)  target='(CHAPTER | FILE | trace CHAPTER)'; level='low' ;;
        story-cite-auditor)  target='[CHAPTER | full]'; level='<level>' ;;
        story-clms-auditor)  target='[CHAPTER | CLAIM_ID[,CLAIM_ID...] | full]'; level='<level>' ;;
        story-copy-editor)   target='[CHAPTER | FILE | full | style]'; level='low' ;;
        story-defn-builder)  target='[MILESTONE]'; level='high' ;;
        story-depo-packer)   target='MILESTONE'; level='high' ;;
        story-evid-curator)  target='[check | import source=<path> [slug=<name>] | register path=<file>...]'; level='low' ;;
        story-exam-reviewer) target='[MILESTONE]'; level='<level>' ;;
        story-figs-designer) target='[FIGURE | new]'; level='low' ;;
        story-flow-status)   target=''; level='<level>' ;;
        story-outl-planner)  target=''; level='high' ;;
        story-proj-adopt)    target='[SOURCE_PATH]'; level='low' ;;
        story-refs-curator)  target='[PAPER... | CHAPTER | reconcile]'; level='low' ;;
        story-revs-resolver) target='[MILESTONE]'; level='high' ;;
        story-syns-coach)    target=''; level='high' ;;
        story-tabs-builder)  target='[TABLE | new]'; level='low' ;;
        *) return 1 ;;
    esac
    printf '%s[DESCRIPTION] [involve=%s]' "${target:+${target} }" "${level}"
}

# Frontmatter only Claude Code reads, one table per skill like argument_hint():
# `key: value` lines, rendered into .claude/skills alone, right after the name
# (and the guard, where there is one). The neutral source cannot carry them —
# .agents is Codex's discovery root, whose validator rejects unknown keys — and
# no other tree reads them. story-flow-status runs a read-only scan, so its
# Claude copy asks for medium reasoning effort (conventions §11).
claude_frontmatter() { # $1 = skill
    case "$1" in
        story-flow-status) printf 'effort: medium' ;;
        *) ;;
    esac
}

if [[ "${MODE}" == "print-claude-frontmatter" ]]; then
    if [[ -n "${PRINT_SKILL}" ]]; then
        out="$(claude_frontmatter "${PRINT_SKILL}")"
        [[ -n "${out}" ]] && printf '%s\n' "${out}"
        exit 0
    fi
    while IFS= read -r skill; do
        [[ -n "${skill}" ]] || continue
        out="$(claude_frontmatter "${skill}")"
        [[ -n "${out}" ]] || continue
        while IFS= read -r line; do
            [[ -n "${line}" ]] && printf '%s\t%s\n' "${skill}" "${line}"
        done <<< "${out}"
    done < <(list_skills)
    exit 0
fi

yaml_double_quote() { # $1 = plain scalar text -> safe YAML double-quoted string
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    printf '"%s"' "${s}"
}

relative_link() { # $1 = destination path, $2 = source path from repository root
    local destination="$1"
    local source="$2"
    local directory="${destination%/*}"
    local up="../"
    local rest="${directory}"
    while [[ "${rest}" == */* ]]; do
        up="../${up}"
        rest="${rest#*/}"
    done
    printf '%s%s' "${up}" "${source}"
}

install_link() { # $1 = destination, $2 = source
    local destination="$1"
    local source="$2"
    local wanted
    wanted="$(relative_link "${destination}" "${source}")"
    if [[ -L "${destination}" && "$(readlink "${destination}")" == "${wanted}" ]]; then
        return 0
    fi
    if [[ "${MODE}" == "write" ]]; then
        mkdir -p "${destination%/*}"
        local temporary="${destination}.link.$$"
        PORT_TEMPS+=("${temporary}")
        ln -s "${wanted}" "${temporary}"
        mv -f "${temporary}" "${destination}"
        WRITTEN=$((WRITTEN + 1))
    else
        fail "${destination} must link to ${wanted}"
    fi
}

install_generated_file() { # $1 = temp file, $2 = destination, $3 = failure message
    local temporary="$1"
    local destination="$2"
    local message="$3"
    if [[ -f "${destination}" && ! -L "${destination}" ]] && cmp -s "${temporary}" "${destination}"; then
        rm -f "${temporary}"
        return 0
    fi
    if [[ "${MODE}" == "write" ]]; then
        mkdir -p "${destination%/*}"
        chmod 0644 "${temporary}"
        mv -f "${temporary}" "${destination}"
        WRITTEN=$((WRITTEN + 1))
    else
        rm -f "${temporary}"
        fail "${message}"
    fi
}

render_manifest() { # $1 = neutral manifest, $2 = destination, $3 = true|false guard, $4 = argument hint, $5 = Claude-only lines
    local source="$1"
    local destination="$2"
    local guard="$3"
    local hint="$4"
    local extra="${5:-}"
    local temporary wanted
    make_temp_for "${destination}"
    temporary="${PORT_TMP}"
    # Hint and Claude-only lines travel through the environment, which keeps
    # their newlines and backslashes literal where awk -v would expand them.
    # argument-hint is emitted only once the full `description:` scalar (single-
    # line or multi-line `>-` / `|`) finishes, before the next key or `---`.
    if ! PORT_HINT="${hint}" PORT_EXTRA="${extra}" awk -v guard="${guard}" '
        BEGIN { hint = ENVIRON["PORT_HINT"]; extra = ENVIRON["PORT_EXTRA"] }
        {
            is_delim = ($0 ~ /^---[[:space:]]*$/)
            if (in_desc && (is_delim || $0 ~ /^[^[:space:]]/)) {
                if (hint != "" && !hinted) {
                    printf "argument-hint: \"%s\"\n", hint
                    hinted = 1
                }
                in_desc = 0
            }
            if (is_delim) boundary++
            if (boundary == 1 && !in_desc && /^description:/) in_desc = 1
            print
            if (boundary == 1 && guard == "true" && !guarded && /^name:[[:space:]]*story-/) {
                print "disable-model-invocation: true"
                guarded = 1
            }
            if (boundary == 1 && extra != "" && !extended && /^name:[[:space:]]*story-/) {
                print extra
                extended = 1
            }
        }
        END {
            if (guard == "true" && !guarded) exit 3
            if (hint != "" && !hinted) exit 4
            if (extra != "" && !extended) exit 5
        }
    ' "${source}" > "${temporary}"; then
        rm -f "${temporary}"
        fail "${source} frontmatter has no anchor line for the ${destination} render"
        return 0
    fi

    wanted="the neutral manifest"
    [[ "${guard}" == "true" ]] && wanted="${wanted} plus the slash-only guard"
    [[ -n "${hint}" ]] && wanted="${wanted} plus its argument-hint"
    [[ -n "${extra}" ]] && wanted="${wanted} plus its Claude-only frontmatter"

    install_generated_file "${temporary}" "${destination}" "${destination} must be ${wanted}"
}

neutral_description() { # $1 = neutral SKILL.md -> unfolded single-line description
    LC_ALL=C awk '
        { sub(/\r$/, "") }
        NR == 1 { if ($0 !~ /^---[[:space:]]*$/) exit 1; next }
        /^---[[:space:]]*$/ { exit }
        !in_desc && /^description:[[:space:]]*/ {
            val = $0
            sub(/^description:[[:space:]]*/, "", val)
            if (val ~ /^[>|][-+]?[[:space:]]*$/) {
                in_desc = 1
                next
            }
            sub(/[[:space:]]+$/, "", val)
            out = val
            exit
        }
        in_desc {
            if ($0 ~ /^[[:space:]]+/) {
                line = $0
                sub(/^[[:space:]]+/, "", line)
                sub(/[[:space:]]+$/, "", line)
                out = (out == "" ? line : out " " line)
                next
            }
            if ($0 ~ /^[[:space:]]*$/) next
            exit
        }
        END {
            if (out == "") exit 1
            print out
        }
    ' "$1"
}

render_devin_wrapper() { # $1 = explicit-only skill name
    local skill="$1"
    local source="${SOURCE_ROOT}/${skill}/SKILL.md"
    local destination="${DEVIN_ROOT}/${skill}/SKILL.md"
    local description temporary
    if ! description="$(neutral_description "${source}")" || [[ -z "${description}" ]]; then
        fail "no description is defined in ${source}"
        return 0
    fi
    make_temp_for "${destination}"
    temporary="${PORT_TMP}"
    {
        printf '%s\n' '---'
        printf 'name: %s\n' "${skill}"
        printf 'description: >-\n'
        printf '  %s\n' "${description}"
        printf 'triggers:\n'
        printf '  - user\n'
        printf '%s\n\n' '---'
        printf 'Read `.agents/skills/%s/SKILL.md` from the project root in full and follow it as this skill.\n\n' "${skill}"
        printf 'This copy exists so that Devin starts `%s` only when the user types `/%s`: the skill is marked † in the conventions roster, and the shared manifest it shadows carries no field that keeps Devin from starting it on its own. Pass the invocation through unchanged.\n' "${skill}" "${skill}"
    } > "${temporary}"
    install_generated_file "${temporary}" "${destination}" \
        "${destination} does not match the generated Devin explicit-only wrapper for ${skill}"
}

render_cursor_rule() {
    local destination="${CURSOR_RULE}"
    local temporary
    if [[ ! -f "AGENTS.md" ]]; then
        fail "AGENTS.md is missing; cannot sync ${destination}"
        return 0
    fi
    make_temp_for "${destination}"
    temporary="${PORT_TMP}"
    {
        printf '%s\n' '---'
        printf 'description: STORY master\x27s and doctoral thesis-workflow agent instructions\n'
        printf 'alwaysApply: true\n'
        printf '%s\n\n' '---'
        cat "AGENTS.md"
    } > "${temporary}"
    install_generated_file "${temporary}" "${destination}" \
        "${destination} has drifted from AGENTS.md"
}

pi_short_description() { # $1 = skill
    local manifest="${CODEX_ROOT}/$1/agents/openai.yaml"
    LC_ALL=C awk '
        /^[[:space:]]*short_description:[[:space:]]*/ {
            val = $0
            sub(/^[[:space:]]*short_description:[[:space:]]*/, "", val)
            sub(/\r$/, "", val)
            sub(/[[:space:]]+$/, "", val)
            if (val ~ /^".*"$/ || val ~ /^\047.*\047$/) val = substr(val, 2, length(val) - 2)
            print val
            found = 1
            exit
        }
        END { if (!found) exit 1 }
    ' "${manifest}"
}

render_pi_prompt() { # $1 = skill name
    local skill="$1"
    local destination=".pi/prompts/${skill}.md"
    local description hint temporary
    if ! description="$(pi_short_description "${skill}")" || [[ -z "${description}" ]]; then
        fail "no short_description is defined in ${CODEX_ROOT}/${skill}/agents/openai.yaml"
        return 0
    fi
    # argument-hint is a prompt-template field in Pi even though it is not a skill
    # one, so the per-skill hint belongs here rather than in .pi/skills.
    if ! hint="$(argument_hint "${skill}")"; then
        fail "no argument-hint is defined for ${skill}"
        return 0
    fi
    make_temp_for "${destination}"
    temporary="${PORT_TMP}"
    {
        printf '%s\n' '---'
        printf 'description: %s\n' "$(yaml_double_quote "${description}")"
        printf 'argument-hint: %s\n' "$(yaml_double_quote "${hint}")"
        printf '%s\n' '---' ''
        printf 'Read `.pi/skills/%s/SKILL.md` in full and follow it as this run\x27s instructions.\n\n' "${skill}"
        printf 'This run\x27s argument, between the brackets: [$@]\n\n'
        printf 'Empty brackets mean no argument was given; use the skill\x27s documented no-argument behavior.\n'
    } > "${temporary}"
    install_generated_file "${temporary}" "${destination}" \
        "${destination} is not the generated Pi entry point for ${skill}"
}

prune_stale() { # $1 = skills list, $2 = slash_only_skills list
    local skills_list="$1"
    local slash_only_list="$2"
    local tree entry base rel skill

    # 1. Stale skills and stale files/scripts inside the 6 generated skill trees.
    for tree in "${TREES[@]}"; do
        [[ -d "${tree}" ]] || continue
        while IFS= read -r entry; do
            [[ -n "${entry}" ]] || continue
            base="${entry##*/}"
            if ! has_line "${skills_list}" "${base}"; then
                if [[ "${MODE}" == "write" ]]; then
                    rm -rf -- "${entry}"
                    WRITTEN=$((WRITTEN + 1))
                else
                    fail "${entry} is stale (no longer in ${SOURCE_ROOT})"
                fi
                continue
            fi
            skill="${base}"
            while IFS= read -r file; do
                [[ -n "${file}" ]] || continue
                rel="${file#"${tree}/${skill}/"}"
                if [[ "${rel}" == agents/* || ! -f "${SOURCE_ROOT}/${skill}/${rel}" ]]; then
                    if [[ "${MODE}" == "write" ]]; then
                        rm -f -- "${file}"
                        WRITTEN=$((WRITTEN + 1))
                    else
                        fail "${file} is stale (no longer in ${SOURCE_ROOT}/${skill})"
                    fi
                fi
            done < <(find "${tree}/${skill}" \( -type f -o -type l \) | sort)
            if [[ "${MODE}" == "write" ]]; then
                find "${tree}/${skill}" -mindepth 1 -type d -empty -delete 2>/dev/null || true
            fi
        done < <(find "${tree}" -mindepth 1 -maxdepth 1 -name 'story-*' | sort)
    done

    # 2. Stale Pi per-skill prompt templates (keep story.md and story-auto.md).
    if [[ -d ".pi/prompts" ]]; then
        while IFS= read -r entry; do
            [[ -n "${entry}" ]] || continue
            base="${entry##*/}"
            [[ "${base}" == "story-auto.md" ]] && continue
            skill="${base%.md}"
            if ! has_line "${skills_list}" "${skill}"; then
                if [[ "${MODE}" == "write" ]]; then
                    rm -f -- "${entry}"
                    WRITTEN=$((WRITTEN + 1))
                else
                    fail "${entry} is stale (no longer in ${SOURCE_ROOT})"
                fi
            fi
        done < <(find .pi/prompts -mindepth 1 -maxdepth 1 -name 'story-*.md' | sort)
    fi

    # 3. Stale Devin explicit-only wrappers (keep story/ and story-auto/).
    if [[ -d "${DEVIN_ROOT}" ]]; then
        while IFS= read -r entry; do
            [[ -n "${entry}" ]] || continue
            base="${entry##*/}"
            [[ "${base}" == "story-auto" ]] && continue
            if ! has_line "${slash_only_list}" "${base}"; then
                if [[ "${MODE}" == "write" ]]; then
                    rm -rf -- "${entry}"
                    WRITTEN=$((WRITTEN + 1))
                else
                    fail "${entry} is stale (not an explicit-only skill in ${SOURCE_ROOT})"
                fi
            fi
        done < <(find "${DEVIN_ROOT}" -mindepth 1 -maxdepth 1 -name 'story-*' | sort)
    fi
}

skills="$(list_skills)"
if [[ -z "${skills}" ]]; then
    fail "${SOURCE_ROOT} contains no story-* skills"
fi

slash_only_skills=""
while IFS= read -r skill; do
    [[ -n "${skill}" ]] || continue

    # Codex metadata belongs to Codex. The neutral root links to it only because
    # Codex discovers project skills at .agents/skills.
    neutral_manifest="${SOURCE_ROOT}/${skill}/agents/openai.yaml"
    codex_manifest="${CODEX_ROOT}/${skill}/agents/openai.yaml"
    if [[ "${MODE}" == "write" && ! -e "${codex_manifest}" ]]; then
        if [[ -f "${neutral_manifest}" && ! -L "${neutral_manifest}" ]]; then
            mkdir -p "${codex_manifest%/*}"
            mv "${neutral_manifest}" "${codex_manifest}"
            WRITTEN=$((WRITTEN + 1))
        else
            fail "missing Codex manifest for ${skill}"
            continue
        fi
    fi
    if [[ ! -f "${codex_manifest}" ]]; then
        fail "missing ${codex_manifest}"
        continue
    fi
    install_link "${neutral_manifest}" "${codex_manifest}"

    guard=false
    if is_slash_only "${skill}"; then
        guard=true
        slash_only_skills="${slash_only_skills}${slash_only_skills:+$'\n'}${skill}"
    fi

    for tree in "${TREES[@]}"; do
        while IFS= read -r source; do
            rel="${source#"${SOURCE_ROOT}/${skill}/"}"
            [[ "${rel}" == agents/* ]] && continue
            destination="${tree}/${skill}/${rel}"
            if [[ "${rel}" != SKILL.md ]]; then
                install_link "${destination}" "${source}"
                continue
            fi
            hint=""
            if takes_argument_hint "${tree}" && ! hint="$(argument_hint "${skill}")"; then
                fail "no argument-hint is defined for ${skill}"
                continue
            fi
            extra=""
            [[ "${tree}" == .claude/skills ]] && extra="$(claude_frontmatter "${skill}")"
            if [[ "${guard}" == "true" || -n "${hint}" || -n "${extra}" ]]; then
                render_manifest "${source}" "${destination}" "${guard}" "${hint}" "${extra}"
            else
                install_link "${destination}" "${source}"
            fi
        done < <(find -L "${SOURCE_ROOT}/${skill}" -type f | sort)
    done
    render_pi_prompt "${skill}"
    if [[ "${guard}" == "true" ]]; then
        render_devin_wrapper "${skill}"
    fi
done <<< "${skills}"

render_cursor_rule
prune_stale "${skills}" "${slash_only_skills}"

if (( FAILURES > 0 )); then
    printf '%d harness-port failure(s).\n' "${FAILURES}" >&2
    exit 1
fi

if [[ "${MODE}" == "write" ]]; then
    printf 'Harness skill trees updated: %d path(s) moved, linked, regenerated, or pruned.\n' "${WRITTEN}"
else
    printf 'Harness skill trees, Devin wrappers, and Cursor rule match .agents/skills and AGENTS.md; shared files are linked once.\n'
fi
