#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/../.." && pwd -P)"
# shellcheck disable=SC2034 # consumed by sourced execs/scpts/inputs.sh
ENV_FILE="${ROOT_DIR}/.env"
CLI_MAIN=""
CLI_OUTDIR=""
NO_BUILD=false
DEPOSIT=false
HARD=0
WARNS=0

# shellcheck source=execs/scpts/inputs.sh
source "${SCRIPT_DIR}/inputs.sh"

log() { printf '[STORY lint] %s\n' "$*"; }
hard() { printf '[STORY lint] FAIL: %s\n' "$*" >&2; HARD=$((HARD + 1)); }
warn() { printf '[STORY lint] WARN: %s\n' "$*"; WARNS=$((WARNS + 1)); }
deposit_or_warn() {
    if [[ "${DEPOSIT}" == true ]]; then
        hard "$*"
    else
        warn "$*"
    fi
}

# Reuse shared TeX/TODO awk programs from inputs.sh.
TEX_AWK="${STORY_TEX_AWK}"
TODO_AWK="${STORY_TODO_AWK}"

utf8_valid() {
    story_utf8_valid "$1"
}

# has_nul FILE — whether FILE holds a NUL byte, as UTF-16 and UTF-32 text does.
has_nul() {
    local count
    count="$(LC_ALL=C tr -cd '\000' 2>/dev/null < "$1" | LC_ALL=C wc -c | LC_ALL=C tr -d '[:space:]' || true)"
    (( ${count:-0} > 0 ))
}

META_WARNED=$'\n'
META_LC=''
meta_lc() {
    if utf8_valid "$1"; then
        META_LC="${LC_ALL-}"
        return 0
    fi
    META_LC=C
    case "${META_WARNED}" in
        *$'\n'"$1"$'\n'*) return 0 ;;
    esac
    META_WARNED="${META_WARNED}$1"$'\n'
    warn "$1 is not valid UTF-8, so lint read it byte by byte; save it as UTF-8."
}

# Extract \input, \include, \subfile, \import, \subimport targets in order from a TeX file.
extract_main_inputs() {
    local tex_file="$1"
    LC_ALL=C awk "${TEX_AWK}"'
        function emit_path(p) {
            sub(/^[[:space:]]+/, "", p)
            sub(/[[:space:]]+$/, "", p)
            while (sub(/^\.\//, "", p)) {}
            if (p != "") print p
        }
        function flush(    command, dir, file) {
            while (match(buffer, /\\(input|include|subfile)[[:space:]]*\{[^}]*\}|\\(sub)?import[[:space:]]*\{[^}]*\}[[:space:]]*\{[^}]*\}/)) {
                command = substr(buffer, RSTART, RLENGTH)
                buffer = substr(buffer, RSTART + RLENGTH)
                if (command ~ /^\\(sub)?import/) {
                    match(command, /\{[^}]*\}/)
                    dir = substr(command, RSTART + 1, RLENGTH - 2)
                    command = substr(command, RSTART + RLENGTH)
                    match(command, /\{[^}]*\}/)
                    file = substr(command, RSTART + 1, RLENGTH - 2)
                    sub(/\/$/, "", dir)
                    emit_path((dir != "" ? dir "/" : "") file)
                } else {
                    match(command, /\{[^}]*\}$/)
                    emit_path(substr(command, RSTART + 1, RLENGTH - 2))
                }
            }
            buffer = ""
        }
        {
            count = physical_lines($0, parts)
            for (i = 1; i <= count; i++) {
                line = tex_line(parts[i])
                if (line == " ") flush(); else buffer = buffer line
            }
        }
        END { flush() }
    ' "${tex_file}" 2>/dev/null || true
}

