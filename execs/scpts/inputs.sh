#!/usr/bin/env bash
# Shared read-only runtime helpers and input discovery for run.sh, lint.sh,
# import.sh, fmt.sh, scan.sh, rekey.sh, and refs.sh. Call input discovery from
# the project root. TeX's recorder resolves includes, macros, and graphics for
# us; parsing \input commands alone would miss what TeX expands at build time.

if [[ -n "${_STORY_INPUTS_SH_LOADED:-}" ]]; then
    return 0
fi
_STORY_INPUTS_SH_LOADED=1

STORY_PATH_AWK='
function absolute(path, base) {
    if (path ~ /^".*"$/) path = substr(path, 2, length(path) - 2)
    if (path !~ /^\//) path = base "/" path
    return path
}
'

# Shared TeX line scanner.
# - strip_comment drops a comment starting at % after an even run of
#   backslashes (so \\% is a line break + comment, \% is a literal percent).
#   \verb[*]?<d>...<d> becomes one space; \url{...} and \href{...} keep their
#   first brace group verbatim so %20 inside URLs never truncates the line.
#   Sets comment_cut = 1 when a comment was stripped.
# - tex_line produces what TeX reads of one physical line.
# - physical_lines splits a record at lone CRs as well as LF/CRLF.
STORY_TEX_AWK='
function strip_comment(text,    kept, piece, delimiter, rest, end, before_brace, i, depth, ch) {
    comment_cut = 0
    kept = ""
    while (1) {
        if (substr(text, 1, 1) == "%") { comment_cut = 1; return kept }
        if (!match(text, /(^|[^\\])(\\\\)*(%|\\verb[*]?[^*[:alpha:][:space:]]|\\(url|href)[[:space:]]*\{)/)) return kept text
        piece = substr(text, RSTART, RLENGTH)
        if (substr(piece, length(piece), 1) == "%" && piece !~ /\\verb[*]?%$/) {
            comment_cut = 1
            return kept substr(text, 1, RSTART + RLENGTH - 2)
        }
        if (piece ~ /\\(url|href)[[:space:]]*\{$/) {
            before_brace = substr(text, 1, RSTART + RLENGTH - 1)
            rest = substr(text, RSTART + RLENGTH)
            depth = 1
            end = 0
            for (i = 1; i <= length(rest); i++) {
                ch = substr(rest, i, 1)
                if (ch == "\\" && i < length(rest)) { i++; continue }
                if (ch == "{") depth++
                else if (ch == "}") {
                    depth--
                    if (depth == 0) { end = i; break }
                }
            }
            if (!end) return kept text
            kept = kept before_brace substr(rest, 1, end)
            text = substr(rest, end + 1)
            continue
        }
        delimiter = substr(piece, length(piece), 1)
        kept = kept substr(text, 1, RSTART + index(piece, "\\verb") - 2) " "
        rest = substr(text, RSTART + RLENGTH)
        end = index(rest, delimiter)
        if (!end) return kept
        text = substr(rest, end + 1)
    }
}
function tex_line(text,    kept) {
    sub(/\r$/, "", text)
    sub(/^[ \t]+/, "", text)
    kept = strip_comment(text)
    if (comment_cut) return kept
    sub(/[ \t]+$/, "", kept)
    return kept " "
}
function physical_lines(text, parts,    count) {
    sub(/\r$/, "", text)
    count = split(text, parts, "\r")
    if (count == 0) { parts[1] = ""; count = 1 }
    return count
}
'

# Shared visible \todo counter. Supports optional [...] arguments (including
# nested braces and multi-line splits), skips verbatim-like environments, and
# avoids the \\todo{} false positive (even run of backslashes before todo).
STORY_TODO_AWK='
function take(line) {
    if (line == " ") { carry = ""; return }
    carry = carry line
    while (match(carry, /(^|[^\\])(\\\\)*\\todo([[:space:]]*\[([^]{}]|\{[^{}]*\})*\])*[[:space:]]*\{/)) {
        n++
        carry = substr(carry, RSTART + RLENGTH)
    }
    if (match(carry, /(^|[^\\])(\\\\)*\\([[:alpha:]]*([[:space:]]*\[([^]{}]|\{[^{}]*\})*\])*[[:space:]]*(\[[^]]*)?)?$/)) {
        _todo_tail = substr(carry, RSTART)
        if (substr(_todo_tail, 1, 1) != "\\") _todo_tail = substr(_todo_tail, 2)
        while (substr(_todo_tail, 1, 2) == "\\\\") _todo_tail = substr(_todo_tail, 3)
        carry = _todo_tail
    } else {
        carry = ""
    }
}
function todo_scan_raw(raw,    tl, m_start, m_len, end_pat, rest, pos) {
    while (1) {
        if (in_verb_env != "") {
            end_pat = "\\end{" in_verb_env "}"
            pos = index(raw, end_pat)
            if (pos > 0) {
                raw = substr(raw, pos + length(end_pat))
                in_verb_env = ""
                continue
            }
            return
        }
        tl = tex_line(raw)
        if (match(tl, /(^|[^\\])(\\\\)*\\begin[[:space:]]*\{[[:space:]]*(verbatim\*?|Verbatim|BVerbatim|LVerbatim|SaveVerbatim|lstlisting|minted|alltt)[[:space:]]*\}/)) {
            m_start = RSTART; m_len = RLENGTH
            take(substr(tl, 1, m_start - 1))
            carry = ""
            rest = substr(tl, m_start, m_len)
            sub(/^.*\\begin[[:space:]]*\{[[:space:]]*/, "", rest)
            sub(/[[:space:]]*\}$/, "", rest)
            in_verb_env = rest
            # Check raw text after \begin{...} in case \end{...} is on the same line.
            if (match(raw, /\\begin[[:space:]]*\{[[:space:]]*(verbatim\*?|Verbatim|BVerbatim|LVerbatim|SaveVerbatim|lstlisting|minted|alltt)[[:space:]]*\}/)) {
                raw = substr(raw, RSTART + RLENGTH)
                continue
            }
            return
        }
        take(tl)
        return
    }
}
FNR == 1 { carry = ""; in_verb_env = "" }
{
    count = physical_lines($0, parts)
    for (i = 1; i <= count; i++) todo_scan_raw(parts[i])
}
END { print n + 0 }
'

# Read the last assignment of KEY in ENV_FILE (default .env). Byte-safe under
# LC_ALL=C: strips UTF-8 BOM on line 1, optional leading export, whitespace
# after =, unquoted inline # comments, and one matched outer quote layer.
story_env_value() {
    local key="$1" file="${2:-${ENV_FILE:-.env}}"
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
                        if (tail ~ /^[[:space:]]*(#.*)?$/) {
                            val = out; closed = 1; break
                        }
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
                if (substr(val, 1, 1) == "#") {
                    val = ""
                } else {
                    sub(/[[:space:]]+#.*$/, "", val)
                    sub(/[[:space:]]+$/, "", val)
                }
            }
            last = val; found = 1
        }
        END { if (found) printf "%s", last }
    ' "${file}"
}

# Print lowercase hex SHA-256 of FILE, or fail non-zero if unreadable or if no
# SHA-256 tool (shasum/sha256sum) is installed. Never prints "n/a".
story_sha256() {
    local file="$1"
    if [[ ! -f "${file}" || ! -r "${file}" ]]; then
        printf 'story_sha256: cannot read %s\n' "${file}" >&2
        return 1
    fi
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -- "${file}" | LC_ALL=C awk '{print $1}'
    elif command -v sha256sum >/dev/null 2>&1; then
        sha256sum -- "${file}" | LC_ALL=C awk '{print $1}'
    else
        printf 'story_sha256: neither shasum nor sha256sum is installed.\n' >&2
        return 1
    fi
}

# Detect a usable UTF-8 locale once and print it (empty if none is available).
_STORY_UTF8_LOCALE_PROBED=false
_STORY_UTF8_LOCALE=''
story_utf8_locale() {
    if [[ "${_STORY_UTF8_LOCALE_PROBED}" == true ]]; then
        printf '%s' "${_STORY_UTF8_LOCALE}"
        return 0
    fi
    _STORY_UTF8_LOCALE_PROBED=true
    local cand
    for cand in "${LC_ALL:-}" "${LANG:-}" "C.UTF-8" "C.utf8" "en_US.UTF-8" "en_US.utf8"; do
        [[ -n "${cand}" ]] || continue
        case "${cand}" in
            *[Uu][Tt][Ff]*8*)
                if LC_ALL="${cand}" awk 'BEGIN { exit 0 }' </dev/null >/dev/null 2>&1; then
                    _STORY_UTF8_LOCALE="${cand}"
                    printf '%s' "${_STORY_UTF8_LOCALE}"
                    return 0
                fi
                ;;
        esac
    done
    if command -v locale >/dev/null 2>&1; then
        cand="$(locale -a 2>/dev/null | LC_ALL=C grep -Eim1 '^(c|en_us)\.utf-?8$' || true)"
        if [[ -n "${cand}" ]] && LC_ALL="${cand}" awk 'BEGIN { exit 0 }' </dev/null >/dev/null 2>&1; then
            _STORY_UTF8_LOCALE="${cand}"
            printf '%s' "${_STORY_UTF8_LOCALE}"
            return 0
        fi
    fi
}

# Strict UTF-8 check: prefers perl Encode::decode, else a probed iconv that
# rejects bad bytes and handles long CJK runs, then probes awk and sed in the
# caller's locale (catching sequences past U+10FFFF that macOS iconv accepts).
_STORY_UTF8_TOOL=''
_story_init_utf8_tool() {
    [[ -z "${_STORY_UTF8_TOOL}" ]] || return 0
    _STORY_UTF8_TOOL='none'
    if command -v perl >/dev/null 2>&1 && perl -MEncode -e 1 >/dev/null 2>&1; then
        _STORY_UTF8_TOOL='perl'
    elif command -v iconv >/dev/null 2>&1 \
        && printf 'caf\303\251\n' | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1 \
        && ! printf 'caf\351\n' | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1 \
        && LC_ALL=C awk 'BEGIN { for (i = 0; i < 1024; i++) printf "\344\270\255" }' | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1; then
        _STORY_UTF8_TOOL='iconv'
    fi
}

story_utf8_valid() {
    local file="$1"
    [[ -f "${file}" && -r "${file}" ]] || return 1
    _story_init_utf8_tool
    case "${_STORY_UTF8_TOOL}" in
        iconv)
            iconv -f UTF-8 -t UTF-8 2>/dev/null < "${file}" >/dev/null || return 1 ;;
        perl)
            perl -MEncode -e 'local $/; my $s = <STDIN>; $s = "" unless defined $s;
                eval { Encode::decode("UTF-8", $s, Encode::FB_CROAK); 1 } or exit 1' \
                2>/dev/null < "${file}" >/dev/null || return 1 ;;
    esac
    awk '{ sub(/^[[:space:]]+/, "") }' 2>/dev/null < "${file}" >/dev/null \
        && sed -nE 's/^[[:space:]]*x(.*)$/\1/p' 2>/dev/null < "${file}" >/dev/null
}

