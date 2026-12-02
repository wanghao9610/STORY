#!/usr/bin/env bash
# Shared read-only input discovery for lint and the workflow scan. Call from
# the project root. TeX's recorder resolves includes, macros and graphics for
# us; parsing \input commands would miss those that TeX expands at build time.

STORY_PATH_AWK='
function absolute(path, base) {
    if (path ~ /^".*"$/) path = substr(path, 2, length(path) - 2)
    if (path !~ /^\//) path = base "/" path
    return path
}
'

story_canonical_path() {
    local path="$1" parent
    # Resolve .. through the filesystem, not by deleting text: link/.. names
    # the target directory's parent. Keep missing paths so freshness can fail.
    parent="$(cd -P -- "${path%/*}" 2>/dev/null && pwd -P)" || parent="${path%/*}"
    printf '%s/%s\n' "${parent}" "${path##*/}"
}

_story_canonical_path() {
    local raw_parent="${1%/*}" base="${1##*/}" parent
    if [[ -n "${raw_parent}" && "${raw_parent}" == "${_STORY_LAST_RAW_PARENT:-}" && -n "${_STORY_LAST_CANON_PARENT:-}" ]]; then
        parent="${_STORY_LAST_CANON_PARENT}"
    else
        parent="$(cd -P -- "${raw_parent}" 2>/dev/null && pwd -P)" || parent="${raw_parent}"
        _STORY_LAST_RAW_PARENT="${raw_parent}"
        _STORY_LAST_CANON_PARENT="${parent}"
    fi
    STORY_CANON_PATH="${parent}/${base}"
}

story_normalize_paths() {
    local root="$1" path _STORY_LAST_RAW_PARENT='' _STORY_LAST_CANON_PARENT='' STORY_CANON_PATH=''
    LC_ALL=C awk -v base="${root}" "${STORY_PATH_AWK}"'NF && !seen[$0]++ { print absolute($0, base) }' |
        while IFS= read -r path; do
            # macOS /var and /private/var, and linked project directories, can
            # name the same input. Resolve its parent before deduplicating.
            _story_canonical_path "${path}"
            printf '%s\n' "${STORY_CANON_PATH#"${root}/"}"
        done | LC_ALL=C sort -u
}

story_collect_inputs() {
    local main="$1" fls="$2" root main_dir recorded='' bibliography='' path prior duplicate rebuild kind
    local _STORY_LAST_RAW_PARENT='' _STORY_LAST_CANON_PARENT='' STORY_CANON_PATH=''
    root="$(pwd -P)"
    [[ "${main}" == /* ]] || main="${root}/${main}"
    main_dir="$(cd -P -- "$(dirname -- "${main}")" 2>/dev/null && pwd -P)" || main_dir="$(dirname -- "${main}")"
    main="${main_dir}/$(basename -- "${main}")"
    printf -v rebuild 'bash execs/run.sh --main %q -g' "${main#"${root}/"}"
    STORY_INPUTS_OK=false
    STORY_INPUTS_ERROR="build input list ${fls} is missing or unreadable; rebuild with ${rebuild}"
    if [[ -f "${fls}" && -r "${fls}" ]]; then
        if recorded="$(LC_ALL=C awk -v base="${main_dir}" "${STORY_PATH_AWK}"'
            function emit(k, p,    key) {
                key = k "\t" p
                if (!(key in seen)) { seen[key] = 1; print key }
            }
            { sub(/\r$/, "") }
            /^PWD / { base = absolute(substr($0, 5), base) }
            /^INPUT / { emit("I", absolute(substr($0, 7), base)) }
            /^OUTPUT / { emit("O", absolute(substr($0, 8), base)) }
        ' "${fls}" |
            while IFS=$'\t' read -r kind path; do
                _story_canonical_path "${path}"
                printf '%s\t%s\n' "${kind}" "${STORY_CANON_PATH}"
            done | LC_ALL=C awk -F '\t' '
                $1 == "I" { inputs[$2] = 1 }
                $1 == "O" { outputs[$2] = 1 }
                END { for (p in inputs) if (!(p in outputs)) print p }
            ')"; then
            # A truncated or unrelated recorder must not certify this entry.
            while IFS= read -r path; do
                if [[ "${path}" == "${main}" || "${path}" -ef "${main}" ]]; then
                    STORY_INPUTS_OK=true
                    break
                fi
            done <<< "${recorded}"
        fi
        if [[ "${STORY_INPUTS_OK}" == false ]]; then
            STORY_INPUTS_ERROR="build input list ${fls} does not record the active entry point; rebuild with ${rebuild}"
            recorded=''
        fi
    fi
    # BibTeX/Biber inputs are in latexmk's database, not TeX's recorder. Only
    # source .bib/.bst records are needed; its generated/output sections have
    # four-space indentation and are deliberately excluded.
    if [[ "${STORY_INPUTS_OK}" == true && -r "${fls%.fls}.fdb_latexmk" ]]; then
        bibliography="$(LC_ALL=C awk -v base="${main_dir}" "${STORY_PATH_AWK}"'
            /^  "/ {
                path = substr($0, 4); end = index(path, "\"")
                if (!end) next
                path = substr(path, 1, end - 1)
                if (path ~ /\.(bib|bst)$/) print absolute(path, base)
            }
        ' "${fls%.fls}.fdb_latexmk")"
    fi

    STORY_INPUT_FILES=()
    while IFS= read -r path; do
        [[ -n "${path}" ]] || continue
        STORY_INPUT_FILES+=("${path}")
    done < <({
        printf '%s\n' "${main}" "${recorded}" "${bibliography}"
        # Preserve the existing whole-manuscript checks, even for unwired text.
        find manus degree \( -type f -o -type l \) \( -name '*.tex' -o -name '*.bib' -o -name '*.cls' -o -name '*.sty' -o -name '*.bst' \) -print 2>/dev/null |
            while IFS= read -r path; do [[ ! -f "${path}" ]] || printf '%s\n' "${path}"; done || true
    } | story_normalize_paths "${root}")

    STORY_TEX_PATHS=()
    while IFS= read -r path; do
        [[ -n "${path}" ]] || continue
        duplicate=false
        # Recorder aliases (./, ../ and symlinks) must not multiply a TODO.
        for prior in ${STORY_TEX_PATHS[@]+"${STORY_TEX_PATHS[@]}"}; do
            if [[ "${path}" == "${prior}" || "${path}" -ef "${prior}" ]]; then duplicate=true; break; fi
        done
        [[ "${duplicate}" == true ]] || STORY_TEX_PATHS+=("${path}")
    done < <({
        find manus \( -type d -o \( -type f -o -type l \) -name '*.tex' \) -print 2>/dev/null |
            while IFS= read -r path; do [[ ! -d "${path}" && ! -f "${path}" ]] || printf '%s\n' "${path}"; done || true
        [[ ! -e "${main}" && ! -L "${main}" ]] || printf '%s\n' "${main}"
        # Only project-owned TeX inputs (inside the repository root, or beside
        # an external entry point) belong in TODO/NUL scans; never sweep system
        # TeX Live .tex files such as pgfcore.code.tex.
        STORY_ROOT="${root}" STORY_MAIN_DIR="${main_dir}" LC_ALL=C awk '
            BEGIN {
                root = ENVIRON["STORY_ROOT"] "/"
                mdir = ENVIRON["STORY_MAIN_DIR"] "/"
            }
            /\.tex$/ && (index($0, root) == 1 || index($0, mdir) == 1) { print }
        ' <<< "${recorded}"
    } | story_normalize_paths "${root}")
}

story_build_freshness() {
    local pdf="$1" path newer=0 missing=0
    STORY_BUILD_STATE=unknown
    STORY_BUILD_REASON="${STORY_INPUTS_ERROR}"
    [[ "${STORY_INPUTS_OK}" == true ]] || return 0
    for path in "${STORY_INPUT_FILES[@]}"; do
        if [[ ! -f "${path}" || ! -r "${path}" ]]; then
            missing=$((missing + 1))
        elif [[ "${path}" -nt "${pdf}" ]]; then
            newer=$((newer + 1))
        fi
    done
    if (( newer > 0 || missing > 0 )); then
        STORY_BUILD_STATE=stale
        STORY_BUILD_REASON="${newer} source file(s) newer than the PDF; ${missing} input file(s) missing or unreadable"
    else
        STORY_BUILD_STATE=current
        STORY_BUILD_REASON=''
    fi
}