check_prose_patterns() {
    local file file_output prose_output='' location patterns snippet program prose_lc
    local prose_count=0 prose_rc stopped=0 skipped=0 is_zh_main=false table_file=0
    local -a prose_files=()
    local -a candidates=()

    if [[ "${DISSERTATION_LANG:-}" == zh || "${MAIN_BASE}" == *-zh ]]; then
        is_zh_main=true
    fi

    # Build active prose candidate set:
    # - Always include project-owned fronts/chaps/backs/figs/tabs recorded in
    #   .fls (when valid), never descending into manus/figs/srcs/.
    # - Include non-retired chapters, figure files, and tables under manus/
    #   (skipping opposite-language -zh.tex files unless recorded in .fls).
    # - When .fls is unavailable, include fronts/chaps/backs/figs/tabs wired via
    #   \input in MAIN_TEX.
    _collect_prose_candidates() {
        local f inp dir
        if [[ "${STORY_INPUTS_OK}" == true ]]; then
            for f in ${STORY_RECORDED_TEX_FILES[@]+"${STORY_RECORDED_TEX_FILES[@]}"}; do
                case "${f}" in
                    manus/figs/srcs/*) continue ;;
                    manus/fronts/*.tex|manus/chaps/*.tex|manus/backs/*.tex|manus/figs/*.tex|manus/tabs/*.tex)
                        printf '%s\n' "${f}"
                        ;;
                esac
            done
        elif [[ -n "${MAIN_INPUTS:-}" ]]; then
            while IFS= read -r inp; do
                [[ -n "${inp}" ]] || continue
                case "${inp}" in
                    figs/srcs/*) continue ;;
                    fronts/*|chaps/*|backs/*|figs/*|tabs/*)
                        [[ "${inp}" == *.tex ]] || inp="${inp}.tex"
                        [[ -f "manus/${inp}" ]] && printf 'manus/%s\n' "${inp}"
                        ;;
                esac
            done <<< "${MAIN_INPUTS}"
        fi
        # Include non-retired chapters, top-level figure files, and tables so
        # active drafts are still reviewed before the next build or wiring step.
        for dir in manus/chaps manus/figs manus/tabs; do
            [[ -d "${dir}" ]] || continue
            find "${dir}" -maxdepth 1 \( -type f -o -type l \) -name '*.tex' ! -name '.*' -print 2>/dev/null | \
                while IFS= read -r f; do
                    [[ -f "${f}" ]] || continue
                    if [[ -n "${RETIRED_FILES:-}" ]]; then
                        case $'\n'"${RETIRED_FILES}"$'\n' in
                            *$'\n'"${f}"$'\n'*) continue ;;
                        esac
                    fi
                    if [[ "${is_zh_main}" == false && "${f}" == *-zh.tex ]]; then
                        continue
                    fi
                    printf '%s\n' "${f}"
                done || true
        done
    }

    while IFS= read -r file; do
        [[ -n "${file}" ]] || continue
        candidates+=("${file}")
    done < <(_collect_prose_candidates | LC_ALL=C sort -u)

    for file in ${candidates[@]+"${candidates[@]}"}; do
        [[ -n "${file}" ]] || continue
        case "${UNREAD_TEX}" in
            *$'\n'"${file}"$'\n'*) skipped=$((skipped + 1)); continue ;;
        esac
        if [[ ! -r "${file}" ]]; then
            warn "${file} cannot be read, so its prose went unreviewed."
            skipped=$((skipped + 1))
        elif utf8_valid "${file}"; then
            prose_files+=("${file}")
        else
            warn "${file} is not valid UTF-8, so its prose went unreviewed; save it as UTF-8."
            skipped=$((skipped + 1))
        fi
    done

    if (( ${#prose_files[@]} == 0 )); then
        (( skipped > 0 )) || log 'Prose review: no front-matter, chapter, back-matter, figure, or table TeX files found.'
        return
    fi

    prose_lc="$(story_utf8_locale)"
    [[ -n "${prose_lc}" ]] || prose_lc="${LC_ALL-}"

    program="${TEX_AWK}"'
        function add_pattern(name) {
            if (patterns != "") patterns = patterns ","
            patterns = patterns name
            pattern_count++
        }
        function flush_paragraph(    lower, stock_text, stock_count, chatbot, excerpt) {
            if (paragraph == "") return

            lower = tolower(paragraph)
            patterns = ""
            pattern_count = 0
            chatbot = 0

            if (lower ~ /(i hope this helps|would you like me to|let me know if|up to my last training|let.s (dive|explore|break this down)|without further ado)/ ||
                paragraph ~ /(希望这对(您|你)有帮助|如果(您|你).*(请告诉我|告诉我)|让我们(深入探讨|来看看|分析一下)|根据我最后的训练)/) {
                add_pattern("chatbot-residue")
                chatbot = 1
            }
            if (lower ~ /(stands? as (a )?(testament|reminder)|pivotal (role|moment)|underscores? (the )?(importance|significance)|evolving landscape|lays? (a |the )?foundation|sets? the stage)/ ||
                paragraph ~ /(具有[^。；;.]*(重要|深远)[^。；;.]*意义|标志着[^。；;.]*(转折|转变|里程碑)|(彰显|凸显)[^。；;.]*(重要性|意义)|奠定[^。；;.]*基础|不断演变的[^。；;.]*格局)/) {
                add_pattern("inflated-significance")
            }
            if (lower ~ /((experts?|observers?|critics?) (argue|believe|suggest|note)|industry reports? (show|suggest|indicate)|studies have shown)/ ||
                paragraph ~ /((专家|学者|业内人士)(普遍)?(认为|指出|表示)|行业报告(显示|指出|表明)|已有研究(认为|指出|表明|显示)|一些批评者认为)/) {
                add_pattern("vague-attribution")
            }
            if (lower ~ /(not (only|merely|just)[^.;]*but( also)?|not just[^.;]*it is)/ ||
                paragraph ~ /(不仅[^。；;.]*而且|不仅[^。；;.]*还|不仅[^。；;.]*更|不只是[^。；;.]*而是|不是[^。；;.]*而是)/) {
                add_pattern("formulaic-contrast")
            }
            if (lower ~ /(it is (important to note|worth noting)|it should be noted|this (section|chapter) (delves into|explores|examines)|in order to|the following section)/ ||
                paragraph ~ /(值得注意的是|需要指出的是|不难发现|本(节|章|文)将(深入)?(探讨|分析|研究)|为了实现这一(目标|目的))/) {
                add_pattern("stock-signposting")
            }
            if (lower ~ /, (highlighting|underscoring|showcasing|ensuring|reflecting|demonstrating) / ||
                paragraph ~ /(从而(彰显|体现|确保|促进|说明)|进而(彰显|体现|推动|促进|说明)|这(充分)?(彰显|体现|凸显))/) {
                add_pattern("shallow-analysis")
            }
            if (lower ~ /(despite (these|the) challenges|future outlook|future looks bright|continues? to (thrive|flourish))/ ||
                paragraph ~ /(尽管[^。；;.]*(挑战|困难)|未来展望|前景(十分|非常)?(广阔|光明)|继续(蓬勃发展|迈向))/) {
                add_pattern("generic-outlook")
            }
            if (lower ~ /(at its core|what really matters|the real question is|the heart of the matter)/ ||
                paragraph ~ /(归根结底|从本质上说|真正重要的是|真正的问题是|问题的核心在于)/) {
                add_pattern("manufactured-depth")
            }

            stock_text = lower
            stock_count = gsub(/(crucial|pivotal|intricate|landscape|delve|underscore|showcase|foster|tapestry)/, "&", stock_text)
            stock_text = paragraph
            stock_count += gsub(/(至关重要|深入探讨|不断演变|格局|彰显|赋能|协同|多维度)/, "&", stock_text)
            if (stock_count >= 3) add_pattern("stock-diction")

            if (chatbot || pattern_count >= 2) {
                excerpt = paragraph
                gsub(/[[:space:]]+/, " ", excerpt)
                sub(/^[[:space:]]+/, "", excerpt)
                sub(/[[:space:]]+$/, "", excerpt)
                # Character-safe truncation inside the UTF-8 locale.
                if (length(excerpt) > 140) excerpt = substr(excerpt, 1, 137) "..."
                printf "%s:%d\t%s\t%s\n", current_file, paragraph_start, patterns, excerpt
            }
            paragraph = ""
        }
        FNR == 1 {
            if (NR > 1) flush_paragraph()
            current_file = FILENAME
            paragraph = ""
            skip_env = ""
            caption_active = 0
            caption_depth = 0
        }
        {
            raw = $0
            gsub(/\r/, "", raw)
            if (skip_env != "") {
                if (index(raw, "\\end{" skip_env "}") > 0) {
                    skip_env = ""
                }
                next
            }
            line = strip_comment(raw)
            trimmed = line
            sub(/^[[:space:]]+/, "", trimmed)
            sub(/[[:space:]]+$/, "", trimmed)

            if (match(trimmed, /^\\begin[[:space:]]*\{[[:space:]]*(verbatim\*?|Verbatim|BVerbatim|LVerbatim|SaveVerbatim|lstlisting|minted|alltt|quote|quotation|equation\*?|align\*?|gather\*?|multline\*?|flalign\*?|eqnarray\*?|tabular\*?|tabularx|longtable|array)[[:space:]]*\}/)) {
                env = substr(trimmed, RSTART, RLENGTH)
                sub(/^\\begin[[:space:]]*\{[[:space:]]*/, "", env)
                sub(/[[:space:]]*\}$/, "", env)
                if (!(table_file && env == "longtable")) {
                    flush_paragraph()
                    if (index(trimmed, "\\end{" env "}") == 0) skip_env = env
                    next
                }
            }

            caption_ends = 0
            if (table_file) {
                if (!caption_active) {
                    if (!match(line, /(^|[^\\])(\\\\)*\\(sub)?caption\*?([[:space:]]*\[[^]]*\])?[[:space:]]*\{/)) next
                    flush_paragraph()
                    caption_active = 1
                    caption_depth = 0
                    line = substr(line, RSTART + RLENGTH - 1)
                }
                cap_buf = ""
                for (ci = 1; ci <= length(line); ci++) {
                    ch = substr(line, ci, 1)
                    if (ch == "\\" && ci < length(line)) {
                        cap_buf = cap_buf substr(line, ci, 2)
                        ci++
                        continue
                    }
                    if (ch == "{") {
                        caption_depth++
                        if (caption_depth > 1) cap_buf = cap_buf ch
                    } else if (ch == "}") {
                        caption_depth--
                        if (caption_depth <= 0) {
                            caption_active = 0
                            caption_ends = 1
                            break
                        }
                        cap_buf = cap_buf ch
                    } else {
                        cap_buf = cap_buf ch
                    }
                }
                line = cap_buf
                trimmed = line
                sub(/^[[:space:]]+/, "", trimmed)
                sub(/[[:space:]]+$/, "", trimmed)
            }

            if (trimmed ~ /^\\parahead[[:space:]]*\{/) {
                flush_paragraph()
                sub(/^[[:space:]]*\\parahead[[:space:]]*\{([^{}]|\{[^{}]*\})*\}[[:space:]]*/, "", line)
                trimmed = line
                sub(/^[[:space:]]+/, "", trimmed)
                sub(/[[:space:]]+$/, "", trimmed)
                if (trimmed == "") {
                    if (caption_ends) flush_paragraph()
                    next
                }
            }

            if (trimmed == "" || trimmed ~ /^\\(begin|end|chapter|section|subsection|subsubsection|paragraph|label|input|include|subfile|bibliography|bibliographystyle)[*]?[[:space:]]*\{/) {
                flush_paragraph()
                next
            }

            clean = line
            # Strip citation, cross-reference, label, url, and href URL argument.
            gsub(/\\algref\*?\{[^}]*\}(\{[^}]*\})?/, " ", clean)
            gsub(/\\(crefrange|Crefrange)\*?([[:space:]]*\[[^]]*\])*\{[^}]*\}[[:space:]]*\{[^}]*\}/, " ", clean)
            gsub(/\\([a-zA-Z]*[Cc]ite[a-zA-Z]*|nocite|ref|eqref|autoref|cref|Cref|cpageref|Cpageref|chapref|Chapref|figref|tabref|eqnref|appref|Appref|label|url)\*?([[:space:]]*\[[^]]*\])*\{[^}]*\}/, " ", clean)
            gsub(/\\href([[:space:]]*\[[^]]*\])*\{[^}]*\}/, " ", clean)
            gsub(/\$\$[^$]*\$\$/, " ", clean)
            gsub(/\$[^$]*\$/, " ", clean)
            gsub(/\\[[:alpha:]@]+[*]?/, " ", clean)
            gsub(/[{}]/, " ", clean)
            gsub(/[[:space:]]+/, " ", clean)
            sub(/^[[:space:]]+/, "", clean)
            sub(/[[:space:]]+$/, "", clean)
            if (clean == "") {
                if (caption_ends) flush_paragraph()
                next
            }

            if (paragraph == "") paragraph_start = FNR
            paragraph = paragraph " " clean
            if (caption_ends) flush_paragraph()
        }
        END { flush_paragraph() }
    '

    # One awk per file under a UTF-8 locale so Chinese patterns always work
    # even if the caller invoked lint under LC_ALL=C. Figure and table files
    # scan captions only (never tabular cells or figure graphics).
    for file in "${prose_files[@]}"; do
        table_file=0
        case "${file}" in
            manus/figs/srcs/*) continue ;;
            manus/figs/*|manus/tabs/*) table_file=1 ;;
        esac
        prose_rc=0
        file_output="$(LC_ALL="${prose_lc}" awk -v table_file="${table_file}" "${program}" "${file}")" || prose_rc=$?
        if (( prose_rc != 0 )); then
            warn "the prose review of ${file} stopped early (awk exit ${prose_rc}), so part of it went unreviewed."
            stopped=$((stopped + 1))
        fi
        [[ -z "${file_output}" ]] || prose_output="${prose_output}${file_output}"$'\n'
    done

    if [[ -z "${prose_output}" ]]; then
        (( stopped > 0 )) || log 'Prose review: no high-confidence chatbot residue or clustered formulaic prose found.'
        return
    fi

    while IFS=$'\t' read -r location patterns snippet; do
        [[ -n "${location}" ]] || continue
        warn "${location}: prose review (${patterns}); ${snippet}"
        prose_count=$((prose_count + 1))
    done <<< "${prose_output}"
    log "Prose review: ${prose_count} passage(s) need human review; findings are advisory, not proof of AI authorship."
}

natural_key_sort() {
    LC_ALL=C awk '{
        s = $0; k = ""
        while (match(s, /[0-9]+/)) {
            d = substr(s, RSTART, RLENGTH)
            while (length(d) < 20) d = "0" d
            k = k substr(s, 1, RSTART - 1) d
            s = substr(s, RSTART + RLENGTH)
        }
        printf "%s%s\t%s\n", k, s, $0
    }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1 -k2,2 | LC_ALL=C cut -f2
}

natural_key_ties() {
    LC_ALL=C awk '{
        s = $0; k = ""
        while (match(s, /[0-9]+/)) {
            d = substr(s, RSTART, RLENGTH)
            while (length(d) < 20) d = "0" d
            k = k substr(s, 1, RSTART - 1) d
            s = substr(s, RSTART + RLENGTH)
        }
        k = k s
        if (k in seen) { print seen[k] "\t" $0; exit }
        seen[k] = $0
    }'
}

manuscript_names() {
    local listed ignored
    [[ -d "$1" ]] || return 0
    if [[ "$2" == files ]]; then
        listed="$(find "$1" -mindepth 1 -maxdepth 1 \( -type f -o -type l \) ! -name '.*' 2>/dev/null | LC_ALL=C sort || true)"
    else
        listed="$(find "$1" -mindepth 1 -maxdepth 1 \( -type f -o -type d -o -type l \) ! -name '.*' 2>/dev/null | LC_ALL=C sort || true)"
    fi
    [[ -n "${listed}" ]] || return 0
    if [[ "${IN_GIT_TREE:-false}" == true ]]; then
        ignored="$(printf '%s\n' "${listed}" | LC_ALL=C tr '\n' '\0' | git check-ignore -z --stdin 2>/dev/null | LC_ALL=C tr '\0' '\n' || true)"
        if [[ -n "${ignored}" ]]; then
            listed="$(printf '%s\n' "${listed}" | LC_ALL=C grep -vxF -f <(printf '%s\n' "${ignored}") || true)"
        fi
    fi
    [[ -n "${listed}" ]] || return 0
    printf '%s\n' "${listed}" | LC_ALL=C sed 's#.*/##' | LC_ALL=C sort
}

readable_sources() {
    local path
    while IFS= read -r path; do
        if [[ -n "${path}" && -f "${path}" && -r "${path}" ]]; then
            printf '%s\n' "${path}"
        fi
    done <<< "$(find "$@" 2>/dev/null | LC_ALL=C sort || true)"
}

