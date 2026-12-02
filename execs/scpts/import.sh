#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/../.." && pwd -P)"
ENV_FILE="${ROOT_DIR}/.env"
MANIFEST="${ROOT_DIR}/mates/MANIFEST.md"
SOURCE_INPUT=''
SLUG=''
DIFF=false

log() { printf '[STORY import] %s\n' "$*"; }
fail() { printf '[STORY import] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    printf '%s\n' \
        'Usage: bash execs/scpts/import.sh [--source PATH] [--slug NAME] [--diff]' \
        '' \
        'Snapshots selected evidence from a STAR, STAGE, STORY, or structured' \
        'generic research repository into mates/<slug>/ and fingerprints it.' \
        'A re-import keeps a curated covers: line; the other fields are rewritten.' \
        '' \
        '--diff compares the snapshot with the source and writes nothing. It prints' \
        'one line per differing file: stale (the source changed a snapshotted file),' \
        'new upstream (the source has a file with no snapshot under mates/<slug>/),' \
        'or removed upstream (a manifest entry for the slug whose source file no' \
        'longer exists; the snapshot stays, and this line alone does not change the' \
        'exit code). It exits 2 when it prints a stale or new upstream line, 0' \
        'otherwise, and 1 when the check itself cannot run.'
}

while (( $# > 0 )); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --source) (( $# >= 2 )) || fail '--source requires a path.'; SOURCE_INPUT="$2"; shift 2 ;;
        --source=*) SOURCE_INPUT="${1#*=}"; shift ;;
        --slug) (( $# >= 2 )) || fail '--slug requires a name.'; SLUG="$2"; shift 2 ;;
        --slug=*) SLUG="${1#*=}"; shift ;;
        --diff) DIFF=true; shift ;;
        *) fail "unknown argument: $1" ;;
    esac
done

env_value() {
    local key="$1" val
    [[ -f "${ENV_FILE}" ]] || return 0
    # The patterns are ASCII: under a UTF-8 locale a byte that is not UTF-8 would
    # stop sed (illegal byte sequence) and, under pipefail, the command with it.
    val="$(LC_ALL=C sed -n "s/^[[:space:]]*\(export[[:space:]][[:space:]]*\)\{0,1\}${key}=//p" "${ENV_FILE}" | tail -1)"
    val="${val%$'\r'}"
    val="${val%"${val##*[![:space:]]}"}"
    case "${val}" in
        \"*\") val="${val#\"}"; val="${val%\"}" ;;
        \'*\') val="${val#\'}"; val="${val%\'}" ;;
    esac
    printf '%s' "${val}"
}

RESEARCH_HOME="${RESEARCH_HOME:-$(env_value RESEARCH_HOME)}"
SOURCE_INPUT="${SOURCE_INPUT:-${RESEARCH_HOME:-}}"
[[ -n "${SOURCE_INPUT}" ]] || fail 'pass --source PATH or set RESEARCH_HOME in .env.'
[[ -d "${SOURCE_INPUT}" ]] || fail "source is not a directory: ${SOURCE_INPUT}"
SOURCE_DIR="$(cd -- "${SOURCE_INPUT}" && pwd -P)"

if [[ -z "${SLUG}" ]]; then
    SLUG="$(basename -- "${SOURCE_DIR}" | tr '[:upper:]' '[:lower:]')"
fi
[[ "${SLUG}" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || fail "invalid slug '${SLUG}'."
[[ "${SLUG}" != manual ]] || fail "slug 'manual' is reserved."

if [[ -d "${SOURCE_DIR}/.story" ]]; then
    SOURCE_TYPE=story
elif [[ -d "${SOURCE_DIR}/.stage" || -f "${SOURCE_DIR}/notes/claims.md" && -d "${SOURCE_DIR}/manus/secs" ]]; then
    SOURCE_TYPE=stage
elif [[ -d "${SOURCE_DIR}/metds" ]]; then
    SOURCE_TYPE=star
else
    SOURCE_TYPE=generic
fi

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "${TEMP_DIR}"' EXIT
LIST_FILE="${TEMP_DIR}/files"
: > "${LIST_FILE}"

add_file() {
    local rel="$1"
    if [[ -f "${SOURCE_DIR}/${rel}" && "$(basename -- "${rel}")" != .* ]]; then
        printf '%s\n' "${rel}" >> "${LIST_FILE}"
    fi
}

add_tree() {
    local tree="$1" pattern="${2:-*}"
    [[ -d "${SOURCE_DIR}/${tree}" ]] || return 0
    (cd "${SOURCE_DIR}" && find "${tree}" -type f -name "${pattern}" -not -name '.*' -not -path '*/.*' | LC_ALL=C sort) >> "${LIST_FILE}"
}

case "${SOURCE_TYPE}" in
    star)
        for rel in metds/adopt.md metds/codearc.md metds/overview.md metds/framework.md \
                   metds/dataset.md metds/training.md metds/evaluation.md; do add_file "${rel}"; done
        add_tree metds/ideas '*.md'; add_tree metds/refs '*'
        add_tree wkdrs/results '*.md'; add_tree wkdrs/digests '*.md'
        ;;
    stage)
        for rel in notes/story.md notes/outline.md notes/claims.md manus/bibs/reference.bib mates/MANIFEST.md; do add_file "${rel}"; done
        add_tree notes/refs '*.md'; add_tree manus/secs '*.tex'; add_tree manus/tabs '*.tex'; add_tree manus/figs '*'
        ;;
    story)
        for rel in notes/story.md notes/outline.md notes/claims.md notes/contributions.md \
                   notes/publications.md manus/bibs/reference.bib mates/MANIFEST.md; do add_file "${rel}"; done
        add_tree notes/refs '*.md'; add_tree manus/chaps '*.tex'; add_tree manus/tabs '*.tex'; add_tree manus/figs '*'
        ;;
    generic)
        for tree in evidence results reports artifacts; do
            add_tree "${tree}" '*.md'; add_tree "${tree}" '*.csv'; add_tree "${tree}" '*.json'
            add_tree "${tree}" '*.yml'; add_tree "${tree}" '*.yaml'; add_tree "${tree}" '*.bib'
        done
        ;;
