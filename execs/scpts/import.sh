#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/../.." && pwd -P)"
ENV_FILE="${ROOT_DIR}/.env"
MANIFEST="${ROOT_DIR}/mates/MANIFEST.md"
SOURCE_INPUT=''
SLUG=''
MODE='import'
FORCE=false
NOTE_TEXT=''
OWNER_TEXT='author'
CREATED_TEXT=''
REGISTER_PATHS=()
IMPACT_PATHS=()

if [[ -r "${SCRIPT_DIR}/inputs.sh" ]]; then
    # shellcheck source=execs/scpts/inputs.sh
    source "${SCRIPT_DIR}/inputs.sh"
fi
if ! declare -F story_env_value >/dev/null 2>&1; then
    story_env_value() {
        local key="$1" file="${2:-${ENV_FILE}}" val
        [[ -f "${file}" && -r "${file}" ]] || return 0
        val="$(LC_ALL=C sed -n "s/^[[:space:]]*\(export[[:space:]][[:space:]]*\)\{0,1\}${key}=[[:space:]]*//p" "${file}" | tail -1)"
        val="${val%$'\r'}"
        val="${val%"${val##*[![:space:]]}"}"
        case "${val}" in
            \"*\") val="${val#\"}"; val="${val%\"}" ;;
            \'*\') val="${val#\'}"; val="${val%\'}" ;;
        esac
        printf '%s' "${val}"
    }
fi
if ! declare -F story_sha256 >/dev/null 2>&1; then
    story_sha256() {
        local file="$1"
        [[ -f "${file}" && -r "${file}" ]] || { printf 'story_sha256: cannot read %s\n' "${file}" >&2; return 1; }
        if command -v shasum >/dev/null 2>&1; then
            shasum -a 256 -- "${file}" | LC_ALL=C awk '{print $1}'
        elif command -v sha256sum >/dev/null 2>&1; then
            sha256sum -- "${file}" | LC_ALL=C awk '{print $1}'
        else
            printf 'story_sha256: neither shasum nor sha256sum is installed.\n' >&2
            return 1
        fi
    }
fi

log() { printf '[STORY import] %s\n' "$*"; }
fail() { printf '[STORY import] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    printf '%s\n' \
        'Usage: bash execs/scpts/import.sh [--source PATH] [--slug NAME] [--force]' \
        '       bash execs/scpts/import.sh [--source PATH] [--slug NAME] --diff' \
        '       bash execs/scpts/import.sh --check [--slug NAME]' \
        '       bash execs/scpts/import.sh --register --path FILE [--path FILE ...] [--note TEXT] [--owner NAME] [--created YYYY-MM-DD]' \
        '       bash execs/scpts/import.sh --impact PATH [PATH ...]' \
        '' \
        'Snapshots selected evidence from a STAR, STAGE, STORY, or generic research' \
        'repository into mates/<slug>/ and fingerprints it in mates/MANIFEST.md with' \
        'source-commit, source-stamp (first generated:/updated:/finalized: line), and' \
        'sha256. Re-imports preserve curated covers: lines and idempotent imported:' \
        'dates when bytes are unchanged, refuse to overwrite locally tampered files' \
        'without --force, and report added, updated (<old12> -> <new12>), restored,' \
        'or unchanged per file.' \
        '' \
        'Modes & options:' \
        '  --force         In import mode, allow overwriting local mates/<slug>/ files' \
        '                  whose on-disk SHA-256 differs from mates/MANIFEST.md.' \
        '  --diff          Compare mates/ with upstream source(s) (writes nothing).' \
        '                  Bare, checks every non-manual slug recorded in MANIFEST.md' \
        '                  against its recorded source (or previews RESEARCH_HOME before' \
        '                  the first import). Distinguishes local tampered from upstream' \
        '                  stale and honors - pinned: <commit>. Exit 0 clean, 2 drift,' \
        '                  1 error or unreachable source.' \
        '  --check         Verify full mates/MANIFEST.md SHA-256 integrity, find' \
        '                  unregistered files under mates/, and run per-slug upstream' \
        '                  diff where reachable. Exit 0 clean, 2 issues, 1 error.' \
        '  --register      Register manual artifact(s) into mates/manual/ atomically' \
        '                  and record them in mates/MANIFEST.md.' \
        '  --impact        List notes/claims.md IDs and manus/ % src: lines citing' \
        '                  each named mates/ path.'
}

set_mode() {
    local want="$1"
    if [[ "${MODE}" != 'import' && "${MODE}" != "${want}" ]]; then
        fail "cannot combine --${MODE} with --${want}."
    fi
    MODE="${want}"
}

while (( $# > 0 )); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --source) (( $# >= 2 )) || fail '--source requires a path.'; SOURCE_INPUT="$2"; shift 2 ;;
        --source=*) SOURCE_INPUT="${1#*=}"; shift ;;
        --slug) (( $# >= 2 )) || fail '--slug requires a name.'; SLUG="$2"; shift 2 ;;
        --slug=*) SLUG="${1#*=}"; shift ;;
        --diff) set_mode diff; shift ;;
        --check) set_mode check; shift ;;
        --register) set_mode register; shift ;;
        --force) FORCE=true; shift ;;
        --path) (( $# >= 2 )) || fail '--path requires a file path.'; REGISTER_PATHS+=("$2"); shift 2 ;;
        --path=*) REGISTER_PATHS+=("${1#*=}"); shift ;;
        --note|--covers) (( $# >= 2 )) || fail "$1 requires text."; NOTE_TEXT="$2"; shift 2 ;;
        --note=*|--covers=*) NOTE_TEXT="${1#*=}"; shift ;;
        --owner) (( $# >= 2 )) || fail '--owner requires a name.'; OWNER_TEXT="$2"; shift 2 ;;
        --owner=*) OWNER_TEXT="${1#*=}"; shift ;;
        --created) (( $# >= 2 )) || fail '--created requires a date (YYYY-MM-DD or unknown).'; CREATED_TEXT="$2"; shift 2 ;;
        --created=*) CREATED_TEXT="${1#*=}"; shift ;;
        --impact)
            set_mode impact
            shift
            while (( $# > 0 )) && [[ "$1" != -* ]]; do
                IMPACT_PATHS+=("$1")
                shift
            done
            ;;
        *)
            if [[ "${MODE}" == 'impact' ]]; then
                IMPACT_PATHS+=("$1"); shift
            else
                fail "unknown argument: $1"
            fi
            ;;
    esac
done

if [[ "${FORCE}" == true && "${MODE}" != 'import' ]]; then
    fail "--force is only valid in import mode (cannot combine with --${MODE})."
fi

RESEARCH_HOME="${RESEARCH_HOME:-$(story_env_value RESEARCH_HOME "${ENV_FILE}")}"
RH_DIR=''
if [[ -n "${RESEARCH_HOME}" && -d "${RESEARCH_HOME}" ]]; then
    RH_DIR="$(cd -- "${RESEARCH_HOME}" 2>/dev/null && pwd -P)" || RH_DIR=''
fi

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "${TEMP_DIR}"' EXIT

# Expand $RESEARCH_HOME or ${RESEARCH_HOME} prefix (or exact token) in stored source paths.
expand_source_path() {
    local raw="$1"
    case "${raw}" in
        '$RESEARCH_HOME')
            if [[ -n "${RH_DIR}" ]]; then
                printf '%s' "${RH_DIR}"
            else
                printf '%s' "${raw}"
            fi
            ;;
        '$RESEARCH_HOME/'*)
            if [[ -n "${RH_DIR}" ]]; then
                printf '%s/%s' "${RH_DIR}" "${raw#\$RESEARCH_HOME/}"
            else
                printf '%s' "${raw}"
            fi
            ;;
        '${RESEARCH_HOME}')
            if [[ -n "${RH_DIR}" ]]; then
                printf '%s' "${RH_DIR}"
            else
                printf '%s' "${raw}"
            fi
            ;;
        '${RESEARCH_HOME}/'*)
            if [[ -n "${RH_DIR}" ]]; then
                printf '%s/%s' "${RH_DIR}" "${raw#\$\{RESEARCH_HOME\}/}"
            else
                printf '%s' "${raw}"
            fi
            ;;
        *)
            printf '%s' "${raw}"
            ;;
    esac
}