check_file_names() {
    local slug='[a-z][a-z0-9]*(-[a-z0-9]+)*'
    local warns_before="${WARNS}" dir pattern expected name names natural diverge pair mixed
    local chapter_keys=' ' appendix_keys=' ' zero_key='00' one_digit_keys='^ ([0-9] )+$'
    local key includer includer_key includer_stem kind target base asset candidate matches
    local seen_includes=$'\n'
    local width first_name first_width graphicspath_dir='' IN_GIT_TREE=false
    local -a dirs=(manus/chaps manus/backs manus/figs manus/figs/srcs manus/tabs)
    local -a modes=(files files files all files)
    local -a readable=(true true true true true)
    local -a patterns=(
        "^[0-9]{1,2}_${slug}\\.tex\$"
        "^[a-z]_${slug}\\.tex\$"
        "^([0-9]{1,2}|[a-z])_${slug}\\.tex\$"
        "^([0-9]{1,2}|[a-z])_${slug}(\\.[a-z0-9]+)*\$"
        "^([0-9]{1,2}|[a-z])_${slug}\\.tex\$"
    )
    local -a expects=('<nn>_<slug>.tex' '<letter>_<slug>.tex' '<owner>_<slug>.tex' '<owner>_<slug> or <owner>_<slug>.<ext>' '<owner>_<slug>.tex')
    local -a listings=() includers=() sources=()
    local i

    if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        IN_GIT_TREE=true
    fi
    for i in 0 1 2 3 4; do
        dir="${dirs[i]}"
        if [[ -d "${dir}" && ! ( -r "${dir}" && -x "${dir}" ) ]]; then
            warn "${dir} cannot be read, so its file names went unchecked (conventions §5)."
            readable[i]=false
            listings[i]=''
            continue
        fi
        listings[i]="$(manuscript_names "${dir}" "${modes[i]}" || true)"
    done
    if [[ -d manus/fronts && ! ( -r manus/fronts && -x manus/fronts ) ]]; then
        warn "manus/fronts cannot be read, so the keys of the assets it includes went unchecked (conventions §5)."
    fi

    # 1. Grammar.
    for i in 0 1 2 3 4; do
        dir="${dirs[i]}"; pattern="${patterns[i]}"; expected="${expects[i]}"
        while IFS= read -r name; do
            [[ -n "${name}" ]] || continue
            if [[ "${name}" =~ ${pattern} ]]; then
                continue
            fi
            warn "file name ${dir}/${name} is not ${expected} (conventions §5): one '_' after the key, a slug of lowercase letters and digits that starts with a letter and joins its words with '-', and lowercase extensions."
        done <<< "${listings[i]}"
    done

    # 2. Order & key width.
    for i in 0 1 2 3 4; do
        dir="${dirs[i]}"; names="${listings[i]}"
        [[ -n "${names}" ]] || continue
        natural="$(printf '%s\n' "${names}" | natural_key_sort)"
        if [[ "${names}" != "${natural}" ]]; then
            diverge="$(LC_ALL=C awk 'NR == FNR { a[FNR] = $0; next } a[FNR] != $0 { print a[FNR] "\t" $0; exit }' \
                <(printf '%s\n' "${names}") <(printf '%s\n' "${natural}"))"
            warn "file names in ${dir}/ sort differently: git and ls list ${diverge%%$'\t'*} before ${diverge#*$'\t'}, but VS Code, Overleaf, and Finder list ${diverge#*$'\t'} first; give every key in the directory one width and zero-pad digit runs inside slugs (conventions §5)."
            continue
        fi
        first_name=''; first_width=''; mixed=false
        while IFS= read -r name; do
            [[ "${name}" =~ ^([0-9]+)_ ]] || continue
            width="${#BASH_REMATCH[1]}"
            if [[ -z "${first_width}" ]]; then
                first_name="${name}"; first_width="${width}"
            elif [[ "${width}" != "${first_width}" ]]; then
                warn "file names in ${dir}/ mix key widths: ${first_name} has a ${first_width}-digit key and ${name} a ${width}-digit key; give every key in the directory one width (conventions §5)."
                mixed=true
                break
            fi
        done <<< "${names}"
        [[ "${mixed}" == false ]] || continue
        pair="$(printf '%s\n' "${names}" | natural_key_ties)"
        if [[ -n "${pair}" ]]; then
            warn "file names in ${dir}/ sort differently in Finder than in git and ls: ${pair%%$'\t'*} and ${pair#*$'\t'} differ only in a number's leading zeros; zero-pad every digit run inside a slug to one width across the directory (conventions §5)."
        fi
    done

    # 3. Owner exists: matches chapter key, appendix key, or the exact zero_key.
    while IFS= read -r name; do
        if [[ "${name}" =~ ^([0-9]{1,2})_.*\.tex$ ]]; then
            chapter_keys="${chapter_keys}${BASH_REMATCH[1]} "
        fi
    done <<< "${listings[0]}"
    while IFS= read -r name; do
        if [[ "${name}" =~ ^([a-z])_.*\.tex$ ]]; then
            appendix_keys="${appendix_keys}${BASH_REMATCH[1]} "
        fi
    done <<< "${listings[1]}"
    if [[ "${chapter_keys}" =~ ${one_digit_keys} ]]; then
        zero_key='0'
    fi
    for i in 2 3 4; do
        dir="${dirs[i]}"
        while IFS= read -r name; do
            [[ "${name}" =~ ^([0-9]{1,2}|[a-z])_ ]] || continue
            key="${BASH_REMATCH[1]}"
            case "${chapter_keys}${appendix_keys# } " in
                *" ${key} "*) continue ;;
            esac
            if [[ "${key}" == "${zero_key}" ]]; then
                continue
            fi
            case "${key}" in
                [0-9]*) [[ "${readable[0]}" == true ]] || continue ;;
                *) [[ "${readable[1]}" == true ]] || continue ;;
            esac
            warn "file name ${dir}/${name} has no owner: its key ${key} names no chapter in manus/chaps/, appendix in manus/backs/, or front matter (${zero_key}); give it the key of the one file that includes it (conventions §5)."
        done <<< "${listings[i]}"
    done

    # 4. Includer matches (flushed per paragraph to keep O(N) performance).
    while IFS= read -r name; do
        if [[ -n "${name}" ]]; then
            includers+=("${name}")
        fi
    done <<< "$(readable_sources manus/chaps manus/backs manus/fronts manus/figs -mindepth 1 -maxdepth 1 \( -type f -o -type l \) -name '*.tex' ! -name '.*')"
    if (( ${#includers[@]} > 0 )); then
        while IFS= read -r name; do
            if [[ -n "${name}" ]]; then
                sources+=("${name}")
            fi
        done <<< "$(readable_sources manus -maxdepth 2 \( -type f -o -type l \) \( -name '*.tex' -o -name '*.sty' -o -name '*.cls' \))"
        if (( ${#sources[@]} > 0 )); then
            graphicspath_dir="$(LC_ALL=C awk "${TEX_AWK}"'
                function scan() {
                    if (buffer ~ /\\graphicspath[[:space:]]*\{[[:space:]]*(\{[^{}]*\}[[:space:]]*)*\{(\.\/)?figs\/srcs\/?\}/) found = 1
                    buffer = ""
                }
                found { exit }
                FNR == 1 { scan() }
                { line = tex_line($0) }
                line == " " { scan(); next }
                { buffer = buffer line }
                END { scan(); if (found) print "figs/srcs" }' "${sources[@]}" 2>/dev/null || true)"
        fi
        while IFS=$'\t' read -r includer kind target; do
            [[ -n "${includer}" ]] || continue
            target="${target#./}"
            case "${target}" in
                figs/*|tabs/*) ;;
                */*|'') continue ;;
                *)
                    [[ "${kind}" == g && -n "${graphicspath_dir}" ]] || continue
                    target="${graphicspath_dir}/${target}"
                    ;;
            esac
            base="${target##*/}"
            asset=''
            case "${target}" in
                figs/srcs/*/*) base="${target#figs/srcs/}"; base="${base%%/*}"; asset="manus/figs/srcs/${base}" ;;
            esac
            [[ "${base%%.*}" =~ ^([0-9]{1,2}|[a-z])_ ]] || continue
            key="${BASH_REMATCH[1]}"
            name="${includer##*/}"
            includer_stem=''
            case "${includer}" in
                manus/chaps/*) [[ "${name}" =~ ^([0-9]{1,2})_ ]] || continue; includer_key="${BASH_REMATCH[1]}" ;;
                manus/backs/*) [[ "${name}" =~ ^([a-z])_ ]] || continue; includer_key="${BASH_REMATCH[1]}" ;;
                manus/figs/*)
                    [[ "${name}" =~ ^([0-9]{1,2}|[a-z])_ ]] || continue
                    includer_key="${BASH_REMATCH[1]}"
                    if [[ "${target}" == figs/srcs/* ]]; then
                        includer_stem="${name%.tex}"
                    fi
                    ;;
                *) [[ "${readable[0]}" == true ]] || continue; includer_key="${zero_key}" ;;
            esac
            if [[ -n "${includer_stem}" ]]; then
                [[ "${base%%.*}" != "${includer_stem}" ]] || continue
            else
                [[ "${key}" != "${includer_key}" ]] || continue
            fi
            if [[ -z "${asset}" ]]; then
                asset="manus/${target}"
                if [[ "${kind}" == i && "${target}" != *.tex && -f "${asset}.tex" ]]; then
                    asset="${asset}.tex"
                elif [[ ! -f "${asset}" && "${kind}" == g ]]; then
                    matches=0
                    for candidate in "${asset}".{pdf,png,jpg,jpeg,eps,mps,svg}; do
                        if [[ -f "${candidate}" ]]; then
                            matches=$((matches + 1)); base="${candidate}"
                        fi
                    done
                    if (( matches == 1 )); then
                        asset="${base}"
                    fi
                fi
            fi
            case "${seen_includes}" in
                *$'\n'"${includer}"$'\t'"${asset}"$'\n'*) continue ;;
            esac
            seen_includes="${seen_includes}${includer}"$'\t'"${asset}"$'\n'
            base="${asset##*/}"
            if [[ -n "${includer_stem}" ]]; then
                base="${base#"${base%%.*}"}"
                warn "file name ${asset} does not share the key and slug of ${includer}, which includes it: expected ${includer_stem}${base}, since a figure's graphic and sources share the figure file's name (conventions §5)."
                continue
            fi
            warn "file name ${asset} does not carry the key of ${includer}, which includes it: expected key ${includer_key} (${includer_key}_${base#*_}), since an asset takes the key of the one file that includes it (conventions §5)."
        done <<< "$(LC_ALL=C awk "${TEX_AWK}"'
            function flush(    command, kind, target) {
                while (match(buffer, /\\(includegraphics[*]?([[:space:]]*\[([^]{}]|\{[^}]*\})*\])*|input)[[:space:]]*\{[^}]*\}/)) {
                    command = substr(buffer, RSTART, RLENGTH)
                    buffer = substr(buffer, RSTART + RLENGTH)
                    kind = (command ~ /^\\includegraphics/) ? "g" : "i"
                    match(command, /\{[^}]*\}$/)
                    target = substr(command, RSTART + 1, RLENGTH - 2)
                    gsub(/[[:space:]]+/, " ", target)
                    gsub(/^ | $/, "", target)
                    printf "%s\t%s\t%s\n", current_file, kind, target
                }
                buffer = ""
            }
            FNR == 1 {
                if (NR > 1) flush()
                current_file = FILENAME
            }
            {
                line = tex_line($0)
                if (line == " ") flush(); else buffer = buffer line
            }
            END { flush() }
        ' "${includers[@]}")"
    fi

    if (( WARNS == warns_before )); then
        log 'File names: manus/chaps, backs, figs, figs/srcs, and tabs follow the owner-key scheme and list in the same order everywhere (conventions §5).'
    fi
}

# Validate status tokens in one Markdown ledger table.
check_ledger_status_enum() {
    local file="$1" col="$2" regex="$3" allowed_desc="$4" bad
    [[ -f "${file}" && -r "${file}" ]] || return 0
    bad="$(STORY_COL="${col}" STORY_RE="${regex}" LC_ALL=C awk '
        function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
        BEGIN { want = ENVIRON["STORY_COL"]; pat = ENVIRON["STORY_RE"] }
        { sub(/\r$/, "") }
        /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; col = 0; next }
        in_fence { next }
        /^[[:space:]]*\|/ {
            line = $0
            gsub(/\\[|]/, "\001", line)
            sub(/^[[:space:]]*\|/, "", line)
            sub(/\|[[:space:]]*$/, "", line)
            n = split(line, c, "|")
            if (!header) {
                header = 1; col = 0
                for (i = 1; i <= n; i++) if (trim(c[i]) == want) col = i
                next
            }
            if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
            if (!col) next
            v = trim(c[col])
            if (v !~ pat) printf "%d\t%s\n", FNR, (v == "" ? "(empty)" : v)
            next
        }
        { header = 0; col = 0 }
    ' "${file}")"
    if [[ -n "${bad}" ]]; then
        while IFS=$'\t' read -r lineno val; do
            [[ -n "${lineno}" ]] || continue
            deposit_or_warn "${file}:${lineno}: invalid ${col} '${val}' (expected ${allowed_desc})."
        done <<< "${bad}"
    fi
}

usage() {
    printf '%s\n' \
        'Usage: bash execs/scpts/lint.sh [--main FILE.tex] [--outdir DIR] [--no-build] [--deposit]' \
        '' \
        'Checks the entry point selected by --main, STORY_MAIN, or manus/main.tex.' \
        'Pass --deposit to verify all deterministic Deposit Gates (conventions §6).'
}

while (( $# > 0 )); do
    case "$1" in
        --no-build) NO_BUILD=true ;;
        --deposit) DEPOSIT=true ;;
        --main)
            (( $# >= 2 )) || { printf '[STORY lint] ERROR: --main requires a .tex path.\n' >&2; exit 2; }
            CLI_MAIN="$2"; shift ;;
        --main=*)
            CLI_MAIN="${1#*=}"
            [[ -n "${CLI_MAIN}" ]] || { printf '[STORY lint] ERROR: --main requires a .tex path.\n' >&2; exit 2; }
            ;;
        --outdir)
            (( $# >= 2 )) || { printf '[STORY lint] ERROR: --outdir requires a directory.\n' >&2; exit 2; }
            CLI_OUTDIR="$2"; shift ;;
        --outdir=*)
            CLI_OUTDIR="${1#*=}"
            [[ -n "${CLI_OUTDIR}" ]] || { printf '[STORY lint] ERROR: --outdir requires a directory.\n' >&2; exit 2; }
            ;;
        -h|--help) usage; exit 0 ;;
        *) printf '[STORY lint] ERROR: unknown argument %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done