esac
LC_ALL=C sort -u "${LIST_FILE}" -o "${LIST_FILE}"
ENTRIES_FILE="${TEMP_DIR}/entries"
: > "${ENTRIES_FILE}"
if [[ "${DIFF}" == true && -f "${MANIFEST}" ]]; then
    STORY_PREFIX="## ${SLUG}/" LC_ALL=C awk '
        BEGIN { p = ENVIRON["STORY_PREFIX"] }
        { sub(/\r$/, "") }
        index($0, p) == 1 { print substr($0, length(p) + 1) }
    ' "${MANIFEST}" | LC_ALL=C sort -u > "${ENTRIES_FILE}" || fail "cannot read ${MANIFEST}."
fi
# --diff still runs when the source dropped every file the slug's entries name.
[[ -s "${LIST_FILE}" || -s "${ENTRIES_FILE}" ]] || fail "no importable ${SOURCE_TYPE} artifacts found in ${SOURCE_DIR}."

DEST_DIR="${ROOT_DIR}/mates/${SLUG}"
if [[ "${DIFF}" == true ]]; then
    drift=0
    removed=0
    while IFS= read -r rel; do
        if [[ ! -f "${DEST_DIR}/${rel}" ]]; then
            printf 'new upstream      %s\n' "${rel}"; drift=$((drift + 1))
        elif ! cmp -s "${SOURCE_DIR}/${rel}" "${DEST_DIR}/${rel}"; then
            printf 'stale             %s\n' "${rel}"; drift=$((drift + 1))
        fi
    done < "${LIST_FILE}"
    # A re-import never deletes a snapshot or its entry, so a file the source
    # dropped is reported, not counted as drift: exit 2 could never clear.
    while IFS= read -r rel; do
        if [[ ! -f "${SOURCE_DIR}/${rel}" ]]; then
            printf 'removed upstream  %s\n' "${rel}"; removed=$((removed + 1))
        fi
    done < "${ENTRIES_FILE}"
    # 2, not 1: fail() uses 1 for every hard error, so a caller could not
    # otherwise distinguish "the snapshot is stale" from "the check itself
    # broke" — the same contract update.sh --diff keeps.
    (( drift == 0 )) || exit 2
    (( removed > 0 )) || log "mates/${SLUG}/ matches ${SOURCE_DIR}."
    exit 0
fi

sha256() {
    if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
    elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
    else printf 'n/a'; fi
}

replace_entry() {
    local key="$1" block="$2" out="${TEMP_DIR}/manifest"
    # Bytewise (LC_ALL=C): on macOS BSD awk under UTF-8, strcoll() can treat
    # distinct CJK headings as equal, overwriting another artifact's entry.
    # Pass key and block via ENVIRON so backslashes stay literal.
    STORY_KEY="## ${key}" STORY_BLOCK="${block}" LC_ALL=C awk '
        BEGIN { key = ENVIRON["STORY_KEY"]; block = ENVIRON["STORY_BLOCK"]; last_blank = 1 }
        function emit_block(    line) {
            while ((getline line < block) > 0) print line
            close(block)
        }
        { sub(/\r$/, "") }
        $0 == key {
            emit_block()
            found = 1
            skip = 1
            next
        }
        /^## / {
            if (skip) print ""
            skip = 0
        }
        !skip {
            print
            last_blank = ($0 == "")
        }
        END {
            if (!found) {
                if (!last_blank) print ""
                emit_block()
            }
        }
    ' "${MANIFEST}" > "${out}"
    mv "${out}" "${MANIFEST}"
}