# First generated:/updated:/finalized: line of a file, value only; n/a when
# there is none (staleness still uses SHA-256 / byte comparison).
extract_stamp() {
    local line
    line="$(LC_ALL=C grep -a -m1 -E '^[[:space:]]*(generated|updated|finalized):' "$1" 2>/dev/null || true)"
    line="${line%$'\r'}"
    line="$(printf '%s' "${line}" | LC_ALL=C sed -e 's/^[[:space:]]*//' -e 's/^[a-z]*:[[:space:]]*//' -e 's/[[:space:]]*$//')"
    if [[ -n "${line}" ]]; then
        printf '%s' "${line}"
    else
        printf 'n/a'
    fi
}

# Format a source path portably using $RESEARCH_HOME when inside RESEARCH_HOME.
format_source_path() {
    local src_dir="$1" rel="$2" sub
    if [[ -n "${RH_DIR}" ]]; then
        if [[ "${src_dir}" == "${RH_DIR}" ]]; then
            printf '$RESEARCH_HOME/%s' "${rel}"
            return 0
        elif [[ "${src_dir}" == "${RH_DIR}/"* ]]; then
            sub="${src_dir#"${RH_DIR}/"}"
            printf '$RESEARCH_HOME/%s/%s' "${sub}" "${rel}"
            return 0
        fi
    fi
    printf '%s/%s' "${src_dir}" "${rel}"
}

# Parse existing MANIFEST.md once into US (\037)-delimited records so empty
# middle fields (e.g. unpinned entries) never collapse under Bash IFS read:
#   1:key  2:sha256  3:covers  4:pinned  5:source_type  6:source
#   7:source_commit  8:source_stamp  9:imported
parse_manifest() {
    local out="$1"
    : > "${out}"
    [[ -f "${MANIFEST}" ]] || return 0
    [[ -r "${MANIFEST}" ]] || fail "cannot read ${MANIFEST}."
    LC_ALL=C awk '
        function flush() {
            if (key != "") {
                printf "%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\n", key, sha, covers, pinned, stype, src, scommit, sstamp, imp
            }
            key = ""; sha = ""; covers = ""; pinned = ""; stype = ""; src = ""; scommit = ""; sstamp = ""; imp = ""
        }
        { sub(/\r$/, "") }
        /^## / {
            flush()
            key = substr($0, 4)
            sub(/[[:space:]]+$/, "", key)
            next
        }
        key == "" { next }
        /^- sha256:[[:space:]]*/ { sha = $0; sub(/^- sha256:[[:space:]]*/, "", sha); sub(/[[:space:]]+$/, "", sha); next }
        /^- covers:[[:space:]]*/ { covers = $0; sub(/^- covers:[[:space:]]*/, "", covers); sub(/[[:space:]]+$/, "", covers); next }
        /^- pinned:[[:space:]]*/ { pinned = $0; sub(/^- pinned:[[:space:]]*/, "", pinned); sub(/[[:space:]]+$/, "", pinned); next }
        /^- source-type:[[:space:]]*/ { stype = $0; sub(/^- source-type:[[:space:]]*/, "", stype); sub(/[[:space:]]+$/, "", stype); next }
        /^- source:[[:space:]]*/ { src = $0; sub(/^- source:[[:space:]]*/, "", src); sub(/[[:space:]]+$/, "", src); next }
        /^- source-commit:[[:space:]]*/ { scommit = $0; sub(/^- source-commit:[[:space:]]*/, "", scommit); sub(/[[:space:]]+$/, "", scommit); next }
        /^- source-stamp:[[:space:]]*/ { sstamp = $0; sub(/^- source-stamp:[[:space:]]*/, "", sstamp); sub(/[[:space:]]+$/, "", sstamp); next }
        /^- imported:[[:space:]]*/ { imp = $0; sub(/^- imported:[[:space:]]*/, "", imp); sub(/[[:space:]]+$/, "", imp); next }
        END { flush() }
    ' "${MANIFEST}" > "${out}"
}