# Read `% key: value` metadata from degree/profile.tex (last matching line).
# Trims ASCII whitespace (and full-width U+3000 space when reading as UTF-8).
# Empty remainder returns "" (unset); multi-word or inline-commented values
# are returned verbatim so enum callers distinguish unset from invalid.
story_profile_value() {
    local key="$1" file="${2:-degree/profile.tex}" lc="${3-__AUTO__}" utf8_trim=1 bom fwsp
    [[ -f "${file}" && -r "${file}" ]] || return 0
    if [[ "${lc}" == "__AUTO__" ]]; then
        if story_utf8_valid "${file}"; then
            lc="$(story_utf8_locale)"
            [[ -n "${lc}" ]] || lc="${LC_ALL-}"
        else
            lc=C
        fi
    fi
    [[ "${lc}" != C && "${lc}" != POSIX ]] || utf8_trim=0
    bom="$(printf '\357\273\277')"
    fwsp="$(printf '\343\200\200')"
    STORY_PROF_KEY="${key}" STORY_UTF8_TRIM="${utf8_trim}" STORY_BOM="${bom}" STORY_FWSP="${fwsp}" LC_ALL="${lc}" awk '
        BEGIN {
            key = ENVIRON["STORY_PROF_KEY"]
            utrim = ENVIRON["STORY_UTF8_TRIM"] + 0
            bom = ENVIRON["STORY_BOM"]; blen = length(bom)
            fwsp = ENVIRON["STORY_FWSP"]; flen = length(fwsp)
            found = 0; last = ""
        }
        {
            line = $0
            sub(/\r$/, "", line)
            if (NR == 1 && blen > 0 && index(line, bom) == 1) line = substr(line, blen + 1)
            sub(/^[[:space:]]+/, "", line)
            if (substr(line, 1, 1) != "%") next
            line = substr(line, 2)
            sub(/^[[:space:]]+/, "", line)
            if (index(line, key ":") != 1) next
            val = substr(line, length(key) + 2)
            sub(/^[[:space:]]+/, "", val)
            sub(/[[:space:]]+$/, "", val)
            if (utrim && flen > 0) {
                while (1) {
                    changed = 0
                    if (substr(val, 1, flen) == fwsp) { val = substr(val, flen + 1); changed = 1 }
                    if (length(val) >= flen && substr(val, length(val) - flen + 1) == fwsp) { val = substr(val, 1, length(val) - flen); changed = 1 }
                    if (sub(/^[[:space:]]+/, "", val)) changed = 1
                    if (sub(/[[:space:]]+$/, "", val)) changed = 1
                    if (!changed) break
                }
            }
            last = val; found = 1
        }
        END { if (found) printf "%s", last }
    ' "${file}"
}