story_resolve_main_and_build "${ROOT_DIR}" "${CLI_MAIN}" "${CLI_OUTDIR}"
MAIN_TEX="${STORY_MAIN_TEX}"
MAIN_DIR="${STORY_MAIN_DIR}"
MAIN_BASE="${STORY_MAIN_BASE}"
BUILD_DIR="${STORY_BUILD_DIR}"

cd "${ROOT_DIR}"
[[ -f "${MAIN_TEX}" ]] || { printf '[STORY lint] ERROR: entry point not found: %s\n' "${MAIN_TEX}" >&2; exit 2; }

LOG_FILE="${BUILD_DIR}/${MAIN_BASE}.log"
BLG_FILE="${BUILD_DIR}/${MAIN_BASE}.blg"
PDF_FILE="${BUILD_DIR}/${MAIN_BASE}.pdf"
FAILED_FILE="${BUILD_DIR}/${MAIN_BASE}.failed"
log "Entry point: ${MAIN_TEX}."

MAIN_READ=true
if [[ ! -r "${MAIN_TEX}" ]]; then
    hard "the entry point ${MAIN_TEX#"${ROOT_DIR}"/} cannot be read, so none of its text was checked, its class option, chapter inputs, and \\todo markers included."
    MAIN_READ=false
fi

check_file_names

BUILD_USABLE=true
if [[ "${NO_BUILD}" == false ]]; then
    RUN_ARGS=(--main "${MAIN_TEX}")
    [[ -z "${CLI_OUTDIR}" ]] || RUN_ARGS+=(--outdir "${BUILD_DIR}")
    if ! bash execs/run.sh "${RUN_ARGS[@]}"; then
        hard "the build failed (see ${LOG_FILE}); log and page checks were skipped."
        BUILD_USABLE=false
    fi
elif [[ -f "${FAILED_FILE}" ]]; then
    hard "the last build failed (see ${LOG_FILE} and ${BLG_FILE}); rebuild with bash execs/run.sh."
    BUILD_USABLE=false
elif [[ ! -f "${LOG_FILE}" || ! -f "${PDF_FILE}" ]]; then
    hard "--no-build requested but ${LOG_FILE} or ${PDF_FILE} is absent."
    BUILD_USABLE=false
elif [[ ! -r "${LOG_FILE}" ]]; then
    hard "--no-build requested but ${LOG_FILE} cannot be read."
    BUILD_USABLE=false
elif LC_ALL=C grep -q '^!' "${LOG_FILE}"; then
    hard "the last build stopped on a LaTeX error (see ${LOG_FILE}); rebuild with bash execs/run.sh."
    BUILD_USABLE=false
fi

story_collect_inputs "${MAIN_TEX}" "${BUILD_DIR}/${MAIN_BASE}.fls"
RETIRED_FILES="$(story_retired_files "${ROOT_DIR}")"

if [[ "${BUILD_USABLE}" == true ]]; then
    story_build_freshness "${PDF_FILE}"
    case "${STORY_BUILD_STATE}" in
        unknown) hard "${STORY_BUILD_REASON}; dependency and page checks cannot be trusted."; BUILD_USABLE=false ;;
        stale) deposit_or_warn "${STORY_BUILD_REASON}; rebuild before trusting its page and reference checks." ;;
    esac
fi

if [[ "${BUILD_USABLE}" == true && -f "${LOG_FILE}" ]]; then
    if LC_ALL=C grep -Eqi 'undefined citations|Citation .* undefined|There were undefined references|Reference .* undefined' "${LOG_FILE}"; then
        hard 'undefined citation or cross-reference reported by LaTeX.'
    fi
    if LC_ALL=C grep -Eq 'There were multiply-defined labels|Label .* multiply defined' "${LOG_FILE}"; then
        deposit_or_warn 'LaTeX log reports multiply-defined label(s); deduplicate duplicate \label keys.'
    fi
    if LC_ALL=C grep -qF 'Label(s) may have changed. Rerun to get cross-references right.' "${LOG_FILE}"; then
        deposit_or_warn 'LaTeX log reports "Label(s) may have changed"; rebuild with bash execs/run.sh to stabilize cross-references.'
    fi
    OVERFULL="$(LC_ALL=C grep -Ec 'Overfull \\hbox' "${LOG_FILE}" || true)"
    (( OVERFULL == 0 )) || warn "${OVERFULL} overfull hbox warning(s)."
    MISSING_CHARS="$(LC_ALL=C grep -c 'Missing character: There is no' "${LOG_FILE}" || true)"
    (( MISSING_CHARS == 0 )) || deposit_or_warn "the build log reports ${MISSING_CHARS} missing character(s): text in a script the fonts cannot typeset, such as Chinese without the cjk class option."
fi

if [[ "${BUILD_USABLE}" == true && -f "${BLG_FILE}" && -r "${BLG_FILE}" ]]; then
    if LC_ALL=C grep -Eqi 'There (was|were) [0-9]+ error message|^ERROR -|ERRORS: [1-9]|I couldn'\''t open database|I couldn'\''t open style|Repeated entry' "${BLG_FILE}"; then
        hard "bibliography log ${BLG_FILE#"${ROOT_DIR}"/} reports error(s); inspect it."
    elif LC_ALL=C grep -Eqi 'I found no \\citation|I found no \\bibdata|did not contain any citations|No data sources defined' "${BLG_FILE}"; then
        deposit_or_warn "bibliography log ${BLG_FILE#"${ROOT_DIR}"/} reports no citations or empty bibliography."
    fi
fi