# One line per non-manual slug recorded in MANIFEST.md:
#   <slug>\037<source_type>\037<raw_source_dir>
manifest_recorded_sources() {
    local parsed="$1"
    [[ -s "${parsed}" ]] || return 0
    LC_ALL=C awk -F '\037' '
        {
            key = $1; stype = $5; src = $6
            if (key == "" || stype == "manual") next
            slash = index(key, "/")
            if (!slash) next
            slug = substr(key, 1, slash - 1)
            if (slug == "manual") next
            rel = substr(key, slash + 1)
            dir = ""
            if (src != "" && rel != "" && length(src) > length(rel) &&
                substr(src, length(src) - length(rel)) == "/" rel) {
                dir = substr(src, 1, length(src) - length(rel) - 1)
            }
            if (!(slug in seen)) {
                seen[slug] = 1
                order[++n] = slug
                slug_type[slug] = stype
                slug_dir[slug] = dir
            } else if (slug_dir[slug] == "" && dir != "") {
                slug_dir[slug] = dir
            }
        }
        END {
            for (i = 1; i <= n; i++) {
                s = order[i]
                printf "%s\037%s\037%s\n", s, slug_type[s], slug_dir[s]
            }
        }
    ' "${parsed}"
}

manifest_field() {
    local parsed="$1" want_key="$2" col="$3"
    STORY_KEY="${want_key}" STORY_COL="${col}" LC_ALL=C awk -F '\037' '
        BEGIN { k = ENVIRON["STORY_KEY"]; c = ENVIRON["STORY_COL"] + 0 }
        $1 == k { print $c; exit }
    ' "${parsed}"
}

# Atomically apply all staged manifest block updates in ONE pass over MANIFEST.md.
# Trims trailing whitespace on existing `## ` headings to prevent duplicate blocks.
apply_manifest_updates() {
    local index_file="$1" out_tmp
    mkdir -p "${ROOT_DIR}/mates"
    [[ -f "${MANIFEST}" ]] || printf '# Evidence manifest\n' > "${MANIFEST}"
    out_tmp="$(mktemp "${ROOT_DIR}/mates/.MANIFEST.md.XXXXXX")"
    STORY_INDEX="${index_file}" LC_ALL=C awk '
        BEGIN {
            idx = ENVIRON["STORY_INDEX"]
            n_order = 0
            while ((getline line < idx) > 0) {
                tab = index(line, "\t")
                if (!tab) continue
                k = substr(line, 1, tab - 1)
                bf = substr(line, tab + 1)
                blocks[k] = bf
                order[++n_order] = k
            }
            close(idx)
            last_blank = 1
            skip = 0
        }
        function emit_block(bf,    l) {
            while ((getline l < bf) > 0) print l
            close(bf)
        }
        { sub(/\r$/, "") }
        /^## / {
            h = substr($0, 4)
            sub(/[[:space:]]+$/, "", h)
            if (skip) {
                print ""
                skip = 0
            }
            if (h in blocks) {
                if (!done[h]) {
                    if (!last_blank) print ""
                    emit_block(blocks[h])
                    done[h] = 1
                    last_blank = 0
                }
                skip = 1
                next
            }
        }
        !skip {
            print
            last_blank = ($0 == "")
        }
        END {
            for (i = 1; i <= n_order; i++) {
                k = order[i]
                if (!done[k]) {
                    if (!last_blank) print ""
                    emit_block(blocks[k])
                    last_blank = 0
                }
            }
        }
    ' "${MANIFEST}" > "${out_tmp}"
    if cmp -s "${MANIFEST}" "${out_tmp}"; then
        rm -f "${out_tmp}"
    else
        mv -f "${out_tmp}" "${MANIFEST}"
    fi
}

detect_source_type() {
    local sdir="$1"
    if [[ -d "${sdir}/.story" ]]; then
        printf 'story'
    elif [[ -d "${sdir}/.stage" || ( -f "${sdir}/notes/claims.md" && -d "${sdir}/manus/secs" ) ]]; then
        printf 'stage'
    elif [[ -d "${sdir}/metds" ]]; then
        printf 'star'
    else
        printf 'generic'
    fi
}

collect_source_list() {
    local sdir="$1" stype="$2" out_list="$3" rel tree ext
    : > "${out_list}"
    _add_file() {
        local r="$1"
        if [[ -f "${sdir}/${r}" && "$(basename -- "${r}")" != .* ]]; then
            printf '%s\n' "${r}" >> "${out_list}"
        fi
    }
    _add_tree() {
        local t="$1" pat="${2:-*}"
        [[ -d "${sdir}/${t}" ]] || return 0
        (cd "${sdir}" && find -L "${t}" -type f -name "${pat}" -not -name '.*' -not -path '*/.*' 2>/dev/null | LC_ALL=C sort || true) >> "${out_list}"
    }
    case "${stype}" in
        star)
            for rel in metds/adopt.md metds/codearc.md metds/overview.md metds/framework.md \
                       metds/dataset.md metds/training.md metds/evaluation.md; do
                _add_file "${rel}"
            done
            _add_tree metds/ideas '*.md'
            _add_tree metds/refs '*'
            for tree in wkdrs/results wkdrs/digests; do
                for ext in md csv tsv json yaml yml pdf png svg; do
                    _add_tree "${tree}" "*.${ext}"
                done
            done
            ;;
        stage)
            for rel in notes/story.md notes/outline.md notes/claims.md manus/bibs/reference.bib mates/MANIFEST.md; do
                _add_file "${rel}"
            done
            _add_tree notes/refs '*.md'
            _add_tree manus/secs '*.tex'
            _add_tree manus/tabs '*.tex'
            _add_tree manus/figs '*'
            ;;
        story)
            for rel in notes/story.md notes/outline.md notes/claims.md notes/contributions.md \
                       notes/publications.md notes/notation.md manus/bibs/reference.bib mates/MANIFEST.md; do
                _add_file "${rel}"
            done
            _add_tree notes/refs '*.md'
            _add_tree manus/fronts '*.tex'
            _add_tree manus/chaps '*.tex'
            _add_tree manus/backs '*.tex'
            _add_tree manus/tabs '*.tex'
            _add_tree manus/figs '*'
            _add_tree manus/bibs '*.bib'
            ;;
        generic)
            for tree in evidence results reports artifacts; do
                for ext in md csv tsv json yml yaml bib pdf png svg txt; do
                    _add_tree "${tree}" "*.${ext}"
                done
            done
            ;;
    esac
    LC_ALL=C sort -u "${out_list}" -o "${out_list}"
}

warn_if_oversize() {
    local file="$1" label="$2" bytes mb
    bytes="$(LC_ALL=C wc -c < "${file}" | LC_ALL=C tr -d '[:space:]')"
    if (( ${bytes:-0} > 10485760 )); then
        mb=$(( (bytes + 1048575) / 1048576 ))
        log "WARN: ${label} is ~${mb} MB (>10 MB); STORY's commit guard blocks files over 10 MB — consider storing a compact digest or external reference."
    fi
}