# Read `key: value` from a flat YAML file such as milestone.yml, or YAML
# frontmatter at the top of a Markdown file (stopping at the closing `---` so
# body prose cannot hijack frontmatter keys). Strips UTF-8 BOM on line 1,
# tolerates leading whitespace, strips unquoted inline comments and outer
# matching quotes, and takes the last matching key.
story_yml_value() {
    local file="$1" key="$2" lc="${3:-C}" bom
    [[ -f "${file}" && -r "${file}" ]] || return 0
    bom="$(printf '\357\273\277')"
    STORY_YML_KEY="${key}" STORY_BOM="${bom}" LC_ALL="${lc}" awk '
        BEGIN { key = ENVIRON["STORY_YML_KEY"]; bom = ENVIRON["STORY_BOM"]; blen = length(bom); found = 0; last = ""; in_fm = 0 }
        {
            line = $0
            sub(/\r$/, "", line)
            if (NR == 1 && blen > 0 && index(line, bom) == 1) line = substr(line, blen + 1)
            if (NR == 1 && line ~ /^---[[:space:]]*$/) { in_fm = 1; next }
            if (in_fm && line ~ /^---[[:space:]]*$/) exit
            sub(/^[[:space:]]+/, "", line)
            if (index(line, key ":") != 1) next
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
                        if (tail ~ /^[[:space:]]*(#.*)?$/) {
                            val = out; closed = 1; break
                        }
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
                if (substr(val, 1, 1) == "#") {
                    val = ""
                } else {
                    sub(/[[:space:]]+#.*$/, "", val)
                    sub(/[[:space:]]+$/, "", val)
                }
            }
            last = val; found = 1
        }
        END { if (found) printf "%s", last }
    ' "${file}"
}

# Resolve active entry point and build directory consistently across scripts.
# Args: [ROOT_DIR] [CLI_MAIN] [CLI_OUTDIR]
# Sets: STORY_ROOT_DIR, STORY_MAIN_TEX, STORY_MAIN_DIR, STORY_MAIN_BASE,
#       STORY_BUILD_DIR, STORY_MAIN_EXPLICIT, STORY_MAIN_IS_DEFAULT
story_resolve_main_and_build() {
    local root_arg="${1:-.}" cli_main="${2:-}" cli_outdir="${3:-}"
    local env_file default_main default_dir main_raw dir base out_dir
    STORY_ROOT_DIR="$(cd -P -- "${root_arg}" 2>/dev/null && pwd -P)" || STORY_ROOT_DIR="${root_arg}"
    env_file="${STORY_ROOT_DIR}/.env"

    default_main="${STORY_MAIN:-$(story_env_value STORY_MAIN "${env_file}")}"
    default_main="${default_main:-manus/main.tex}"
    [[ "${default_main}" == /* ]] || default_main="${STORY_ROOT_DIR}/${default_main}"
    default_dir="$(cd -P -- "$(dirname -- "${default_main}")" 2>/dev/null && pwd -P)" || default_dir="$(dirname -- "${default_main}")"
    default_main="${default_dir%/}/$(basename -- "${default_main}")"

    if [[ -n "${cli_main}" ]]; then
        STORY_MAIN_EXPLICIT=true
        main_raw="${cli_main}"
        [[ "${main_raw}" == /* ]] || main_raw="${PWD}/${main_raw}"
    else
        STORY_MAIN_EXPLICIT=false
        main_raw="${default_main}"
    fi
    dir="$(cd -P -- "$(dirname -- "${main_raw}")" 2>/dev/null && pwd -P)" || dir="$(dirname -- "${main_raw}")"
    base="$(basename -- "${main_raw}")"
    STORY_MAIN_DIR="${dir}"
    STORY_MAIN_TEX="${dir%/}/${base}"
    STORY_MAIN_BASE="$(basename -- "${STORY_MAIN_TEX}" .tex)"

    if [[ "${STORY_MAIN_TEX}" == "${default_main}" ]]; then
        STORY_MAIN_IS_DEFAULT=true
    else
        STORY_MAIN_IS_DEFAULT=false
    fi

    if [[ -n "${cli_outdir}" ]]; then
        out_dir="${cli_outdir}"
        [[ "${out_dir}" == /* ]] || out_dir="${PWD}/${out_dir}"
        STORY_BUILD_DIR="${out_dir}"
    elif [[ "${STORY_MAIN_DIR}" == "${STORY_ROOT_DIR}/manus" ]]; then
        STORY_BUILD_DIR="${STORY_ROOT_DIR}/wkdrs/builds"
    else
        STORY_BUILD_DIR="${STORY_MAIN_DIR}/.build"
    fi
}

# Print repository-relative file paths whose outline row has Status == retired.
story_retired_files() {
    local root="${1:-.}" outline
    outline="${root%/}/notes/outline.md"
    [[ -f "${outline}" && -r "${outline}" ]] || return 0
    LC_ALL=C awk '
        function trim(s) {
            gsub(/`/, "", s)
            gsub(/\001/, "|", s)
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
            return s
        }
        { sub(/\r$/, "") }
        /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; file_col = 0; status_col = 0; next }
        in_fence { next }
        /^[[:space:]]*\|/ {
            line = $0
            gsub(/\\[|]/, "\001", line)
            sub(/^[[:space:]]*\|/, "", line)
            sub(/\|[[:space:]]*$/, "", line)
            n = split(line, c, "|")
            if (!header) {
                header = 1
                file_col = 0; status_col = 0
                for (i = 1; i <= n; i++) {
                    h = trim(c[i])
                    if (h == "File") file_col = i
                    if (h == "Status") status_col = i
                }
                next
            }
            if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
            if (!file_col || !status_col) next
            if (trim(c[status_col]) == "retired") {
                p = trim(c[file_col])
                while (sub(/^\.\//, "", p)) {}
                if (p != "") print p
            }
            next
        }
        { header = 0; file_col = 0; status_col = 0 }
    ' "${outline}" | LC_ALL=C sort -u
}

_story_canonical_path() {
    local raw_parent="${1%/*}" base="${1##*/}" parent
    if [[ "${raw_parent}" == "$1" ]]; then
        raw_parent='.'
    elif [[ -z "${raw_parent}" ]]; then
        raw_parent='/'
    fi
    if [[ "${raw_parent}" == "${_STORY_LAST_RAW_PARENT:-}" && -n "${_STORY_LAST_CANON_PARENT:-}" ]]; then
        parent="${_STORY_LAST_CANON_PARENT}"
    else
        parent="$(cd -P -- "${raw_parent}" 2>/dev/null && pwd -P)" || parent="${raw_parent}"
        _STORY_LAST_RAW_PARENT="${raw_parent}"
        _STORY_LAST_CANON_PARENT="${parent}"
    fi
    STORY_CANON_PATH="${parent%/}/${base}"
}

story_normalize_paths() {
    local root="$1" path _STORY_LAST_RAW_PARENT='' _STORY_LAST_CANON_PARENT='' STORY_CANON_PATH=''
    STORY_BASE="${root}" LC_ALL=C awk "${STORY_PATH_AWK}"'
        BEGIN { base = ENVIRON["STORY_BASE"] }
        NF && !seen[$0]++ { print absolute($0, base) }
    ' | while IFS= read -r path; do
        # macOS /var and /private/var, and linked project directories, can
        # name the same input. Resolve its parent before deduplicating.
        _story_canonical_path "${path}"
        printf '%s\n' "${STORY_CANON_PATH#"${root}/"}"
    done | LC_ALL=C sort -u
}

story_collect_inputs() {
    local main="$1" fls="$2" root main_dir recorded='' bibliography='' path prior duplicate rebuild kind
    local retired_list='' rel_path
    local _STORY_LAST_RAW_PARENT='' _STORY_LAST_CANON_PARENT='' STORY_CANON_PATH=''
    root="$(pwd -P)"
    [[ "${main}" == /* ]] || main="${root}/${main}"
    main_dir="$(cd -P -- "$(dirname -- "${main}")" 2>/dev/null && pwd -P)" || main_dir="$(dirname -- "${main}")"
    main="${main_dir%/}/$(basename -- "${main}")"
    printf -v rebuild 'bash execs/run.sh --main %q -g' "${main#"${root}/"}"
    STORY_INPUTS_OK=false
    STORY_INPUTS_ERROR="build input list ${fls} is missing or unreadable; rebuild with ${rebuild}"
    if [[ -f "${fls}" && -r "${fls}" ]]; then
        if recorded="$(STORY_BASE="${main_dir}" LC_ALL=C awk "${STORY_PATH_AWK}"'
            BEGIN { base = ENVIRON["STORY_BASE"] }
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
                if [[ -n "${path}" ]] && [[ "${path}" == "${main}" || "${path}" -ef "${main}" ]]; then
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
    # source .bib/.bst records are needed; generated/output sections have four-
    # space indentation and are deliberately excluded.
    if [[ "${STORY_INPUTS_OK}" == true && -r "${fls%.fls}.fdb_latexmk" ]]; then
        bibliography="$(STORY_BASE="${main_dir}" LC_ALL=C awk "${STORY_PATH_AWK}"'
            BEGIN { base = ENVIRON["STORY_BASE"] }
            /^  "/ {
                path = substr($0, 4); end = index(path, "\"")
                if (!end) next
                path = substr(path, 1, end - 1)
                if (path ~ /\.(bib|bst)$/) print absolute(path, base)
            }
        ' "${fls%.fls}.fdb_latexmk" | while IFS= read -r path; do
            [[ -n "${path}" ]] || continue
            _story_canonical_path "${path}"
            printf '%s\n' "${STORY_CANON_PATH}"
        done)"
    fi

    _story_emit_input_files() {
        {
            printf '%s\n' "${main}"
            [[ -z "${recorded}" ]] || printf '%s\n' "${recorded}"
            [[ -z "${bibliography}" ]] || printf '%s\n' "${bibliography}"
        } | STORY_ROOT="${root}" LC_ALL=C awk '
            BEGIN { prefix = ENVIRON["STORY_ROOT"] "/"; plen = length(prefix) }
            NF {
                p = $0
                if (index(p, prefix) == 1) p = substr(p, plen + 1)
                print p
            }
        ' | LC_ALL=C sort -u
    }

    _story_emit_recorded_tex() {
        {
            printf '%s\n' "${main}"
            [[ -z "${recorded}" ]] || printf '%s\n' "${recorded}"
        } | STORY_ROOT="${root}" STORY_MAIN_DIR="${main_dir}" LC_ALL=C awk '
            BEGIN {
                root = ENVIRON["STORY_ROOT"] "/"; rlen = length(root)
                mdir = ENVIRON["STORY_MAIN_DIR"] "/"
            }
            /\.tex$/ && (index($0, root) == 1 || index($0, mdir) == 1) {
                p = $0
                if (index(p, root) == 1) p = substr(p, rlen + 1)
                print p
            }
        ' | LC_ALL=C sort -u
    }

    _story_emit_tex_paths() {
        if [[ -n "${manus_tex_list}" ]]; then
            printf '%s' "${manus_tex_list}" | story_normalize_paths "${root}"
        fi
        if [[ -e "${main}" || -L "${main}" ]]; then
            printf '%s\n' "${main#"${root}/"}"
        fi
        # Only project-owned TeX inputs belong in TODO/NUL scans; never sweep
        # system TeX Live .tex files. Paths in ${recorded} are already canonical.
        if [[ -n "${recorded}" ]]; then
            STORY_ROOT="${root}" STORY_MAIN_DIR="${main_dir}" LC_ALL=C awk '
                BEGIN {
                    root = ENVIRON["STORY_ROOT"] "/"; rlen = length(root)
                    mdir = ENVIRON["STORY_MAIN_DIR"] "/"
                }
                /\.tex$/ && (index($0, root) == 1 || index($0, mdir) == 1) {
                    p = $0
                    if (index(p, root) == 1) p = substr(p, rlen + 1)
                    print p
                }
            ' <<< "${recorded}"
        fi
    }

    # When the recorder is valid, track only what this build actually read:
    # ${main}, .fls inputs, and .fdb_latexmk bib sources (never unwired files
    # such as an unused main-zh.tex or a retired chapter).
    STORY_INPUT_FILES=()
    if [[ "${STORY_INPUTS_OK}" == true ]]; then
        while IFS= read -r path; do
            [[ -n "${path}" ]] || continue
            STORY_INPUT_FILES+=("${path}")
        done < <(_story_emit_input_files)
    fi

    retired_list="$(story_retired_files "${root}")"

    STORY_RECORDED_TEX_FILES=()
    if [[ "${STORY_INPUTS_OK}" == true ]]; then
        while IFS= read -r path; do
            [[ -n "${path}" ]] || continue
            STORY_RECORDED_TEX_FILES+=("${path}")
        done < <(_story_emit_recorded_tex)
    fi

    STORY_BROKEN_SYMLINKS=()
    local manus_tex_list=''
    while IFS= read -r path; do
        [[ -n "${path}" ]] || continue
        if [[ -L "${path}" && ! -e "${path}" ]]; then
            STORY_BROKEN_SYMLINKS+=("${path}")
            continue
        fi
        [[ -d "${path}" || -f "${path}" ]] || continue
        # Exclude unwired retired chapters/assets from the manuscript sweep;
        # a retired file that is still wired enters via ${recorded} below.
        if [[ -f "${path}" && -n "${retired_list}" ]]; then
            rel_path="${path#./}"
            case $'\n'"${retired_list}"$'\n' in
                *$'\n'"${rel_path}"$'\n'*) continue ;;
            esac
        fi
        manus_tex_list="${manus_tex_list}${path}"$'\n'
    done < <(find manus \( -type d -o \( -type f -o -type l \) -name '*.tex' \) -print 2>/dev/null || true)

    STORY_TEX_PATHS=()
    while IFS= read -r path; do
        [[ -n "${path}" ]] || continue
        duplicate=false
        # Recorder aliases (./, ../ and symlinks) must not multiply a TODO.
        for prior in ${STORY_TEX_PATHS[@]+"${STORY_TEX_PATHS[@]}"}; do
            if [[ "${path}" == "${prior}" || ( -e "${path}" && -e "${prior}" && "${path}" -ef "${prior}" ) ]]; then
                duplicate=true
                break
            fi
        done
        [[ "${duplicate}" == true ]] || STORY_TEX_PATHS+=("${path}")
    done < <(_story_emit_tex_paths | LC_ALL=C sort -u)
}

story_build_freshness() {
    local pdf="$1" path newer=0 missing=0 first_newer='' first_missing=''
    STORY_BUILD_STATE=unknown
    STORY_BUILD_REASON="${STORY_INPUTS_ERROR}"
    [[ "${STORY_INPUTS_OK}" == true ]] || return 0
    for path in ${STORY_INPUT_FILES[@]+"${STORY_INPUT_FILES[@]}"}; do
        if [[ -L "${path}" && ! -e "${path}" ]]; then
            missing=$((missing + 1))
            [[ -n "${first_missing}" ]] || first_missing="${path} (broken symlink)"
        elif [[ ! -f "${path}" || ! -r "${path}" ]]; then
            missing=$((missing + 1))
            [[ -n "${first_missing}" ]] || first_missing="${path}"
        elif [[ "${path}" -nt "${pdf}" ]]; then
            newer=$((newer + 1))
            [[ -n "${first_newer}" ]] || first_newer="${path}"
        fi
    done
    if (( newer > 0 || missing > 0 )); then
        STORY_BUILD_STATE=stale
        STORY_BUILD_REASON="${newer} source file(s) newer than the PDF${first_newer:+ (first: ${first_newer})}; ${missing} input file(s) missing or unreadable${first_missing:+ (first: ${first_missing})}"
    else
        STORY_BUILD_STATE=current
        STORY_BUILD_REASON=''
    fi
}