# Visible \todo markers across active and non-retired TeX files.
UNREAD_TEX=$'\n'
TODO_FILES=()
for path in ${STORY_TEX_PATHS[@]+"${STORY_TEX_PATHS[@]}"}; do
    [[ -n "${path}" ]] || continue
    if [[ -d "${path}" ]]; then
        if [[ ! ( -r "${path}" && -x "${path}" ) ]]; then
            hard "${path} cannot be read, so the \\todo markers in it were not counted."
        fi
    elif [[ -L "${path}" && ! -e "${path}" ]]; then
        hard "${path} is a broken symlink, so its \\todo markers could not be checked."
        UNREAD_TEX="${UNREAD_TEX}${path}"$'\n'
    elif [[ ! -f "${path}" ]]; then
        hard "${path} is missing, so its \\todo markers could not be checked."
        UNREAD_TEX="${UNREAD_TEX}${path}"$'\n'
    elif [[ ! -r "${path}" ]]; then
        path_abs="${path}"
        [[ "${path_abs}" == /* ]] || path_abs="${ROOT_DIR}/${path_abs}"
        if [[ "${path_abs}" != "${MAIN_TEX}" ]]; then
            hard "${path} cannot be read, so none of its text was checked, its \\todo markers included."
        fi
        UNREAD_TEX="${UNREAD_TEX}${path}"$'\n'
    elif has_nul "${path}"; then
        hard "${path} holds NUL bytes, as UTF-16 and UTF-32 text does, so none of its text was checked, its \\todo markers included; save it as UTF-8."
        UNREAD_TEX="${UNREAD_TEX}${path}"$'\n'
    else
        TODO_FILES+=("${path}")
    fi
done
# Broken symlinks under manus/ cannot be read for \todo markers; fail loudly
# in every mode rather than dropping them silently.
for bsym in ${STORY_BROKEN_SYMLINKS[@]+"${STORY_BROKEN_SYMLINKS[@]}"}; do
    [[ -n "${bsym}" ]] || continue
    case "${UNREAD_TEX}" in
        *$'\n'"${bsym}"$'\n'*) continue ;;
    esac
    hard "${bsym} is a broken symlink, so its \\todo markers could not be checked."
    UNREAD_TEX="${UNREAD_TEX}${bsym}"$'\n'
done

TODO_COUNT=0
if (( ${#TODO_FILES[@]} > 0 )); then
    TODO_RC=0
    TODO_COUNT="$(LC_ALL=C awk "${TEX_AWK}${TODO_AWK}" "${TODO_FILES[@]}" 2>/dev/null)" || TODO_RC=$?
    if (( TODO_RC != 0 )) || [[ ! "${TODO_COUNT}" =~ ^[0-9]+$ ]]; then
        hard "the \\todo count stopped early (awk exit ${TODO_RC}), so visible \\todo markers may remain in manuscript sources."
        TODO_COUNT=0
    fi
fi
if (( TODO_COUNT > 0 )); then
    hard "${TODO_COUNT} visible \\todo marker(s) remain in manuscript sources."
fi

# Extract class name & options once so profile, language, and Gate 7 checks reuse them.
CLASS_NAME=''
CLASS_OPTIONS=''
if [[ "${MAIN_READ}" == true ]]; then
    CLASS_INFO="$(LC_ALL=C awk "${TEX_AWK}"'
        { line = strip_comment($0) }
        !joining && (start = index(line, "\\documentclass")) { joining = 1; line = substr(line, start) }
        joining {
            text = text " " line
            if (match(text, /\\documentclass[[:space:]]*(\[[^]]*\])?[[:space:]]*\{[^}]*\}/)) {
                text = substr(text, RSTART, RLENGTH)
                options = ""
                if (match(text, /\[[^]]*\]/)) options = substr(text, RSTART + 1, RLENGTH - 2)
                match(text, /\{[^}]*\}$/)
                name = substr(text, RSTART + 1, RLENGTH - 2)
                gsub(/[[:space:]]/, "", name)
                printf "%s\t%s\n", name, options
                exit
            }
            if (++joined > 40) exit
        }
    ' "${MAIN_TEX}" || true)"
    CLASS_NAME="${CLASS_INFO%%$'\t'*}"
    CLASS_OPTIONS="${CLASS_INFO#*$'\t'}"
fi

MAIN_INPUTS=''
if [[ "${MAIN_READ}" == true ]]; then
    MAIN_INPUTS="$(extract_main_inputs "${MAIN_TEX}")"
fi

# Read degree/profile.tex metadata before prose review so DISSERTATION_LANG is known.
DEGREE_LEVEL=""
DISSERTATION_LANG=""
PROFILE_LC="${LC_ALL-}"
PROFILE_READ=false
if [[ -s degree/profile.tex && ! -r degree/profile.tex ]]; then
    hard 'degree/profile.tex cannot be read, so its degree level, language, and title-page fields went unchecked.'
elif [[ -s degree/profile.tex ]]; then
    PROFILE_READ=true
    if ! utf8_valid degree/profile.tex; then
        PROFILE_LC=C
        META_WARNED="${META_WARNED}degree/profile.tex"$'\n'
        deposit_or_warn 'degree/profile.tex is not valid UTF-8, so Chinese in another encoding in its degree field and title-page placeholders went unchecked; save it as UTF-8.'
    fi
    DEGREE_LEVEL="$(story_profile_value degree_level degree/profile.tex "${PROFILE_LC}")"
    DISSERTATION_LANG="$(story_profile_value dissertation_language degree/profile.tex "${PROFILE_LC}")"
fi

check_prose_patterns

case "${DEGREE_LEVEL}" in
    bachelor|master|doctoral)
        log "Degree level: ${DEGREE_LEVEL}."
        ;;
    "")
        if [[ "${PROFILE_READ}" == true ]]; then
            deposit_or_warn 'degree_level is unset in degree/profile.tex; confirm bachelor, master, or doctoral before level-specific review.'
        fi
        ;;
    *)
        hard "invalid degree_level '${DEGREE_LEVEL}' in degree/profile.tex; expected bachelor, master, or doctoral."
        ;;
esac

# Multi-line \degree{...} extraction (comments stripped, nested braces handled).
DEGREE_FIELD=''
if [[ "${PROFILE_READ}" == true ]]; then
    DEGREE_FIELD="$(LC_ALL="${PROFILE_LC}" awk "${TEX_AWK}"'
        function normalize_degree(s,    pre, mid, suf) {
            gsub(/\\\\/, " ", s)
            gsub(/\\[,:; ]|~/, " ", s)
            while (match(s, /[A-Za-z]\.[[:space:]]+[A-Za-z]+\./)) {
                pre = substr(s, 1, RSTART + 1)
                mid = substr(s, RSTART + 2, RLENGTH - 2)
                sub(/^[[:space:]]+/, "", mid)
                suf = substr(s, RSTART + RLENGTH)
                s = pre mid suf
            }
            return s
        }
        {
            line = strip_comment($0)
            if (!capturing) {
                if (match(line, /\\degree[[:space:]]*\{/)) {
                    capturing = 1
                    rest = substr(line, RSTART + RLENGTH)
                    depth = 1
                    out = ""
                    line = rest
                } else {
                    next
                }
            } else {
                out = out " "
            }
            for (i = 1; i <= length(line); i++) {
                ch = substr(line, i, 1)
                if (ch == "\\" && i < length(line)) { out = out substr(line, i, 2); i++; continue }
                if (ch == "{") { depth++; out = out ch }
                else if (ch == "}") {
                    depth--
                    if (depth == 0) {
                        print normalize_degree(out)
                        capturing = 0
                        out = ""
                        break
                    }
                    out = out ch
                } else {
                    out = out ch
                }
            }
        }
        END { if (capturing && out != "") print normalize_degree(out) }
    ' degree/profile.tex 2>/dev/null || true)"
fi
BACHELOR_RE='(^|[^[:alpha:].])(Bachelor|Baccalaureate|B\.?[[:space:]]*S\.?c\.?|B\.[[:space:]]*S\.?|B\.?[[:space:]]*Eng\.?|B\.?[[:space:]]*Tech\.?|B\.E\.|B\.A\.|B\.?[[:space:]]*Phil\.?|B\.B\.A\.|BBA|B\.F\.A\.|LL\.B\.)([^[:alpha:]]|$)|学士|本科'
MASTER_RE='(^|[^[:alpha:].])(Master|M\.?[[:space:]]*S\.?c\.?|M\.[[:space:]]*S\.?|M\.?[[:space:]]*Eng\.?|M\.?[[:space:]]*Tech\.?|M\.E\.|M\.A\.|M\.?[[:space:]]*Phil\.?|M\.B\.A\.|MBA|M\.F\.A\.|M\.Ed\.|LL\.M\.)([^[:alpha:]]|$)|硕士'
DOCTORAL_RE='(^|[^[:alpha:].])(Doctor(al)?|Ph\.?[[:space:]]*D\.?|D\.?[[:space:]]*Phil\.?|Ed\.?[[:space:]]*D\.?|D\.B\.A\.|DBA|D\.?[[:space:]]*S\.?c\.?|Sc\.?[[:space:]]*D\.?|D\.?[[:space:]]*Eng\.?|J\.D\.)([^[:alpha:]]|$)|博士'
if [[ -n "${DEGREE_FIELD}" ]]; then
    case "${DEGREE_LEVEL}" in
        bachelor)
            if LC_ALL="${PROFILE_LC}" grep -Eqi -- "${MASTER_RE}" <<< "${DEGREE_FIELD}"; then
                hard 'bachelor degree_level conflicts with master wording in the degree field.'
            fi
            if LC_ALL="${PROFILE_LC}" grep -Eqi -- "${DOCTORAL_RE}" <<< "${DEGREE_FIELD}"; then
                hard 'bachelor degree_level conflicts with doctoral wording in the degree field.'
            fi
            ;;
        master)
            if LC_ALL="${PROFILE_LC}" grep -Eqi -- "${BACHELOR_RE}" <<< "${DEGREE_FIELD}"; then
                hard 'master degree_level conflicts with bachelor wording in the degree field.'
            fi
            if LC_ALL="${PROFILE_LC}" grep -Eqi -- "${DOCTORAL_RE}" <<< "${DEGREE_FIELD}"; then
                hard 'master degree_level conflicts with doctoral wording in the degree field.'
            fi
            ;;
        doctoral)
            if LC_ALL="${PROFILE_LC}" grep -Eqi -- "${BACHELOR_RE}" <<< "${DEGREE_FIELD}"; then
                hard 'doctoral degree_level conflicts with bachelor wording in the degree field.'
            fi
            if LC_ALL="${PROFILE_LC}" grep -Eqi -- "${MASTER_RE}" <<< "${DEGREE_FIELD}"; then
                hard 'doctoral degree_level conflicts with master wording in the degree field.'
            fi
            ;;
    esac
fi

if [[ "${PROFILE_READ}" == true ]]; then
    PLACEHOLDERS="$(LC_ALL="${PROFILE_LC}" awk "${TEX_AWK}"'
        BEGIN { n = split("Untitled Thesis|未命名学位论文|Author Name|作者姓名|University Name|学校名称|Department or Program|院系或培养单位|Submission Statement|提交说明|Degree Name|学位名称|Advisor Name|导师姓名|Graduation Date|完成日期", p, "|") }
        { line = strip_comment($0); if (line ~ /^[[:space:]]*$/) next }
        { for (i = 1; i <= n; i++) if (index(line, p[i])) seen[i] = 1 }
        END { for (i = 1; i <= n; i++) if (i in seen) printf "%s%s", (c++ ? ", " : ""), p[i] }
    ' degree/profile.tex)"
    if [[ -n "${PLACEHOLDERS}" ]]; then
        deposit_or_warn "title-page placeholders remain in degree/profile.tex: ${PLACEHOLDERS}."
    fi

    # Check active (uncommented) title-page macros so commented-out or dropped
    # macros do not silently print story.cls placeholders.
    ACTIVE_MACROS="$(LC_ALL="${PROFILE_LC}" awk "${TEX_AWK}"'
        {
            line = strip_comment($0)
            while (match(line, /\\(university|department|degree|advisor|graduationdate|submissionstatement|copyrightyear)[[:space:]]*\{/)) {
                m = substr(line, RSTART, RLENGTH)
                sub(/[[:space:]]*\{$/, "", m)
                seen[m] = 1
                line = substr(line, RSTART + RLENGTH)
            }
        }
        END { for (m in seen) print m }
    ' degree/profile.tex)"

    has_active_macro() {
        case $'\n'"${ACTIVE_MACROS}"$'\n' in
            *$'\n'"$1"$'\n'*) return 0 ;;
            *) return 1 ;;
        esac
    }

    if ! has_active_macro '\submissionstatement'; then
        deposit_or_warn 'title-page placeholder: degree/profile.tex sets no \submissionstatement, so the title page prints the class placeholder.'
    fi
    for macro in '\university' '\department' '\degree' '\advisor' '\graduationdate'; do
        if ! has_active_macro "${macro}"; then
            if [[ "${CLASS_NAME##*/}" == story || "${DEPOSIT}" == true ]] || \
               LC_ALL="${PROFILE_LC}" grep -Eq "^[[:space:]]*%[[:space:]]*\\${macro}[[:space:]]*\{" degree/profile.tex; then
                deposit_or_warn "title-page placeholder: degree/profile.tex sets no ${macro}, so the title page prints the class placeholder."
            fi
        fi
    done

    case "${DISSERTATION_LANG}" in
        en|zh)
            ZH_OPTION='(^|[^a-z])(zh|chinese)([^a-z]|$)'
            if [[ -z "${CLASS_NAME}" ]]; then
                log "${MAIN_TEX#"${ROOT_DIR}"/} has no \\documentclass lint can read; its language option is not checked."
            elif [[ "${CLASS_NAME##*/}" != story ]]; then
                log "${MAIN_TEX#"${ROOT_DIR}"/} loads the class ${CLASS_NAME}, not STORY's; its language option is not checked."
            elif [[ "${DISSERTATION_LANG}" == zh && ! "${CLASS_OPTIONS}" =~ ${ZH_OPTION} ]]; then
                deposit_or_warn "dissertation_language is zh but ${MAIN_TEX#"${ROOT_DIR}"/} does not load the class with the zh option."
            elif [[ "${DISSERTATION_LANG}" == en && "${CLASS_OPTIONS}" =~ ${ZH_OPTION} ]]; then
                deposit_or_warn "dissertation_language is en but ${MAIN_TEX#"${ROOT_DIR}"/} loads the class with the zh option."
            fi
            ;;
        "")
            deposit_or_warn 'dissertation_language is unset in degree/profile.tex; confirm en or zh.'
            ;;
        *)
            hard "invalid dissertation_language '${DISSERTATION_LANG}' in degree/profile.tex; expected en or zh."
            ;;
    esac
fi

if [[ ! -s degree/profile.tex ]]; then
    deposit_or_warn 'degree/profile.tex is absent or empty.'
fi

if [[ -f degree/requirements.md && ! -r degree/requirements.md ]]; then
    deposit_or_warn 'degree/requirements.md cannot be read, so its unresolved rows went uncounted.'
elif [[ -f degree/requirements.md ]]; then
    meta_lc degree/requirements.md
    OPEN_ROWS="$(LC_ALL="${META_LC}" grep -cE '^[[:space:]]*- \[ \]' degree/requirements.md || true)"
    if (( ${OPEN_ROWS:-0} > 0 )); then
        deposit_or_warn "${OPEN_ROWS} unresolved row(s) in degree/requirements.md; a deposit needs every row resolved."
    fi
elif [[ "${DEPOSIT}" == true ]]; then
    hard 'degree/requirements.md is absent (Deposit Gate 2 requires every row checked).'
fi