# ---- --impact mode ----------------------------------------------------------
if [[ "${MODE}" == 'impact' ]]; then
    (( ${#IMPACT_PATHS[@]} > 0 )) || fail '--impact requires at least one mates/ path.'
    cd "${ROOT_DIR}"
    for raw_target in "${IMPACT_PATHS[@]}"; do
        target="${raw_target#./}"
        target="${target%%#*}"
        [[ "${target}" == mates/* ]] || target="mates/${target}"
        printf 'Impact for %s:\n' "${target}"

        claims_hits=''
        if [[ -f notes/claims.md && -r notes/claims.md ]]; then
            claims_hits="$(STORY_TARGET="${target}" LC_ALL=C awk '
                function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
                function has_path(hay, needle,    pos, after, before) {
                    while ((pos = index(hay, needle)) > 0) {
                        before = (pos > 1) ? substr(hay, pos - 1, 1) : ""
                        after = substr(hay, pos + length(needle), 1)
                        if ((before == "" || before ~ /[[:space:],;|(`"'\'']/) &&
                            (after == "" || after ~ /[#[:space:],;|)`"'\'']/)) {
                            return 1
                        }
                        hay = substr(hay, pos + 1)
                    }
                    return 0
                }
                BEGIN { target = ENVIRON["STORY_TARGET"] }
                { sub(/\r$/, "") }
                /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
                in_fence { next }
                /^[[:space:]]*\|/ {
                    line = $0
                    gsub(/\\[|]/, "\001", line)
                    sub(/^[[:space:]]*\|/, "", line)
                    sub(/\|[[:space:]]*$/, "", line)
                    n = split(line, c, "|")
                    if (!header) {
                        header = 1
                        id_col = 0; ev_col = 0; st_col = 0
                        for (i = 1; i <= n; i++) {
                            h = trim(c[i])
                            if (h == "ID") id_col = i
                            if (h == "Evidence") ev_col = i
                            if (h == "Status") st_col = i
                        }
                        next
                    }
                    if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                    if (!id_col || !ev_col) next
                    if (has_path(c[ev_col], target)) {
                        printf "%s (%s)\n", trim(c[id_col]), (st_col ? trim(c[st_col]) : "?")
                    }
                    next
                }
                { header = 0 }
            ' notes/claims.md)"
        fi
        if [[ -n "${claims_hits}" ]]; then
            printf '  claims:\n'
            while IFS= read -r hit; do
                [[ -n "${hit}" ]] || continue
                printf '    %s\n' "${hit}"
            done <<< "${claims_hits}"
        else
            printf '  claims: (none)\n'
        fi

        manus_hits=''
        if [[ -d manus ]]; then
            manus_hits="$(find manus -type f -name '*.tex' ! -path 'manus/stys/*' 2>/dev/null | LC_ALL=C sort | \
                while IFS= read -r f; do
                    [[ -r "${f}" ]] || continue
                    STORY_TARGET="${target}" LC_ALL=C awk '
                        function has_path(hay, needle,    pos, after, before) {
                            while ((pos = index(hay, needle)) > 0) {
                                before = (pos > 1) ? substr(hay, pos - 1, 1) : ""
                                after = substr(hay, pos + length(needle), 1)
                                if ((before == "" || before ~ /[[:space:],;|(`"'\'':]/) &&
                                    (after == "" || after ~ /[#[:space:],;|)`"'\'']/)) {
                                    return 1
                                }
                                hay = substr(hay, pos + 1)
                            }
                            return 0
                        }
                        BEGIN { target = ENVIRON["STORY_TARGET"] }
                        { sub(/\r$/, "") }
                        /^[[:space:]]*%[[:space:]]*src:/ && has_path($0, target) {
                            line = $0
                            sub(/^[[:space:]]+/, "", line)
                            printf "%s:%d: %s\n", FILENAME, FNR, line
                        }
                    ' "${f}"
                done)"
        fi
        if [[ -n "${manus_hits}" ]]; then
            printf '  manus %% src::\n'
            while IFS= read -r hit; do
                [[ -n "${hit}" ]] || continue
                printf '    %s\n' "${hit}"
            done <<< "${manus_hits}"
        else
            printf '  manus %% src:: (none)\n'
        fi
    done
    exit 0
fi

# ---- --register mode --------------------------------------------------------
if [[ "${MODE}" == 'register' ]]; then
    (( ${#REGISTER_PATHS[@]} > 0 )) || fail '--register requires at least one --path FILE.'
    MANUAL_DIR="${ROOT_DIR}/mates/manual"
    mkdir -p "${MANUAL_DIR}"
    MANUAL_REAL="$(cd -P -- "${MANUAL_DIR}" && pwd -P)"
    MATES_REAL="$(cd -P -- "${ROOT_DIR}/mates" && pwd -P)"

    PARSED="${TEMP_DIR}/parsed.tsv"
    parse_manifest "${PARSED}"
    UPDATES_INDEX="${TEMP_DIR}/updates.tsv"
    : > "${UPDATES_INDEX}"
    TODAY="$(date +%Y-%m-%d)"
    DEFAULT_COVERS='manual graduate-research evidence'
    ignored=()
    reg_count=0

    for raw_path in "${REGISTER_PATHS[@]}"; do
        [[ -f "${raw_path}" && -r "${raw_path}" ]] || fail "cannot read file to register: ${raw_path}"
        src_dir="$(cd -P -- "$(dirname -- "${raw_path}")" 2>/dev/null && pwd -P)" || fail "invalid path: ${raw_path}"
        src_base="$(basename -- "${raw_path}")"
        [[ "${src_base}" != .* ]] || fail "cannot register hidden file: ${raw_path}"
        src_abs="${src_dir%/}/${src_base}"

        if [[ "${src_abs}" == "${MANUAL_REAL}/"* ]]; then
            # Already placed inside mates/manual/: keep in place (no self-overwrite),
            # but refuse if it is already registered in MANIFEST.md (conventions §2).
            rel="${src_abs#"${MANUAL_REAL}/"}"
            dst="${src_abs}"
            key="manual/${rel}"
            old_sha="$(manifest_field "${PARSED}" "${key}" 2)"
            if [[ -n "${old_sha}" ]]; then
                fail "mates/${key} is already registered in mates/MANIFEST.md; register a corrected manual artifact under a new filename (conventions §2)."
            fi
        elif [[ "${src_abs}" == "${MATES_REAL}/"* ]]; then
            fail "cannot --register a file inside another mates/ directory: ${raw_path}"
        else
            rel="${src_base}"
            dst="${MANUAL_REAL}/${rel}"
            key="manual/${rel}"
            old_sha="$(manifest_field "${PARSED}" "${key}" 2)"
            if [[ -n "${old_sha}" || -e "${dst}" || -L "${dst}" ]]; then
                fail "mates/${key} already exists; register a corrected manual artifact under a new filename (conventions §2)."
            fi
            tmp_dst="$(mktemp "${MANUAL_REAL}/.story-register.XXXXXX")"
            cp -p "${src_abs}" "${tmp_dst}"
            chmod u+w "${tmp_dst}" 2>/dev/null || true
            mv -f "${tmp_dst}" "${dst}"
        fi

        warn_if_oversize "${dst}" "mates/manual/${rel}"
        if git -C "${ROOT_DIR}" check-ignore -q -- "mates/manual/${rel}" 2>/dev/null; then
            ignored+=("mates/manual/${rel}")
        fi

        new_sha="$(story_sha256 "${dst}")" || fail "cannot compute SHA-256 for mates/manual/${rel}."
        old_covers="$(manifest_field "${PARSED}" "${key}" 3)"
        if [[ -n "${NOTE_TEXT}" ]]; then
            covers="${NOTE_TEXT}"
        elif [[ -n "${old_covers}" ]]; then
            covers="${old_covers}"
        else
            covers="${DEFAULT_COVERS}"
        fi

        printf 'added     %s\n' "${key}"

        reg_count=$((reg_count + 1))
        block="${TEMP_DIR}/block_${reg_count}"
        created_val="${CREATED_TEXT:-${TODAY}}"
        {
            printf '## %s\n' "${key}"
            printf -- '- source-type: manual\n'
            printf -- '- owner: %s\n' "${OWNER_TEXT}"
            printf -- '- sha256: %s\n' "${new_sha}"
            printf -- '- imported: %s\n' "${TODAY}"
            printf -- '- created: %s\n' "${created_val}"
            printf -- '- covers: %s\n' "${covers}"
        } > "${block}"
        printf '%s\t%s\n' "${key}" "${block}" >> "${UPDATES_INDEX}"
    done

    apply_manifest_updates "${UPDATES_INDEX}"
    log "Registered ${reg_count} manual artifact(s) in mates/MANIFEST.md."
    if (( ${#ignored[@]} > 0 )); then
        log "WARN: .gitignore ignores ${#ignored[@]} registered file(s), so git will not track them: ${ignored[*]}."
        log "      Add '!/mates/**' after its LaTeX build-file rules and before any .DS_Store rule, with a .env line right after it."
    fi
    exit 0
fi

# ---- --check mode -----------------------------------------------------------
if [[ "${MODE}" == 'check' ]]; then
    [[ -f "${MANIFEST}" ]] || fail "evidence manifest not found: ${MANIFEST}."
    PARSED="${TEMP_DIR}/parsed.tsv"
    parse_manifest "${PARSED}"

    ok=0; pinned_div=0; tampered=0; missing=0; unregistered=0; stale=0; new_up=0; removed_up=0
    SLUG_SOURCES="${TEMP_DIR}/slug_sources.tsv"
    : > "${SLUG_SOURCES}"
    REGISTERED_KEYS="${TEMP_DIR}/reg_keys"
    : > "${REGISTERED_KEYS}"

    while IFS=$'\037' read -r key want_sha _covers pinned stype raw_src _scommit _sstamp _imported; do
        [[ -n "${key}" ]] || continue
        key_slug="${key%%/*}"
        rel="${key#*/}"
        if [[ -n "${SLUG}" && "${key_slug}" != "${SLUG}" ]]; then
            continue
        fi
        printf '%s\n' "${key}" >> "${REGISTERED_KEYS}"

        dst="${ROOT_DIR}/mates/${key}"
        local_ok=false
        sdir=''
        if [[ ! -f "${dst}" ]]; then
            printf 'missing            mates/%s\n' "${key}"
            missing=$((missing + 1))
        else
            actual_sha="$(story_sha256 "${dst}")" || fail "cannot compute SHA-256 for mates/${key}."
            if [[ "${actual_sha}" != "${want_sha}" ]]; then
                printf 'tampered           mates/%s\n' "${key}"
                tampered=$((tampered + 1))
            else
                local_ok=true
            fi
        fi

        # Compare against upstream when local snapshot is intact and source is known.
        if [[ "${local_ok}" == true && "${stype}" != 'manual' && -n "${raw_src}" ]]; then
            expanded_src="$(expand_source_path "${raw_src}")"
            # Derive source directory by stripping /<rel> suffix.
            if [[ "${expanded_src}" == *"/${rel}" ]]; then
                sdir="${expanded_src%"/${rel}"}"
                printf '%s\037%s\037%s\n' "${key_slug}" "${stype}" "${sdir}" >> "${SLUG_SOURCES}"
            fi
            if [[ -f "${expanded_src}" ]]; then
                if ! cmp -s "${expanded_src}" "${dst}"; then
                    if [[ -n "${pinned}" ]]; then
                        printf 'pinned (upstream diverged)  mates/%s  (%s)\n' "${key}" "${pinned}"
                        pinned_div=$((pinned_div + 1))
                    else
                        printf 'stale              mates/%s\n' "${key}"
                        stale=$((stale + 1))
                    fi
                else
                    ok=$((ok + 1))
                fi
            elif [[ -n "${sdir:-}" && -d "${sdir}" ]]; then
                printf 'removed upstream   mates/%s\n' "${key}"
                removed_up=$((removed_up + 1))
                ok=$((ok + 1))
            else
                printf 'unreachable source mates/%s  (local sha256 ok; staleness-unchecked)\n' "${key}"
                ok=$((ok + 1))
            fi
        elif [[ "${local_ok}" == true ]]; then
            ok=$((ok + 1))
        fi
    done < "${PARSED}"

    # Check unregistered files under mates/ (skipping MANIFEST.md and hidden files/dirs).
    if [[ -d "${ROOT_DIR}/mates" ]]; then
        scan_root="${ROOT_DIR}/mates"
        [[ -z "${SLUG}" ]] || scan_root="${ROOT_DIR}/mates/${SLUG}"
        if [[ -d "${scan_root}" ]]; then
            while IFS= read -r path; do
                [[ -n "${path}" ]] || continue
                rel_key="${path#"${ROOT_DIR}/mates/"}"
                if ! LC_ALL=C grep -qxF -- "${rel_key}" "${REGISTERED_KEYS}"; then
                    printf 'unregistered       mates/%s\n' "${rel_key}"
                    unregistered=$((unregistered + 1))
                fi
            done < <(find "${scan_root}" -type f -not -name 'MANIFEST.md' -not -name '.*' -not -path '*/.*' 2>/dev/null | LC_ALL=C sort || true)
        fi
    fi

    # Check for new upstream files per reachable source repository.
    if [[ -s "${SLUG_SOURCES}" ]]; then
        LC_ALL=C sort -u "${SLUG_SOURCES}" -o "${SLUG_SOURCES}"
        while IFS=$'\037' read -r c_slug c_type c_sdir; do
            [[ -n "${c_slug}" && -d "${c_sdir}" ]] || continue
            up_list="${TEMP_DIR}/up_${c_slug}"
            collect_source_list "${c_sdir}" "${c_type}" "${up_list}"
            while IFS= read -r u_rel; do
                [[ -n "${u_rel}" ]] || continue
                if [[ ! -f "${ROOT_DIR}/mates/${c_slug}/${u_rel}" ]]; then
                    printf 'new upstream       mates/%s/%s\n' "${c_slug}" "${u_rel}"
                    new_up=$((new_up + 1))
                fi
            done < "${up_list}"
        done < "${SLUG_SOURCES}"
    fi

    log "Summary: ok=${ok} pinned=${pinned_div} tampered=${tampered} missing=${missing} unregistered=${unregistered} stale=${stale} new_upstream=${new_up} removed_upstream=${removed_up}"
    if (( tampered > 0 || missing > 0 || unregistered > 0 || stale > 0 || new_up > 0 )); then
        exit 2
    fi
    exit 0
fi

# ---- import / --diff mode ---------------------------------------------------
PARSED="${TEMP_DIR}/parsed.tsv"
parse_manifest "${PARSED}"

diff_one_slug() {
    local sdir="$1" slug="$2" stype list_file entries_file dest_dir
    local drift=0 removed=0 rel key want_sha pinned local_sha
    # Self-import guard: refuse comparing against this repository or mates/.
    if [[ "${sdir}" == "${ROOT_DIR}" || "${sdir}" == "${ROOT_DIR}/mates" || "${sdir}" == "${ROOT_DIR}/mates/"* ]]; then
        fail "refusing self-import from ${sdir} (inside this thesis repository or its mates/ store)."
    fi
    [[ "${slug}" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || fail "invalid slug '${slug}'."
    [[ "${slug}" != manual ]] || fail "slug 'manual' is reserved; use --register for manual artifacts."

    stype="$(detect_source_type "${sdir}")"
    list_file="${TEMP_DIR}/files_${slug}"
    collect_source_list "${sdir}" "${stype}" "${list_file}"

    entries_file="${TEMP_DIR}/entries_${slug}"
    : > "${entries_file}"
    if [[ -s "${PARSED}" ]]; then
        STORY_PREFIX="${slug}/" LC_ALL=C awk -F '\037' '
            BEGIN { p = ENVIRON["STORY_PREFIX"] }
            index($1, p) == 1 { print substr($1, length(p) + 1) }
        ' "${PARSED}" | LC_ALL=C sort -u > "${entries_file}"
    fi
    # --diff still runs when the source dropped every file the slug's entries name.
    [[ -s "${list_file}" || -s "${entries_file}" ]] || fail "no importable ${stype} artifacts found in ${sdir}."

    dest_dir="${ROOT_DIR}/mates/${slug}"
    while IFS= read -r rel; do
        [[ -n "${rel}" ]] || continue
        key="${slug}/${rel}"
        want_sha="$(manifest_field "${PARSED}" "${key}" 2)"
        pinned="$(manifest_field "${PARSED}" "${key}" 4)"
        if [[ ! -f "${dest_dir}/${rel}" ]]; then
            printf 'new upstream      %s\n' "${rel}"; drift=$((drift + 1))
        else
            # Check local snapshot integrity before attributing a diff to upstream.
            if [[ -n "${want_sha}" ]]; then
                local_sha="$(story_sha256 "${dest_dir}/${rel}")" || fail "cannot compute SHA-256 for mates/${key}."
                if [[ "${local_sha}" != "${want_sha}" ]]; then
                    printf 'tampered          %s\n' "${rel}"; drift=$((drift + 1))
                    continue
                fi
            fi
            if ! cmp -s "${sdir}/${rel}" "${dest_dir}/${rel}"; then
                if [[ -n "${pinned}" ]]; then
                    printf 'pinned (upstream diverged)  %s\n' "${rel}"
                else
                    printf 'stale             %s  (upstream stamp: %s; imported stamp: %s)\n' \
                        "${rel}" "$(extract_stamp "${sdir}/${rel}")" "$(extract_stamp "${dest_dir}/${rel}")"
                    drift=$((drift + 1))
                fi
            fi
        fi
    done < "${list_file}"
    # A re-import never deletes a snapshot or its entry, so a file the source
    # dropped is reported, not counted as drift: exit 2 could never clear.
    while IFS= read -r rel; do
        [[ -n "${rel}" ]] || continue
        if [[ ! -f "${sdir}/${rel}" ]]; then
            printf 'removed upstream  %s\n' "${rel}"; removed=$((removed + 1))
        fi
    done < "${entries_file}"
    (( drift == 0 )) || return 2
    (( removed > 0 )) || log "mates/${slug}/ matches ${sdir}."
    return 0
}

if [[ "${MODE}" == 'diff' ]]; then
    # Bare --diff after the first import: check every non-manual slug recorded
    # in mates/MANIFEST.md against its own recorded source.
    if [[ -z "${SOURCE_INPUT}" && -z "${SLUG}" ]]; then
        RECORDED_SLUGS="$(manifest_recorded_sources "${PARSED}")"
        if [[ -n "${RECORDED_SLUGS}" ]]; then
            any_drift=false
            any_unknown=false
            while IFS=$'\037' read -r m_slug _m_type m_raw_dir; do
                [[ -n "${m_slug}" ]] || continue
                case "${m_raw_dir}" in
                    '$RESEARCH_HOME'|'$RESEARCH_HOME/'*|'${RESEARCH_HOME}'|'${RESEARCH_HOME}/'*)
                        if [[ -z "${RH_DIR}" ]]; then
                            printf 'unknown           mates/%s/ (source %s not reachable: RESEARCH_HOME is unset or missing)\n' "${m_slug}" "${m_raw_dir}"
                            any_unknown=true
                            continue
                        fi
                        ;;
                esac
                m_dir="$(expand_source_path "${m_raw_dir}")"
                if [[ -z "${m_dir}" || ! -d "${m_dir}" ]] || ! m_real="$(cd -- "${m_dir}" 2>/dev/null && pwd -P)"; then
                    printf 'unknown           mates/%s/ (source %s not reachable)\n' "${m_slug}" "${m_dir:-(none recorded)}"
                    any_unknown=true
                    continue
                fi
                log "Checking mates/${m_slug}/ against ${m_real}..."
                rc=0
                diff_one_slug "${m_real}" "${m_slug}" || rc=$?
                if (( rc == 2 )); then
                    any_drift=true
                elif (( rc != 0 )); then
                    any_unknown=true
                fi
            done <<< "${RECORDED_SLUGS}"
            if [[ "${any_unknown}" == true ]]; then
                log "A slug above has no reachable source: set RESEARCH_HOME, or pass --source PATH --slug NAME for it."
            fi
            if [[ "${any_drift}" == true ]]; then exit 2; fi
            if [[ "${any_unknown}" == true ]]; then exit 1; fi
            exit 0
        fi
    fi

    # With --slug and no --source: infer recorded source directory from MANIFEST.md.
    if [[ -z "${SOURCE_INPUT}" && -n "${SLUG}" && -s "${PARSED}" ]]; then
        inferred_src="$(STORY_SLUG="${SLUG}" LC_ALL=C awk -F '\037' '
            BEGIN { p = ENVIRON["STORY_SLUG"] "/" }
            index($1, p) == 1 && $6 != "" {
                rel = substr($1, length(p) + 1)
                print $6 "\037" rel
                exit
            }
        ' "${PARSED}")"
        if [[ -n "${inferred_src}" ]]; then
            raw_s="${inferred_src%%$'\037'*}"
            raw_r="${inferred_src#*$'\037'}"
            exp_s="$(expand_source_path "${raw_s}")"
            if [[ "${exp_s}" == *"/${raw_r}" ]]; then
                SOURCE_INPUT="${exp_s%"/${raw_r}"}"
            fi
        fi
    fi

    SOURCE_INPUT="${SOURCE_INPUT:-${RESEARCH_HOME:-}}"
    [[ -n "${SOURCE_INPUT}" ]] || fail 'pass --source PATH or set RESEARCH_HOME in .env.'
    [[ -d "${SOURCE_INPUT}" ]] || fail "source is not a directory: ${SOURCE_INPUT}"
    SOURCE_DIR="$(cd -- "${SOURCE_INPUT}" && pwd -P)"
    if [[ -z "${SLUG}" ]]; then
        SLUG="$(basename -- "${SOURCE_DIR}" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
    fi
    rc=0
    diff_one_slug "${SOURCE_DIR}" "${SLUG}" || rc=$?
    exit "${rc}"
fi

SOURCE_INPUT="${SOURCE_INPUT:-${RESEARCH_HOME:-}}"
[[ -n "${SOURCE_INPUT}" ]] || fail 'pass --source PATH or set RESEARCH_HOME in .env.'
[[ -d "${SOURCE_INPUT}" ]] || fail "source is not a directory: ${SOURCE_INPUT}"
SOURCE_DIR="$(cd -- "${SOURCE_INPUT}" && pwd -P)"

# Self-import guard: refuse importing this repository or anything under mates/.
if [[ "${SOURCE_DIR}" == "${ROOT_DIR}" || "${SOURCE_DIR}" == "${ROOT_DIR}/mates" || "${SOURCE_DIR}" == "${ROOT_DIR}/mates/"* ]]; then
    fail "refusing self-import from ${SOURCE_DIR} (inside this thesis repository or its mates/ store)."
fi

if [[ -z "${SLUG}" ]]; then
    SLUG="$(basename -- "${SOURCE_DIR}" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
fi
[[ "${SLUG}" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || fail "invalid slug '${SLUG}'."
[[ "${SLUG}" != manual ]] || fail "slug 'manual' is reserved; use --register for manual artifacts."

SOURCE_TYPE="$(detect_source_type "${SOURCE_DIR}")"

LIST_FILE="${TEMP_DIR}/files"
collect_source_list "${SOURCE_DIR}" "${SOURCE_TYPE}" "${LIST_FILE}"
[[ -s "${LIST_FILE}" ]] || fail "no importable ${SOURCE_TYPE} artifacts found in ${SOURCE_DIR}."

DEST_DIR="${ROOT_DIR}/mates/${SLUG}"

# Verify SHA-256 tool is available before modifying mates/.
command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1 || \
    fail 'neither shasum nor sha256sum is installed; cannot fingerprint imported evidence.'

# Pre-flight tamper guard: refuse overwriting any local copy whose on-disk
# SHA-256 disagrees with mates/MANIFEST.md unless --force is passed, so a hand
# edit under mates/ is never hidden silently by a re-import.
TAMPERED_KEYS=$'\n'
tampered_local=''
while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    dst="${DEST_DIR}/${rel}"
    key="${SLUG}/${rel}"
    if [[ -f "${dst}" ]]; then
        want_sha="$(manifest_field "${PARSED}" "${key}" 2)"
        if [[ -n "${want_sha}" ]]; then
            have_sha="$(story_sha256 "${dst}")" || fail "cannot compute SHA-256 for mates/${key}."
            if [[ "${have_sha}" != "${want_sha}" ]]; then
                tampered_local="${tampered_local}${key}"$'\n'
                TAMPERED_KEYS="${TAMPERED_KEYS}${key}"$'\n'
            fi
        fi
    fi
done < "${LIST_FILE}"
tampered_local="${tampered_local%$'\n'}"
if [[ -n "${tampered_local}" ]]; then
    if [[ "${FORCE}" == true ]]; then
        log "WARN: --force overwriting tampered local copy(ies) under mates/${SLUG}/ from upstream:"
        printf '%s\n' "${tampered_local}" | sed 's/^/      /'
    else
        printf '[STORY import] ERROR: refusing to overwrite tampered local copy(ies) under mates/%s/:\n' "${SLUG}" >&2
        printf '%s\n' "${tampered_local}" | sed 's/^/      /' >&2
        fail "Local bytes no longer match mates/MANIFEST.md. Run bash execs/scpts/import.sh --check (or /story-evid-curator) first, or pass --force to overwrite from upstream."
    fi
fi

mkdir -p "${ROOT_DIR}/mates"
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

UPDATES_INDEX="${TEMP_DIR}/updates.tsv"
: > "${UPDATES_INDEX}"
count=0
added_n=0
updated_n=0
unchanged_n=0
ignored=()

while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    dst="${DEST_DIR}/${rel}"
    dst_dir="$(dirname -- "${dst}")"
    key="${SLUG}/${rel}"
    old_sha="$(manifest_field "${PARSED}" "${key}" 2)"
    covers="$(manifest_field "${PARSED}" "${key}" 3)"
    pinned="$(manifest_field "${PARSED}" "${key}" 4)"
    prev_commit="$(manifest_field "${PARSED}" "${key}" 7)"
    prev_imported="$(manifest_field "${PARSED}" "${key}" 9)"
    covers="${covers:-${GENERIC_COVERS}}"
    src_record="$(format_source_path "${SOURCE_DIR}" "${rel}")"
    stamp="$(extract_stamp "${SOURCE_DIR}/${rel}")"

    was_tampered=false
    case "${TAMPERED_KEYS}" in
        *$'\n'"${key}"$'\n'*) was_tampered=true ;;
    esac

    if [[ ! -f "${dst}" ]] || ! cmp -s "${SOURCE_DIR}/${rel}" "${dst}"; then
        mkdir -p "${dst_dir}"
        # Atomic copy via temp file in destination dir + mv: never leaves a missing
        # snapshot if cp fails, and atomically replaces read-only snapshots.
        tmp_dst="$(mktemp "${dst_dir}/.story-import.XXXXXX")"
        cp -p "${SOURCE_DIR}/${rel}" "${tmp_dst}"
        chmod u+w "${tmp_dst}" 2>/dev/null || true
        mv -f "${tmp_dst}" "${dst}"
    fi

    warn_if_oversize "${dst}" "mates/${SLUG}/${rel}"
    if git -C "${ROOT_DIR}" check-ignore -q -- "mates/${SLUG}/${rel}" 2>/dev/null; then
        ignored+=("mates/${SLUG}/${rel}")
    fi

    new_sha="$(story_sha256 "${dst}")" || fail "cannot compute SHA-256 for mates/${key}."

    if [[ -z "${old_sha}" ]]; then
        printf 'added     %s\n' "${rel}"
        added_n=$((added_n + 1))
        pinned=''
        imported_date="${TODAY}"
        entry_commit="${SOURCE_COMMIT}"
    elif [[ "${old_sha}" != "${new_sha}" ]]; then
        printf 'updated   %s  %s -> %s\n' "${rel}" "${old_sha:0:12}" "${new_sha:0:12}"
        updated_n=$((updated_n + 1))
        pinned=''
        imported_date="${TODAY}"
        entry_commit="${SOURCE_COMMIT}"
    else
        # Bytes match recorded SHA-256: keep original imported: date (idempotent)
        # and keep a clean source-commit unless upgrading from missing/n/a/-dirty.
        if [[ "${was_tampered}" == true ]]; then
            printf 'restored  %s\n' "${rel}"
            updated_n=$((updated_n + 1))
        else
            printf 'unchanged %s\n' "${rel}"
            unchanged_n=$((unchanged_n + 1))
        fi
        imported_date="${prev_imported:-${TODAY}}"
        if [[ -z "${prev_commit}" || "${prev_commit}" == 'n/a' || "${prev_commit}" == *-dirty ]]; then
            entry_commit="${SOURCE_COMMIT}"
        else
            entry_commit="${prev_commit}"
        fi
    fi

    count=$((count + 1))
    block="${TEMP_DIR}/block_${count}"
    {
        printf '## %s\n' "${key}"
        printf -- '- source-type: %s\n' "${SOURCE_TYPE}"
        printf -- '- source: %s\n' "${src_record}"
        printf -- '- source-commit: %s\n' "${entry_commit}"
        printf -- '- source-stamp: %s\n' "${stamp}"
        printf -- '- sha256: %s\n' "${new_sha}"
        printf -- '- imported: %s\n' "${imported_date}"
        if [[ -n "${pinned}" ]]; then
            printf -- '- pinned: %s\n' "${pinned}"
        fi
        printf -- '- covers: %s\n' "${covers}"
    } > "${block}"
    printf '%s\t%s\n' "${key}" "${block}" >> "${UPDATES_INDEX}"
done < "${LIST_FILE}"

apply_manifest_updates "${UPDATES_INDEX}"

# A seeded bibliography is a starting point, not a verified one: its entries
# have no reading-note index rows yet, and the entry point still has its
# bibliography lines commented out until story-refs-curator activates them.
for bib in metds/refs/reference.bib manus/bibs/reference.bib; do
    [[ -f "${SOURCE_DIR}/${bib}" ]] || continue
    if [[ ! -f "${ROOT_DIR}/manus/bibs/reference.bib" ]]; then
        mkdir -p "${ROOT_DIR}/manus/bibs"
        tmp_bib="$(mktemp "${ROOT_DIR}/manus/bibs/.reference.bib.XXXXXX")"
        cp -p "${SOURCE_DIR}/${bib}" "${tmp_bib}"
        mv -f "${tmp_bib}" "${ROOT_DIR}/manus/bibs/reference.bib"
        log "seeded manus/bibs/reference.bib from ${bib}; its entries stay unverified until story-refs-curator indexes and verifies them and activates the bibliography."
    else
        log "kept manus/bibs/reference.bib; ${bib} from the source was not merged — add its works through story-refs-curator."
    fi
    break
done

log "Imported ${count} ${SOURCE_TYPE} artifact(s) into mates/${SLUG}/ (${added_n} added, ${updated_n} updated, ${unchanged_n} unchanged) from commit ${SOURCE_COMMIT}."
if (( ${#ignored[@]} > 0 )); then
    log "WARN: .gitignore ignores ${#ignored[@]} imported file(s), so git will not track them: ${ignored[*]}."
    log "      Add '!/mates/**' after its LaTeX build-file rules and before any .DS_Store rule, with a .env line right after it."
fi