mkdir -p "${ROOT_DIR}/mates"
[[ -f "${MANIFEST}" ]] || printf '# Evidence manifest\n' > "${MANIFEST}"
SOURCE_COMMIT="$(git -C "${SOURCE_DIR}" rev-parse --verify HEAD 2>/dev/null)" || SOURCE_COMMIT='n/a'
# A fingerprint stamped with a commit the imported bytes may not match is a
# provenance lie; mark a dirty source so the manifest says what was true.
if [[ "${SOURCE_COMMIT}" != n/a ]] && \
   [[ -n "$(git -C "${SOURCE_DIR}" status --porcelain 2>/dev/null)" ]]; then
    SOURCE_COMMIT="${SOURCE_COMMIT}-dirty"
    log "WARN: source repository has uncommitted changes; recording source-commit ${SOURCE_COMMIT}."
fi
TODAY="$(date +%Y-%m-%d)"
GENERIC_COVERS='imported graduate-research evidence'
# What an entry can support is curated after import; a routine re-import must
# not reset it to the generic line, so an existing curated value is carried over.
existing_covers() {
    STORY_KEY="## $1" LC_ALL=C awk '
        BEGIN { key = ENVIRON["STORY_KEY"] }
        { sub(/\r$/, "") }
        $0 == key { inside = 1; next }
        /^## / { inside = 0 }
        inside && /^- covers: / { sub(/^- covers: /, ""); print; exit }
    ' "${MANIFEST}"
}
count=0
ignored=()
while IFS= read -r rel; do
    dst="${DEST_DIR}/${rel}"
    mkdir -p "$(dirname -- "${dst}")"
    rm -f -- "${dst}"
    cp -p "${SOURCE_DIR}/${rel}" "${dst}"
    # An ignore rule that matches evidence leaves it untracked while the
    # manifest fingerprints it; name it, since git drops it silently.
    if git -C "${ROOT_DIR}" check-ignore -q -- "mates/${SLUG}/${rel}" 2>/dev/null; then
        ignored+=("mates/${SLUG}/${rel}")
    fi
    key="${SLUG}/${rel}"
    block="${TEMP_DIR}/block"
    covers="$(existing_covers "${key}")"
    covers="${covers:-${GENERIC_COVERS}}"
    {
        printf '## %s\n' "${key}"
        printf -- '- source-type: %s\n' "${SOURCE_TYPE}"
        printf -- '- source: %s/%s\n' "${SOURCE_DIR}" "${rel}"
        printf -- '- source-commit: %s\n' "${SOURCE_COMMIT}"
        printf -- '- sha256: %s\n' "$(sha256 "${dst}")"
        printf -- '- imported: %s\n' "${TODAY}"
        printf -- '- covers: %s\n' "${covers}"
    } > "${block}"
    replace_entry "${key}" "${block}"
    count=$((count + 1))
done < "${LIST_FILE}"

# A seeded bibliography is a starting point, not a verified one: its entries
# have no reading-note index rows yet, and the entry point still has its
# bibliography lines commented out until story-refs-curator activates them.
for bib in metds/refs/reference.bib manus/bibs/reference.bib; do
    [[ -f "${SOURCE_DIR}/${bib}" ]] || continue
    if [[ ! -f "${ROOT_DIR}/manus/bibs/reference.bib" ]]; then
        mkdir -p "${ROOT_DIR}/manus/bibs"
        cp -p "${SOURCE_DIR}/${bib}" "${ROOT_DIR}/manus/bibs/reference.bib"
        log "seeded manus/bibs/reference.bib from ${bib}; its entries stay unverified until story-refs-curator indexes and verifies them and activates the bibliography."
    else
        log "kept manus/bibs/reference.bib; ${bib} from the source was not merged — add its works through story-refs-curator."
    fi
    break
done

log "Imported ${count} ${SOURCE_TYPE} artifact(s) into mates/${SLUG}/ from commit ${SOURCE_COMMIT}."
if (( ${#ignored[@]} > 0 )); then
    log "WARN: .gitignore ignores ${#ignored[@]} imported file(s), so git will not track them: ${ignored[*]}."
    log "      Add '!/mates/**' after its LaTeX build-file rules and before any .DS_Store rule, with a .env line right after it."
fi