# Chapter wiring (including .fls \subfile/\import), retired exemption, and numeric order.
if [[ "${MAIN_DIR}" == "${ROOT_DIR}/manus" && "${MAIN_READ}" == true ]]; then
    is_retired_path() {
        [[ -n "${RETIRED_FILES}" ]] || return 1
        case $'\n'"${RETIRED_FILES}"$'\n' in
            *$'\n'"$1"$'\n'*) return 0 ;;
            *) return 1 ;;
        esac
    }
    is_recorded_tex() {
        local want="$1" f
        for f in ${STORY_RECORDED_TEX_FILES[@]+"${STORY_RECORDED_TEX_FILES[@]}"}; do
            [[ "${f}" == "${want}" ]] && return 0
        done
        return 1
    }

    for chapter in manus/chaps/*.tex; do
        [[ -f "${chapter}" ]] || continue
        base="$(basename -- "${chapter}" .tex)"
        wired=false
        case $'\n'"${MAIN_INPUTS}"$'\n' in
            *$'\n'"chaps/${base}"$'\n'*|*$'\n'"chaps/${base}.tex"$'\n'*) wired=true ;;
        esac
        if [[ "${wired}" == false && "${STORY_INPUTS_OK}" == true ]] && is_recorded_tex "${chapter}"; then
            wired=true
        fi
        if [[ "${wired}" == false ]]; then
            if ! is_retired_path "${chapter}"; then
                deposit_or_warn "${MAIN_TEX#"${ROOT_DIR}"/} does not \\input ${chapter}; the built PDF omits it."
            fi
        elif is_retired_path "${chapter}"; then
            deposit_or_warn "${MAIN_TEX#"${ROOT_DIR}"/} still inputs retired chapter ${chapter}; remove its \\input or un-retire its outline row."
        fi
    done

    # Verify chapter \input numeric order matches chapter keys.
    prev_num=-1
    prev_chap=''
    while IFS= read -r inp; do
        [[ -n "${inp}" ]] || continue
        case "${inp}" in
            chaps/*)
                cbase="${inp#chaps/}"
                cbase="${cbase%.tex}"
                if [[ "${cbase}" =~ ^([0-9]{1,2})_ ]]; then
                    cur_num=$(( 10#${BASH_REMATCH[1]} ))
                    if (( prev_num >= 0 && cur_num < prev_num )); then
                        deposit_or_warn "chapter \\input order in ${MAIN_TEX#"${ROOT_DIR}"/} is out of numeric order (${prev_chap} before ${inp}); keep chapter \\input lines in outline order (conventions §5)."
                    fi
                    prev_num="${cur_num}"
                    prev_chap="${inp}"
                fi
                ;;
        esac
    done <<< "${MAIN_INPUTS}"
fi

# Milestone schema validation and active milestone page-limit resolution (no
# legacy active_milestone fallback).
max_pages_of() {
    local bom
    bom="$(printf '\357\273\277')"
    STORY_BOM="${bom}" LC_ALL="$2" awk '
        BEGIN { bom = ENVIRON["STORY_BOM"]; blen = length(bom); found = 0; last = "" }
        {
            line = $0
            sub(/\r$/, "", line)
            if (NR == 1 && blen > 0 && index(line, bom) == 1) line = substr(line, blen + 1)
            sub(/^[[:space:]]*%?[[:space:]]*/, "", line)
            if (line !~ /^max_pages:/) next
            sub(/^max_pages:[[:space:]]*/, "", line)
            sub(/[[:space:]]*[#%].*$/, "", line)
            gsub(/["\047[:space:]]/, "", line)
            last = line; found = 1
        }
        END { if (found) print last }
    ' "$1"
}

limit=''
limit_source=''
take_limit() {
    local raw lc="${PROFILE_LC}"
    [[ -r "$1" ]] || return 1
    if [[ "$1" != degree/profile.tex ]]; then
        meta_lc "$1"
        lc="${META_LC}"
    fi
    raw="$(max_pages_of "$1" "${lc}")"
    [[ -n "${raw}" ]] || return 1
    if [[ "${raw}" =~ ^[1-9][0-9]*$ ]]; then
        limit="${raw}"
        limit_source="$1"
        return 0
    fi
    deposit_or_warn "max_pages '${raw}' in $1 is not a positive integer; the page-limit check ignores it."
    return 1
}

active=''
active_count=0
for yml in miles/*/milestone.yml; do
    [[ -f "${yml}" ]] || continue
    slug="$(basename -- "$(dirname -- "${yml}")")"
    if [[ ! "${slug}" =~ ^[a-z0-9][a-z0-9._-]*$ ]]; then
        deposit_or_warn "milestone directory miles/${slug} has an invalid slug (expected ^[a-z0-9][a-z0-9._-]*$)."
    fi
    if [[ ! -r "${yml}" ]]; then
        deposit_or_warn "${yml} cannot be read, so whether it is active, and its page limit, went unchecked."
        continue
    fi
    meta_lc "${yml}"
    m_kind="$(story_yml_value "${yml}" kind "${META_LC}")"
    m_status="$(story_yml_value "${yml}" status "${META_LC}")"
    m_official="$(story_yml_value "${yml}" official_name "${META_LC}")"
    m_due="$(story_yml_value "${yml}" due "${META_LC}")"
    m_blocked_by="$(story_yml_value "${yml}" blocked_by "${META_LC}")"
    m_parent="$(story_yml_value "${yml}" parent "${META_LC}")"
    m_confirmed_on="$(story_yml_value "${yml}" confirmed_on "${META_LC}")"
    m_talk_min="$(story_yml_value "${yml}" talk_minutes "${META_LC}")"
    m_qa_min="$(story_yml_value "${yml}" qa_minutes "${META_LC}")"

    case "${m_kind}" in
        proposal|review|midterm-review|annual-review|pre-defense|external-examination|defense|correction|deposit|supervision|other) ;;
        "") deposit_or_warn "${yml}: required field 'kind' is missing." ;;
        *)  deposit_or_warn "${yml}: invalid kind '${m_kind}'." ;;
    esac
    if [[ "${m_kind}" == other && -z "${m_official}" ]]; then
        deposit_or_warn "${yml}: kind is 'other' but official_name is empty."
    fi
    case "${m_status}" in
        planned|active|blocked|completed|cancelled) ;;
        "") deposit_or_warn "${yml}: required field 'status' is missing." ;;
        *)  deposit_or_warn "${yml}: invalid status '${m_status}'." ;;
    esac
    if [[ "${m_kind}" == supervision && "${m_status}" == completed ]]; then
        deposit_or_warn "${yml}: a supervision record never completes."
    fi
    if [[ "${m_status}" == blocked && -z "${m_blocked_by}" ]]; then
        deposit_or_warn "${yml}: status is 'blocked' but blocked_by is empty."
    fi
    if [[ "${m_status}" == completed ]]; then
        has_rec=false
        for rec in "miles/${slug}"/RECORD_*.md; do
            [[ -f "${rec}" ]] && { has_rec=true; break; }
        done
        [[ "${has_rec}" == true ]] || deposit_or_warn "${yml}: status is 'completed' but no miles/${slug}/RECORD_<date>.md exists."
    fi
    if [[ -n "${m_due}" && ! "${m_due}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        deposit_or_warn "${yml}: due '${m_due}' is not YYYY-MM-DD."
    fi
    if [[ -n "${m_confirmed_on}" && ! "${m_confirmed_on}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        deposit_or_warn "${yml}: confirmed_on '${m_confirmed_on}' is not YYYY-MM-DD."
    fi
    if [[ -n "${m_parent}" && ! -f "miles/${m_parent}/milestone.yml" ]]; then
        deposit_or_warn "${yml}: parent '${m_parent}' does not name an existing miles/${m_parent}/milestone.yml."
    fi
    if [[ -n "${m_talk_min}" && ! "${m_talk_min}" =~ ^[1-9][0-9]*$ ]]; then
        deposit_or_warn "${yml}: talk_minutes '${m_talk_min}' is not a positive integer."
    fi
    if [[ -n "${m_qa_min}" && ! "${m_qa_min}" =~ ^[1-9][0-9]*$ ]]; then
        deposit_or_warn "${yml}: qa_minutes '${m_qa_min}' is not a positive integer."
    fi

    if [[ "${m_status}" == active && "${m_kind}" != supervision ]]; then
        active_count=$((active_count + 1))
        active="${slug}"
    fi
done
if (( active_count > 1 )); then
    deposit_or_warn "${active_count} milestones have status: active; exactly one may be active, so none of their page limits is applied."
    active=''
fi
if [[ -n "${active}" && -f "miles/${active}/milestone.yml" ]]; then
    take_limit "miles/${active}/milestone.yml" || true
fi
if [[ -z "${limit}" && "${PROFILE_READ}" == true ]]; then
    take_limit degree/profile.tex || true
fi
if [[ "${BUILD_USABLE}" == true && -n "${limit}" && -f "${PDF_FILE}" ]]; then
    pages=''
    if command -v pdfinfo >/dev/null 2>&1; then
        pages="$(LC_ALL=C pdfinfo "${PDF_FILE}" 2>/dev/null | LC_ALL=C awk '/^Pages:/ {print $2}' || true)"
    fi
    if [[ ! "${pages}" =~ ^[0-9]+$ && -f "${LOG_FILE}" ]]; then
        pages="$(LC_ALL=C awk '
            /^Output written on / { text = ""; joining = 1; joined = 0 }
            joining {
                text = text $0
                if (match(text, /\([0-9]+ pages?[,)]/)) {
                    count = substr(text, RSTART + 1)
                    sub(/ .*/, "", count)
                    joining = 0
                } else if (++joined > 3) {
                    joining = 0
                }
            }
            END { print count }
        ' "${LOG_FILE}" || true)"
    fi
    if [[ ! "${pages}" =~ ^[0-9]+$ ]]; then
        deposit_or_warn "page limit ${limit} (${limit_source}) not checked: the page count could not be read (install pdfinfo)."
    elif (( pages > limit )); then
        hard "${pages} pages exceeds the confirmed limit ${limit} (${limit_source}); it counts every PDF page, so a limit with exclusions belongs in degree/requirements.md instead."
    else
        log "Page limit: ${pages}/${limit} (${limit_source})."
    fi
fi

# Evidence integrity (mates/MANIFEST.md) and % src: mates/... registration checks.
MANIFEST_PAIRS=''
if [[ -f mates/MANIFEST.md && -r mates/MANIFEST.md ]]; then
    MANIFEST_PAIRS="$(LC_ALL=C awk '
        { sub(/\r$/, "") }
        /^## / {
            key = substr($0, 4)
            sub(/[[:space:]]+$/, "", key)
            next
        }
        /^- sha256:[[:space:]]*/ && key != "" {
            sha = $0
            sub(/^- sha256:[[:space:]]*/, "", sha)
            sub(/[[:space:]]+$/, "", sha)
            print key "\t" sha
        }
    ' mates/MANIFEST.md)"

    HAS_HASHER=false
    if command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1; then
        HAS_HASHER=true
    fi

    REG_KEYS=$'\n'
    while IFS=$'\t' read -r m_key m_sha; do
        [[ -n "${m_key}" ]] || continue
        REG_KEYS="${REG_KEYS}${m_key}"$'\n'
        if [[ ! -f "mates/${m_key}" ]]; then
            deposit_or_warn "evidence integrity: mates/${m_key} is missing (listed in mates/MANIFEST.md)."
        elif [[ "${HAS_HASHER}" == true ]]; then
            cur_sha="$(story_sha256 "mates/${m_key}" 2>/dev/null || true)"
            if [[ "${cur_sha}" != "${m_sha}" ]]; then
                deposit_or_warn "evidence integrity: mates/${m_key} is tampered (SHA-256 does not match mates/MANIFEST.md)."
            fi
        fi
    done <<< "${MANIFEST_PAIRS}"

    if [[ -d mates ]]; then
        while IFS= read -r mpath; do
            [[ -n "${mpath}" ]] || continue
            mrel="${mpath#mates/}"
            case "${REG_KEYS}" in
                *$'\n'"${mrel}"$'\n'*) ;;
                *) deposit_or_warn "evidence integrity: mates/${mrel} is unregistered (not listed in mates/MANIFEST.md)." ;;
            esac
        done < <(find mates -type f -not -name 'MANIFEST.md' -not -name '.*' -not -path '*/.*' 2>/dev/null | LC_ALL=C sort || true)
    fi
elif [[ -d mates ]]; then
    # Even without MANIFEST.md, flag stray unregistered evidence files under mates/.
    while IFS= read -r mpath; do
        [[ -n "${mpath}" ]] || continue
        deposit_or_warn "evidence integrity: ${mpath} is unregistered (mates/MANIFEST.md is absent)."
    done < <(find mates -type f -not -name 'MANIFEST.md' -not -name '.*' -not -path '*/.*' 2>/dev/null | LC_ALL=C sort || true)
fi

