# shellcheck shell=bash
# Shared STORY project-memory indexer. Sourced by all nine story_memory.sh
# adapters. Builds the frontmatter index from .story/memory/ and
# .story/memory/local/, marking `env` memories older than 180 days stale, and
# short-circuits before forking date/awk when no readable memory files exist.
# Requires Bash 3.2 and POSIX awk (no jq or Python).
[ -n "${STORY_MEMORY_INDEX_LIB:-}" ] && declare -F story_memory_build >/dev/null 2>&1 && return 0
STORY_MEMORY_INDEX_LIB=1

# Collect readable regular *.md files from $1 into STORY_MEM_FILES.
# Iterates per entry so a leading directory, broken symlink, or unreadable
# file never drops valid memories beside it.
_story_memory_collect() {
    local dir="$1" f
    STORY_MEM_FILES=()
    [ -d "${dir}" ] || return 0
    for f in "${dir}"/*.md; do
        [ -f "${f}" ] && [ -r "${f}" ] || continue
        STORY_MEM_FILES+=("${f}")
    done
}

# Format collected memory files into newest-first index lines.
# $1 = cutoff date (YYYY-MM-DD or empty), $2... = readable .md file paths.
_story_memory_entries() {
    local cutoff="$1"
    shift
    (( $# > 0 )) || return 0
    awk -v cutoff="${cutoff}" '
        # A memory is its frontmatter: the line is built from type, scope, verified
        # and summary. A file with no summary is listed by its first body line — the
        # sentence conventions section 10 asks the body to open with — so a memory
        # written before the field existed still reaches the session.
        FNR == 1 { if (pending) emit(); cur = FILENAME; infm = 0; pending = 0; split("", f) }
        FNR == 1 && /^---$/ { infm = 1; next }
        infm == 1 && /^---$/ { infm = 2; if (f["summary"] != "") emit(); else pending = 1; next }
        infm == 1 && match($0, /^[a-z_]+: */) { f[substr($0, 1, index($0, ":") - 1)] = substr($0, RLENGTH + 1) }
        pending && infm == 2 && NF { f["summary"] = $0; emit(); pending = 0 }
        END { if (pending) emit() }
        function emit(    slug, line, d) {
            slug = cur; sub(/.*\//, "", slug); sub(/\.md$/, "", slug)
            line = "- " f["type"] " · " f["scope"] " · " f["verified"] " · [" slug "](" slug ".md) — " f["summary"]
            # A quoted date ages and sorts as the date it quotes; the line shows it as written.
            d = f["verified"]; gsub(/^["\047]|["\047]$/, "", d)
            if (f["type"] == "env" && cutoff != "" && d < cutoff)
                line = line "  [stale: verify before relying on it]"
            print d "\t" line
        }
    ' "$@" | LC_ALL=C sort -r | cut -f2-
}

# Build memory index variables for project root $1.
# Sets STORY_MEMORY_SHARED, STORY_MEMORY_MACHINE, STORY_MEMORY_CTX.
# Returns 0 if at least one memory line was indexed, 1 if the store is empty.
story_memory_build() {
    local root="$1" cutoff=""
    local -a shared_files=() local_files=()
    STORY_MEMORY_SHARED=""
    STORY_MEMORY_MACHINE=""
    STORY_MEMORY_CTX=""

    _story_memory_collect "${root}/.story/memory"
    if (( ${#STORY_MEM_FILES[@]} > 0 )); then
        shared_files=("${STORY_MEM_FILES[@]}")
    fi
    _story_memory_collect "${root}/.story/memory/local"
    if (( ${#STORY_MEM_FILES[@]} > 0 )); then
        local_files=("${STORY_MEM_FILES[@]}")
    fi

    # Short-circuit before forking date or awk when no readable memory files exist.
    (( ${#shared_files[@]} > 0 || ${#local_files[@]} > 0 )) || return 1

    # An `env` memory ages after 180 days; try native date spelling first.
    case "${OSTYPE:-}" in
        darwin*|*bsd*)
            cutoff="$(date -v-180d +%Y-%m-%d 2>/dev/null || date -d '180 days ago' +%Y-%m-%d 2>/dev/null || true)" ;;
        *)
            cutoff="$(date -d '180 days ago' +%Y-%m-%d 2>/dev/null || date -v-180d +%Y-%m-%d 2>/dev/null || true)" ;;
    esac

    if (( ${#shared_files[@]} > 0 )); then
        STORY_MEMORY_SHARED="$(_story_memory_entries "${cutoff}" "${shared_files[@]}")"
    fi
    if (( ${#local_files[@]} > 0 )); then
        STORY_MEMORY_MACHINE="$(_story_memory_entries "${cutoff}" "${local_files[@]}")"
    fi

    [ -n "${STORY_MEMORY_SHARED}${STORY_MEMORY_MACHINE}" ] || return 1

    STORY_MEMORY_CTX="STORY project memory — what earlier sessions in this repository learned, recorded under .story/memory/ rather than in your own memory store. Each line is a pointer, not the fact: type · scope · last verified · file — summary. Open the file under .story/memory/ before acting on one. A scope naming a machine or a milestone applies only there, and where a memory disagrees with a file in the repository, the file wins. A memory is never a source for a number, an institutional rule, or what a cited paper says — those trace to mates/, degree/ and miles/, and notes/refs/. Recording a new one: AGENTS.md section 8; its file format: docs/mds/story-workflow/writing-workflow-conventions.md section 10."
    [ -n "${STORY_MEMORY_SHARED}" ] && STORY_MEMORY_CTX="${STORY_MEMORY_CTX}
Shared (.story/memory/):
${STORY_MEMORY_SHARED}"
    [ -n "${STORY_MEMORY_MACHINE}" ] && STORY_MEMORY_CTX="${STORY_MEMORY_CTX}
Machine-local (.story/memory/local/):
${STORY_MEMORY_MACHINE}"
    return 0
}

# Print the plain `--list` representation for an already-built memory index.
story_memory_print_list() {
    [ -n "${STORY_MEMORY_SHARED}" ] && printf 'Shared (.story/memory/):\n%s\n' "${STORY_MEMORY_SHARED}"
    [ -n "${STORY_MEMORY_MACHINE}" ] && printf 'Machine-local (.story/memory/local/):\n%s\n' "${STORY_MEMORY_MACHINE}"
    return 0
}