if (( ${#TODO_FILES[@]} > 0 )); then
    SRC_REFS="$(LC_ALL=C awk '
        { sub(/\r$/, "") }
        /^[[:space:]]*%[[:space:]]*src:/ {
            line = $0
            while (match(line, /mates\/[^[:space:],;#`|"'\''()]+/)) {
                ref = substr(line, RSTART, RLENGTH)
                sub(/[.:]+$/, "", ref)
                print FILENAME "\t" FNR "\t" ref
                line = substr(line, RSTART + RLENGTH)
            }
        }
    ' "${TODO_FILES[@]}" 2>/dev/null || true)"
    if [[ -n "${SRC_REFS}" ]]; then
        while IFS=$'\t' read -r sfile slino sref; do
            [[ -n "${sref}" ]] || continue
            skey="${sref#mates/}"
            case "${REG_KEYS:-}" in
                *$'\n'"${skey}"$'\n'*) ;;
                *) deposit_or_warn "${sfile}:${slino}: % src: references unregistered evidence ${sref}." ;;
            esac
        done <<< "${SRC_REFS}"
    fi
fi

# Ledger status-token enum checks (conventions §3).
check_ledger_status_enum notes/claims.md Status '^(proposed|drafted|verified|weakened|unsourced|retired)$' 'proposed|drafted|verified|weakened|unsourced|retired'
check_ledger_status_enum notes/contributions.md Status '^(proposed|confirmed|evidenced|weakened|retired)$' 'proposed|confirmed|evidenced|weakened|retired'
check_ledger_status_enum notes/publications.md Status '^(candidate|in-scope|cleared|excluded)$' 'candidate|in-scope|cleared|excluded'
check_ledger_status_enum notes/outline.md Status '^(planned|in-progress|ready|blocked|retired)$' 'planned|in-progress|ready|blocked|retired'
check_ledger_status_enum notes/refs/refs_index.md 'Verification status' '^(unverified|metadata-verified|content-verified|stale)$' 'unverified|metadata-verified|content-verified|stale'

# ---- Deposit Gates (--deposit) ----------------------------------------------
if [[ "${DEPOSIT}" == true ]]; then
    log 'Running deterministic Deposit Gates (--deposit)...'

    # notes/story.md status: finalized.
    if [[ ! -f notes/story.md || ! -r notes/story.md ]]; then
        hard 'Deposit Gate: notes/story.md is absent or unreadable.'
    else
        story_status="$(story_yml_value notes/story.md status C)"
        if [[ "${story_status}" != finalized ]]; then
            hard "Deposit Gate: notes/story.md status is '${story_status:-unset}' (required: finalized)."
        fi
    fi

    # notes/contributions.md: all non-retired rows evidenced.
    if [[ ! -f notes/contributions.md || ! -r notes/contributions.md ]]; then
        hard 'Deposit Gate: notes/contributions.md is absent or unreadable.'
    else
        contrib_check="$(LC_ALL=C awk '
            function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
            { sub(/\r$/, "") }
            /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
            in_fence { next }
            /^[[:space:]]*\|/ {
                line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
                n = split(line, c, "|")
                if (!header) {
                    header = 1; id_col = 0; st_col = 0
                    for (i = 1; i <= n; i++) { h = trim(c[i]); if (h == "ID") id_col = i; if (h == "Status") st_col = i }
                    next
                }
                if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                if (!st_col) next
                st = trim(c[st_col]); id = (id_col ? trim(c[id_col]) : "row " FNR)
                if (st != "retired") {
                    active++
                    if (st != "evidenced") printf "BAD\037%s\037%s\n", id, st
                }
                next
            }
            { header = 0 }
            END { if (active + 0 == 0) print "EMPTY" }
        ' notes/contributions.md)"
        while IFS=$'\037' read -r tag cid cst; do
            [[ -n "${tag}" ]] || continue
            if [[ "${tag}" == EMPTY ]]; then
                hard 'Deposit Gate: notes/contributions.md has no non-retired contribution rows.'
            else
                hard "Deposit Gate: contribution ${cid} has Status '${cst}' (required: evidenced)."
            fi
        done <<< "${contrib_check}"
    fi

    # notes/outline.md: not provisional and all non-retired rows ready.
    if [[ ! -f notes/outline.md || ! -r notes/outline.md ]]; then
        hard 'Deposit Gate: notes/outline.md is absent or unreadable.'
    else
        if [[ "$(story_yml_value notes/outline.md provisional C)" == true ]]; then
            hard 'Deposit Gate: notes/outline.md is still marked provisional: true.'
        fi
        outline_check="$(LC_ALL=C awk '
            function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
            { sub(/\r$/, "") }
            /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
            in_fence { next }
            /^[[:space:]]*\|/ {
                line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
                n = split(line, c, "|")
                if (!header) {
                    header = 1; f_col = 0; st_col = 0
                    for (i = 1; i <= n; i++) { h = trim(c[i]); if (h == "File") f_col = i; if (h == "Status") st_col = i }
                    next
                }
                if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                if (!st_col) next
                st = trim(c[st_col]); nm = (f_col ? trim(c[f_col]) : "row " FNR)
                if (st != "retired") {
                    active++
                    if (st != "ready") printf "BAD\037%s\037%s\n", nm, st
                }
                next
            }
            { header = 0 }
            END { if (active + 0 == 0) print "EMPTY" }
        ' notes/outline.md)"
        while IFS=$'\037' read -r tag oname ost; do
            [[ -n "${tag}" ]] || continue
            if [[ "${tag}" == EMPTY ]]; then
                hard 'Deposit Gate: notes/outline.md has no non-retired rows.'
            else
                hard "Deposit Gate: outline row '${oname}' has Status '${ost}' (required: ready)."
            fi
        done <<< "${outline_check}"
    fi

    # notes/claims.md: no drafted/unsourced/weakened/proposed, and verified
    # @<12hex> stamps match current mates/MANIFEST.md hashes.
    if [[ ! -f notes/claims.md || ! -r notes/claims.md ]]; then
        hard 'Deposit Gate: notes/claims.md is absent or unreadable.'
    else
        DEPO_TMP="$(mktemp -d)"
        printf '%s\n' "${MANIFEST_PAIRS}" > "${DEPO_TMP}/manifest.tsv"
        claims_check="$(STORY_MF="${DEPO_TMP}/manifest.tsv" LC_ALL=C awk '
            function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
            BEGIN {
                mf = ENVIRON["STORY_MF"]
                while ((getline line < mf) > 0) {
                    tab = index(line, "\t")
                    if (tab) mf_sha[substr(line, 1, tab - 1)] = substr(line, tab + 1)
                }
                close(mf)
            }
            { sub(/\r$/, "") }
            /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
            in_fence { next }
            /^[[:space:]]*\|/ {
                line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
                n = split(line, c, "|")
                if (!header) {
                    header = 1; id_col = 0; ev_col = 0; st_col = 0; nt_col = 0
                    for (i = 1; i <= n; i++) {
                        h = trim(c[i])
                        if (h == "ID") id_col = i
                        if (h == "Evidence") ev_col = i
                        if (h == "Status") st_col = i
                        if (h == "Notes") nt_col = i
                    }
                    next
                }
                if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                if (!st_col) next
                id = (id_col ? trim(c[id_col]) : "row " FNR)
                st = trim(c[st_col])
                ev = (ev_col ? c[ev_col] : "")
                nt = (nt_col ? c[nt_col] : "")
                if (st == "retired") next
                if (st != "verified") {
                    printf "STATUS\037%s\037%s\n", id, st
                    next
                }
                # Check that every mates/ evidence path cited on a verified row is registered in mates/MANIFEST.md.
                # Audit freshness is verified project-wide via audit_inputs.pl (inputs_sha256, Q16).
                delete ev_keys; n_ev = 0
                rest = ev
                while (match(rest, /mates\/[^[:space:],;#`|"'\''()]+/)) {
                    ref = substr(rest, RSTART + 6, RLENGTH - 6)
                    sub(/[.:]+$/, "", ref)
                    if (!(ref in ev_seen)) { ev_keys[++n_ev] = ref; ev_seen[ref] = 1 }
                    rest = substr(rest, RSTART + RLENGTH)
                }
                delete ev_seen
                for (j = 1; j <= n_ev; j++) {
                    k = ev_keys[j]
                    if (!(k in mf_sha)) {
                        printf "UNREG\037%s\037mates/%s not in mates/MANIFEST.md\n", id, k
                    }
                }
                next
            }
            { header = 0 }
        ' notes/claims.md)"
        rm -rf -- "${DEPO_TMP}"
        while IFS=$'\037' read -r ctag cid cmsg; do
            [[ -n "${ctag}" ]] || continue
            case "${ctag}" in
                STATUS) hard "Deposit Gate: claim ${cid} has Status '${cmsg}' (non-retired claims must be verified)." ;;
                UNREG)  hard "Deposit Gate: verified claim ${cid} cites ${cmsg}." ;;
            esac
        done <<< "${claims_check}"
    fi

    # Gate 6: notes/publications.md exists and every non-excluded row is cleared.
    if [[ ! -f notes/publications.md || ! -r notes/publications.md ]]; then
        hard 'Deposit Gate 6: notes/publications.md is absent or unreadable.'
    else
        pub_check="$(LC_ALL=C awk '
            function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
            { sub(/\r$/, "") }
            /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
            in_fence { next }
            /^[[:space:]]*\|/ {
                line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
                n = split(line, c, "|")
                if (!header) {
                    header = 1; id_col = 0; st_col = 0
                    for (i = 1; i <= n; i++) { h = trim(c[i]); if (h == "ID") id_col = i; if (h == "Status") st_col = i }
                    next
                }
                if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                if (!st_col) next
                st = trim(c[st_col]); id = (id_col ? trim(c[id_col]) : "row " FNR)
                if (st != "excluded" && st != "cleared") printf "%s\t%s\n", id, st
                next
            }
            { header = 0 }
        ' notes/publications.md)"
        while IFS=$'\t' read -r pid pst; do
            [[ -n "${pid}" ]] || continue
            hard "Deposit Gate 6: publication ${pid} has Status '${pst}' (non-excluded rows must be cleared)."
        done <<< "${pub_check}"
    fi

    # Gate 3: degree/committee.md all rows Confirmed: yes with non-empty Name.
    if [[ ! -f degree/committee.md || ! -r degree/committee.md ]]; then
        hard 'Deposit Gate 3: degree/committee.md is absent or unreadable.'
    else
        comm_check="$(LC_ALL=C awk '
            function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
            { sub(/\r$/, "") }
            /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
            in_fence { next }
            /^[[:space:]]*\|/ {
                line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
                n = split(line, c, "|")
                if (!header) {
                    header = 1; r_col = 0; n_col = 0; c_col = 0
                    for (i = 1; i <= n; i++) {
                        h = trim(c[i])
                        if (h == "Role") r_col = i
                        if (h == "Name") n_col = i
                        if (h == "Confirmed") c_col = i
                    }
                    next
                }
                if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                if (!c_col) next
                rows++
                role = (r_col ? trim(c[r_col]) : "row " FNR)
                nm = (n_col ? trim(c[n_col]) : "")
                cf = trim(c[c_col])
                if (cf != "yes" || nm == "") printf "BAD\037%s\037Confirmed=%s Name=%s\n", role, cf, (nm == "" ? "(empty)" : nm)
                next
            }
            { header = 0 }
            END { if (rows + 0 == 0) print "EMPTY" }
        ' degree/committee.md)"
        while IFS=$'\037' read -r ctag crole cinfo; do
            [[ -n "${ctag}" ]] || continue
            if [[ "${ctag}" == EMPTY ]]; then
                hard 'Deposit Gate 3: degree/committee.md has no committee rows.'
            else
                hard "Deposit Gate 3: committee row '${crole}' is unconfirmed (${cinfo})."
            fi
        done <<< "${comm_check}"
    fi

    # Gate 4: no unchecked boxes in blocking tasks/ (excluding tasks/prose.md).
    if [[ -d tasks ]]; then
        while IFS= read -r tfile; do
            [[ -n "${tfile}" ]] || continue
            [[ "${tfile}" != tasks/prose.md ]] || continue
            open_n="$(LC_ALL=C grep -cE '^[[:space:]]*- \[ \]' "${tfile}" || true)"
            if (( ${open_n:-0} > 0 )); then
                hard "Deposit Gate 4: ${open_n} unchecked box(es) remain in ${tfile}."
            fi
        done < <(find tasks -type f -name '*.md' 2>/dev/null | LC_ALL=C sort || true)
    fi

    # Gate 4 (response ledgers): no planned or needs-author rows in miles/*/response/ledger.md.
    for rledger in miles/*/response/ledger.md; do
        [[ -f "${rledger}" && -r "${rledger}" ]] || continue
        open_disp="$(LC_ALL=C awk '
            function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
            { sub(/\r$/, "") }
            /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
            in_fence { next }
            /^[[:space:]]*\|/ {
                line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
                n = split(line, c, "|")
                if (!header) {
                    header = 1; id_col = 0; d_col = 0
                    for (i = 1; i <= n; i++) { h = trim(c[i]); if (h == "ID") id_col = i; if (h == "Disposition") d_col = i }
                    next
                }
                if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
                if (!d_col) next
                d = trim(c[d_col]); id = (id_col ? trim(c[id_col]) : "row " FNR)
                if (d == "planned" || d == "needs-author") printf "%s\t%s\n", id, d
                next
            }
            { header = 0 }
        ' "${rledger}")"
        while IFS=$'\t' read -r rid rdisp; do
            [[ -n "${rid}" ]] || continue
            hard "Deposit Gate 4: ${rledger} point ${rid} is still '${rdisp}'."
        done <<< "${open_disp}"
    done

    # Gate 5: project-wide inputs_sha256 audit freshness via audit_inputs.pl
    # (wkdrs/reports/CLAIMS_*.md) and cite_check.pl (wkdrs/reports/CITES_*.md).
    clms_auditor="${ROOT_DIR}/.agents/skills/story-clms-auditor/scripts/audit_inputs.pl"
    if [[ ! -f "${clms_auditor}" ]]; then
        hard 'Deposit Gate 5: .agents/skills/story-clms-auditor/scripts/audit_inputs.pl is absent; run execs/update.sh to restore audit helpers.'
    else
        clms_rc=0
        clms_out="$(cd "${ROOT_DIR}" && perl "${clms_auditor}" check --has-current-all 2>&1)" || clms_rc=$?
        clms_msg="${clms_out%%$'\n'*}"
        if (( clms_rc == 2 )); then
            hard "Deposit Gate 5: claims audit inputs_sha256 is stale or lacks a current scope: all report (${clms_msg:-stale}); rerun story-clms-auditor full."
        elif (( clms_rc != 0 )); then
            hard "Deposit Gate 5: claims audit freshness is unknown (${clms_msg:-no report}); run story-clms-auditor full."
        fi
    fi

    cites_auditor="${ROOT_DIR}/.agents/skills/story-cite-auditor/scripts/cite_check.pl"
    if [[ ! -f "${cites_auditor}" ]]; then
        hard 'Deposit Gate 5: .agents/skills/story-cite-auditor/scripts/cite_check.pl is absent; run execs/update.sh to restore audit helpers.'
    else
        cites_rc=0
        cites_out="$(cd "${ROOT_DIR}" && perl "${cites_auditor}" check --has-current-all 2>&1)" || cites_rc=$?
        cites_msg="${cites_out%%$'\n'*}"
        if (( cites_rc == 2 )); then
            hard "Deposit Gate 5: citations audit inputs_sha256 is stale or lacks a current scope: all report (${cites_msg:-stale}); rerun story-cite-auditor full."
        elif (( cites_rc != 0 )); then
            hard "Deposit Gate 5: citations audit freshness is unknown (${cites_msg:-no report}); run story-cite-auditor full."
        fi
    fi

    # Gate 7: \copyrightyear{NNNN}, non-draft class option, no starter text or
    # empty wired front-/back-matter files.
    if [[ "${PROFILE_READ}" == true ]]; then
        if ! LC_ALL="${PROFILE_LC}" awk "${TEX_AWK}"'
            { line = strip_comment($0) }
            line ~ /\\copyrightyear[[:space:]]*\{[[:space:]]*[0-9]{4}[[:space:]]*\}/ { ok = 1; exit }
            END { exit !ok }
        ' degree/profile.tex; then
            hard 'Deposit Gate 7: degree/profile.tex must set \copyrightyear{NNNN} to a confirmed four-digit year (not \the\year).'
        fi
    fi
    if [[ "${MAIN_READ}" == true ]]; then
        clean_opts="${CLASS_OPTIONS//[[:space:]]/}"
        if [[ ",${clean_opts}," == *",draft,"* ]]; then
            hard "Deposit Gate 7: ${MAIN_TEX#"${ROOT_DIR}"/} loads the document class with the 'draft' option."
        fi
    fi

    # Collect wired front-matter and back-matter files.
    _collect_wired_fb() {
        local f inp
        if [[ "${STORY_INPUTS_OK}" == true ]]; then
            for f in ${STORY_RECORDED_TEX_FILES[@]+"${STORY_RECORDED_TEX_FILES[@]}"}; do
                case "${f}" in
                    manus/fronts/*.tex|manus/backs/*.tex) printf '%s\n' "${f}" ;;
                esac
            done
        elif [[ -n "${MAIN_INPUTS}" ]]; then
            while IFS= read -r inp; do
                case "${inp}" in
                    fronts/*|backs/*)
                        [[ "${inp}" == *.tex ]] || inp="${inp}.tex"
                        printf 'manus/%s\n' "${inp}"
                        ;;
                esac
            done <<< "${MAIN_INPUTS}"
        fi
    }
    wired_fb=()
    while IFS= read -r fb; do
        [[ -n "${fb}" && -f "${fb}" && -r "${fb}" ]] && wired_fb+=("${fb}")
    done < <(_collect_wired_fb | LC_ALL=C sort -u)

    for fb in ${wired_fb[@]+"${wired_fb[@]}"}; do
        meta_lc "${fb}"
        starter_hit="$(LC_ALL="${META_LC}" awk "${TEX_AWK}"'
            BEGIN {
                n = split("This placeholder stands in for the thesis abstract|Replace it only after those elements are supported|Keyword one; Keyword two; Keyword three|此占位文字用于标示摘要的位置|只有在相关内容得到章节草稿和论断记录表支持后|关键词一；关键词二；关键词三|Acknowledgements are intentionally left to the author.|致谢内容由作者本人撰写。|After confirming the institution'\''s requirements, insert the institution-approved declaration text here.|请在确认学校要求后，在此插入学校认可的声明文本。", p, "|")
            }
            {
                line = strip_comment($0)
                for (i = 1; i <= n; i++) if (index(line, p[i])) { print p[i]; exit }
            }
        ' "${fb}")"
        if [[ -n "${starter_hit}" ]]; then
            hard "Deposit Gate 7: ${fb} still contains starter placeholder text ('${starter_hit}')."
        fi
        has_body="$(LC_ALL="${META_LC}" awk "${TEX_AWK}"'
            {
                line = strip_comment($0)
                gsub(/\\(chapter|section|label|storykeywords)\*?([[:space:]]*\[[^]]*\])*[[:space:]]*\{[^}]*\}/, "", line)
                gsub(/\\(begin|end)[[:space:]]*\{[^}]*\}([[:space:]]*\[[^]]*\])*/, "", line)
                gsub(/[[:space:]]+/, "", line)
                if (line != "") { ok = 1; exit }
            }
            END { print (ok ? "yes" : "no") }
        ' "${fb}")"
        if [[ "${has_body}" != yes ]]; then
            hard "Deposit Gate 7: wired file ${fb} has no uncommented body text."
        fi
    done

    # PDF font embedding & metadata checks (when tools are installed).
    if [[ "${BUILD_USABLE}" == true && -f "${PDF_FILE}" ]]; then
        if command -v pdffonts >/dev/null 2>&1; then
            font_counts="$({ LC_ALL=C pdffonts "${PDF_FILE}" 2>/dev/null || true; } | LC_ALL=C awk '
                NR <= 2 { next }
                NF >= 5 {
                    # Columns: name type encoding emb sub uni object ID
                    # Locate emb/sub/uni (yes|no) triplet from the right so long or spaced font names stay safe.
                    emb_idx = 0
                    if (NF >= 5 && ($(NF - 4) == "yes" || $(NF - 4) == "no") && ($(NF - 3) == "yes" || $(NF - 3) == "no") && ($(NF - 2) == "yes" || $(NF - 2) == "no")) {
                        emb_idx = NF - 4
                    } else if (NF >= 4 && ($(NF - 3) == "yes" || $(NF - 3) == "no") && ($(NF - 2) == "yes" || $(NF - 2) == "no") && ($(NF - 1) == "yes" || $(NF - 1) == "no")) {
                        emb_idx = NF - 3
                    }
                    if (emb_idx > 0) {
                        if ($(emb_idx) == "no") unemb++
                        # Standard layout before emb: ... <type> <encoding> <emb>
                        # Detect "Type 3" (2 tokens) or "Type3" (1 token) right before encoding.
                        if ((emb_idx >= 4 && $(emb_idx - 3) == "Type" && $(emb_idx - 2) == "3") || (emb_idx >= 3 && $(emb_idx - 2) == "Type3")) {
                            type3++
                        }
                    } else {
                        emb = $(NF - 4)
                        if (emb == "no") unemb++
                    }
                }
                END { printf "%d %d\n", unemb + 0, type3 + 0 }
            ')"
            read -r unembedded type3_fonts <<< "${font_counts:-0 0}"
            if (( ${unembedded:-0} > 0 )); then
                warn "Deposit PDF check: ${unembedded} font(s) in ${PDF_FILE} are not embedded (inspect with pdffonts)."
            else
                log 'Deposit PDF check: all fonts embedded (pdffonts).'
            fi
            if (( ${type3_fonts:-0} > 0 )); then
                deposit_or_warn "Deposit Gate 1: ${type3_fonts} Type 3 font(s) detected in ${PDF_FILE} (inspect with pdffonts; replace Type 3/bitmap glyphs before deposit)."
            else
                log 'Deposit PDF check: no Type 3 fonts (pdffonts).'
            fi
        fi
        if command -v pdfinfo >/dev/null 2>&1; then
            pdf_meta="$(LC_ALL=C pdfinfo "${PDF_FILE}" 2>/dev/null || true)"
            pdf_title="$(printf '%s\n' "${pdf_meta}" | LC_ALL=C awk -F ': *' '/^Title:/ { print substr($0, index($0, ":") + 1); exit }' | LC_ALL=C sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
            pdf_author="$(printf '%s\n' "${pdf_meta}" | LC_ALL=C awk -F ': *' '/^Author:/ { print substr($0, index($0, ":") + 1); exit }' | LC_ALL=C sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
            if [[ -z "${pdf_title}" || -z "${pdf_author}" ]]; then
                warn "Deposit PDF check: PDF metadata is missing Title or Author (Title='${pdf_title}', Author='${pdf_author}')."
            else
                log "Deposit PDF check: PDF metadata Title='${pdf_title}', Author='${pdf_author}'."
            fi
        fi
    fi
fi

# One-sentence-per-line check: skip English sentence-splitter on Chinese theses.
if [[ "${DISSERTATION_LANG}" == zh ]]; then
    log 'Format check skipped: Chinese manuscript (break Chinese sentences one per line by hand; AGENTS.md §6).'
else
    FMT_RC=0
    bash execs/scpts/fmt.sh --check >/dev/null 2>&1 || FMT_RC=$?
    case "${FMT_RC}" in
        0) ;;
        1) warn 'manuscript is not in one-sentence-per-line format; run bash execs/scpts/fmt.sh.' ;;
        3) log 'Format check skipped: latexindent (or its config) is unavailable.' ;;
        *) warn "fmt.sh --check could not verify formatting (exit ${FMT_RC}); run bash execs/scpts/fmt.sh --check for details." ;;
    esac
fi

if command -v texcount >/dev/null 2>&1; then
    WORDS="$(cd "${MAIN_DIR}" && TEXINPUTS="${MAIN_DIR}/stys//:${ROOT_DIR}/manus/stys//:${TEXINPUTS:-}:" texcount -inc -sum -1 "$(basename -- "${MAIN_TEX}")" 2>/dev/null | tail -1 || true)"
    [[ "${WORDS}" =~ ^[0-9]+$ ]] && log "Approximate words: ${WORDS}."
fi

if (( HARD > 0 )); then
    log "Result: ${HARD} hard failure(s), ${WARNS} warning(s)."
    exit 1
fi
log "Result: pass with ${WARNS} warning(s)."
