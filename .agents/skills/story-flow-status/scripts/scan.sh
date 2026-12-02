#!/usr/bin/env bash
set -u

if [[ ! -d degree || ! -d notes || ! -d manus ]]; then
    printf 'Run this script from a STORY repository root.\n' >&2
    exit 2
fi

heading() { printf '\n## %s\n' "$1"; }
show_file() {
    local total
    printf '\n### %s\n' "$1"
    if [[ -f "$1" ]]; then
        LC_ALL=C sed -n '1,220p' "$1"
        total="$(LC_ALL=C wc -l < "$1" | tr -d '[:space:]')"
        # A silent cut would corrupt any count the reader takes from this scan.
        if (( total > 220 )); then
            printf '(truncated: 220 of %s lines shown — read %s directly before counting rows)\n' "${total}" "$1"
        fi
    else
        printf '(absent)\n'
    fi
}

# One line per Markdown table that has the named column, labeled by the heading
# above it, counting each value in first-seen order. Counts come from the whole
# file, so they stay right when show_file truncates it. A GFM-escaped \| stays
# inside its cell, so a pipe in free text never shifts the counted column.
column_counts() {
    local file="$1" column="$2"
    if [[ ! -f "${file}" ]]; then
        printf '%s: (absent)\n' "${file}"
        return 0
    fi
    LC_ALL=C awk -v want="${column}" -v file="${file}" '
        function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
        function flush(   i, where) {
            if (col) {
                where = file (label != "" ? " [" label "]" : "")
                if (rows) {
                    printf "%s %s:", where, want
                    for (i = 1; i <= nk; i++) printf " %s=%d", keys[i], count[keys[i]]
                    printf " (%d rows)\n", rows
                } else {
                    printf "%s %s: (no rows)\n", where, want
                }
                printed = 1
            }
            for (i = 1; i <= nk; i++) delete count[keys[i]]
            nk = 0; rows = 0; col = 0; header = 0
        }
        /^[[:space:]]*\|/ {
            line = $0
            gsub(/\\[|]/, "\001", line)
            n = split(line, c, "|")
            if (!header) {
                header = 1
                for (i = 2; i < n; i++) if (trim(c[i]) == want) col = i
                next
            }
            if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|[[:space:]]*$/) next
            if (!col) next
            v = trim(c[col])
            if (v == "") v = "(empty)"
            if (!(v in count)) keys[++nk] = v
            count[v]++
            rows++
            next
        }
        {
            if (header) flush()
            if ($0 ~ /^#+[[:space:]]/) { label = $0; sub(/^#+[[:space:]]+/, "", label) }
        }
        END {
            if (header) flush()
            if (!printed) printf "%s %s: (no table with this column)\n", file, want
        }
    ' "${file}"
}

# The value of a `key: value` line in a milestone.yml, quotes and comments dropped.
yml_value() {
    LC_ALL=C awk -v key="$2" '{
        line = $0
        sub(/\r$/, "", line)
        if (line !~ ("^" key ":")) next
        sub("^" key ":[[:space:]]*", "", line)
        sub(/[[:space:]]*#.*$/, "", line)
        gsub(/["\047]/, "", line)
        sub(/[[:space:]]+$/, "", line)
        print line
        exit
    }' "$1"
}

# The value of a `% key: value` comment field in degree/profile.tex.
profile_value() {
    [[ -f degree/profile.tex ]] || return 0
    LC_ALL=C sed -nE "s/^[[:space:]]*%[[:space:]]*$1:[[:space:]]*(.*[^[:space:]])?[[:space:]]*\$/\\1/p" degree/profile.tex | tail -1
}

printf '# STORY workflow scan\n'
printf 'date: %s\n' "$(date +%Y-%m-%d)"

heading 'Runtime'
if [[ -f .env ]]; then
    LC_ALL=C grep -sE '^[[:space:]]*(export[[:space:]]+)?(RESEARCH_HOME|STORY_MAIN|LATEX_ENGINE|STORY_REPOSITORY|STORY_HARNESSES|STORY_LANG|INVOLVE)=' .env || printf '(defaults)\n'
else
    printf '.env absent; defaults apply.\n'
fi

heading 'Degree'
degree_level="$(LC_ALL=C sed -nE 's/^[[:space:]]*%[[:space:]]*degree_level:[[:space:]]*([^[:space:]]+)[[:space:]]*$/\1/p' degree/profile.tex 2>/dev/null | tail -1)"
case "${degree_level}" in
    master|doctoral) printf 'degree-level: %s\n' "${degree_level}" ;;
    "") printf 'degree-level: unknown (set degree_level to master or doctoral in degree/profile.tex)\n' ;;
    *) printf 'degree-level: invalid (%s; expected master or doctoral)\n' "${degree_level}" ;;
esac
thesis_type="$(profile_value thesis_type)"
printf 'thesis-type: %s\n' "${thesis_type:-unknown (unconfirmed)}"
# Read the way degree_level is read here and in lint: the last one-word value.
dissertation_language="$(LC_ALL=C sed -nE 's/^[[:space:]]*%[[:space:]]*dissertation_language:[[:space:]]*([^[:space:]]+)[[:space:]]*$/\1/p' degree/profile.tex 2>/dev/null | tail -1)"
case "${dissertation_language}" in
    en|zh) printf 'dissertation-language: %s\n' "${dissertation_language}" ;;
    "") printf 'dissertation-language: unknown (unconfirmed)\n' ;;
    *) printf 'dissertation-language: invalid (%s; expected en or zh)\n' "${dissertation_language}" ;;
esac
if [[ -f degree/requirements.md ]]; then
    printf 'unresolved requirement rows: %s\n' "$(LC_ALL=C grep -cE '^[[:space:]]*- \[ \]' degree/requirements.md 2>/dev/null)"
fi
show_file degree/profile.tex
show_file degree/requirements.md
show_file degree/committee.md

heading 'Narrative and ledgers'
for file in notes/story.md notes/contributions.md notes/publications.md notes/outline.md notes/claims.md notes/notation.md notes/style.md notes/adopt.md; do
    show_file "${file}"
done
# Translated twins an earlier release wrote beside each note. They belong to the
# author now; no skill reads or updates them, so they drift from the notes.
legacy_twins="$(find notes -name '*.zh-CN.md' 2>/dev/null | sort)"
if [[ -n "${legacy_twins}" ]]; then
    printf '\n### Legacy translated twins (author-owned; no skill reads or updates them)\n%s\n' "${legacy_twins}"
fi

heading 'Status counts'
column_counts notes/claims.md Status
column_counts notes/contributions.md Status
column_counts notes/publications.md Status
column_counts notes/outline.md Status
column_counts notes/refs/refs_index.md 'Verification status'

heading 'Reference index'
if [[ -f manus/bibs/reference.bib ]]; then
    # Compare with the index rows below: an entry without a row is unverified.
    printf 'bibliography entries: %s (manus/bibs/reference.bib)\n' "$(LC_ALL=C awk '
        tolower($0) ~ /^[[:space:]]*@[a-z]+[[:space:]]*[{(]/ && tolower($0) !~ /^[[:space:]]*@(comment|string|preamble)/ { n++ }
        END { print n + 0 }' manus/bibs/reference.bib)"
else
    printf 'bibliography: manus/bibs/reference.bib absent\n'
fi
show_file notes/refs/refs_index.md

heading 'Evidence manifest'
if [[ -f mates/MANIFEST.md ]]; then
    LC_ALL=C grep -nE '^## |^- (source-type|source|source-commit|sha256|imported|covers|owner|created):' mates/MANIFEST.md || printf '(no entries)\n'
    # Fingerprint integrity against the manifest. Upstream staleness needs the
    # source and is checked by `bash execs/scpts/import.sh --diff`, not here.
    hasher=''
    if command -v shasum >/dev/null 2>&1; then
        hasher='shasum -a 256'
    elif command -v sha256sum >/dev/null 2>&1; then
        hasher='sha256sum'
    fi
    if [[ -z "${hasher}" ]]; then
        printf 'integrity: not checked (no shasum or sha256sum)\n'
    else
        ok=0; tampered=''; missing=''; registered=''
        while IFS=$'\t' read -r key want; do
            [[ -n "${key}" ]] || continue
            registered="${registered}${key}"$'\n'
            if [[ ! -f "mates/${key}" ]]; then
                missing="${missing}  missing    mates/${key}"$'\n'
            elif [[ "$(${hasher} "mates/${key}" | LC_ALL=C awk '{print $1}')" == "${want}" ]]; then
                ok=$((ok + 1))
            else
                tampered="${tampered}  tampered   mates/${key}"$'\n'
            fi
        done < <(LC_ALL=C awk '{ sub(/\r$/, "") } /^## / { key = substr($0, 4) } /^- sha256: / && key != "" { print key "\t" substr($0, 11) }' mates/MANIFEST.md)
        unregistered=''
        while IFS= read -r path; do
            rel="${path#mates/}"
            LC_ALL=C grep -qxF -- "${rel}" <<< "${registered}" || unregistered="${unregistered}  unregistered mates/${rel}"$'\n'
        done < <(find mates -type f -not -name 'MANIFEST.md' -not -name '.*' 2>/dev/null | LC_ALL=C sort)
        printf 'integrity: ok=%s tampered=%s missing=%s unregistered=%s\n' "${ok}" \
            "$(printf '%s' "${tampered}" | grep -c . | tr -d '[:space:]')" \
            "$(printf '%s' "${missing}" | grep -c . | tr -d '[:space:]')" \
            "$(printf '%s' "${unregistered}" | grep -c . | tr -d '[:space:]')"
        printf '%s%s%s' "${tampered}" "${missing}" "${unregistered}"
    fi
else
    printf '(absent)\n'
fi

heading 'Manuscript files'
find manus/fronts manus/chaps manus/backs manus/figs manus/tabs manus/bibs \
    -type f -not -name '.*' 2>/dev/null | sort || true

heading 'Milestones'
# The active milestone is the one milestone.yml with status: active, the
# standing supervision record aside; a thesis from an earlier release may still
# name it as active_milestone in notes/story.md.
active=''
active_count=0
for yml in miles/*/milestone.yml; do
    [[ -f "${yml}" ]] || continue
    slug="$(basename -- "$(dirname -- "${yml}")")"
    kind="$(yml_value "${yml}" kind)"
    status="$(yml_value "${yml}" status)"
    printf '%s: kind=%s status=%s due=%s\n' "${slug}" "${kind:-?}" "${status:-?}" "$(yml_value "${yml}" due)"
    if [[ "${status}" == active && "${kind}" != supervision ]]; then
        active_count=$((active_count + 1))
        active="${active:+${active}, }${slug}"
    fi
done
legacy_active="$(LC_ALL=C awk '/^active_milestone:/ { sub(/^active_milestone:[[:space:]]*/, ""); sub(/[[:space:]]*#.*$/, ""); gsub(/["\047[:space:]]/, ""); print; exit }' notes/story.md 2>/dev/null)"
case "${active_count}" in
    0) printf 'active milestone: none%s\n' "${legacy_active:+ (legacy notes/story.md active_milestone: ${legacy_active})}" ;;
    1) printf 'active milestone: %s\n' "${active}" ;;
    *) printf 'active milestone: ambiguous — %s have status: active\n' "${active}" ;;
esac
find miles -maxdepth 3 -type f -not -name '.*' 2>/dev/null | sort || true

heading 'Open tasks'
# Open work and feedback promises live only in tasks/; boxes in milestone
# feedback, templates, materials, or a frozen RECORD are never open work.
LC_ALL=C grep -RnE '^[[:space:]]*- \[ \]' tasks 2>/dev/null || printf '(none)\n'

heading 'Latest build'
# The same entry-point and output-directory resolution run.sh uses: STORY_MAIN
# from the environment, then .env (default manus/main.tex), wkdrs/builds/ for a
# main under manus/, <dir>/.build beside a main anywhere else.
# The pattern is ASCII, and under a UTF-8 locale a byte that is not UTF-8 would
# stop sed and leave the default entry point in place of the one .env names.
if [[ -n "${STORY_MAIN:-}" ]]; then
    scan_main="${STORY_MAIN}"
elif [[ -f .env ]]; then
    scan_main="$(LC_ALL=C sed -n 's/^[[:space:]]*\(export[[:space:]][[:space:]]*\)\{0,1\}STORY_MAIN=//p' .env 2>/dev/null | tail -1)"
    scan_main="${scan_main%$'\r'}"
    scan_main="${scan_main%"${scan_main##*[![:space:]]}"}"
    case "${scan_main}" in
        \"*\") scan_main="${scan_main#\"}"; scan_main="${scan_main%\"}" ;;
        \'*\') scan_main="${scan_main#\'}"; scan_main="${scan_main%\'}" ;;
    esac
else
    scan_main=""
fi
scan_main="${scan_main:-manus/main.tex}"
scan_base="$(basename -- "${scan_main}" .tex)"
scan_dir="$(dirname -- "${scan_main}")"
if [[ "${scan_dir}" == manus || \
      "$(cd -- "${scan_dir}" 2>/dev/null && pwd -P)" == "$(pwd -P)/manus" ]]; then
    build_dir="wkdrs/builds"
else
    build_dir="${scan_dir}/.build"
fi
printf 'entry point: %s\n' "${scan_main}"
source execs/scpts/inputs.sh
story_collect_inputs "${scan_main}" "${build_dir}/${scan_base}.fls"
# The todo count is lint.sh's own, so the two never disagree: TEX_AWK and
# TODO_AWK are copies of lint.sh's text (check_consistency.sh compares them),
# read under LC_ALL=C over the files lint counts. A directory or file lint
# cannot read, or one in UTF-16 or UTF-32, is named instead: lint fails on it.
TEX_AWK='
function strip_comment(text,    kept, piece, delimiter, rest, end) {
    comment_cut = 0
    kept = ""
    while (1) {
        if (substr(text, 1, 1) == "%") { comment_cut = 1; return kept }
        if (!match(text, /(^|[^\\])(\\\\)*(%|\\verb[*]?[^*[:alpha:][:space:]])/)) return kept text
        piece = substr(text, RSTART, RLENGTH)
        if (piece !~ /\\verb[*]?[^*[:alpha:][:space:]]$/) {
            comment_cut = 1
            return kept substr(text, 1, RSTART + RLENGTH - 2)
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
TODO_AWK='
function take(line) {
    if (line == " ") { carry = ""; return }
    carry = carry line
    n += gsub(/\\todo[[:space:]]*\{/, "", carry)
    if (match(carry, /\\[[:alpha:]]*[[:space:]]*$/)) carry = substr(carry, RSTART)
    else carry = ""
}
FNR == 1 { carry = "" }
{
    count = physical_lines($0, parts)
    for (i = 1; i <= count; i++) take(tex_line(parts[i]))
}
END { print n + 0 }
'
scan_todo_files=()
scan_unread=''
while IFS= read -r path; do
    [[ -n "${path}" ]] || continue
    if [[ -d "${path}" ]]; then
        [[ -r "${path}" && -x "${path}" ]] || scan_unread="${scan_unread}${scan_unread:+, }${path}/"
    elif [[ ! -f "${path}" ]]; then
        scan_unread="${scan_unread}${scan_unread:+, }${path}"
    elif [[ ! -r "${path}" || "$(LC_ALL=C tr -cd '\000' < "${path}" 2>/dev/null | LC_ALL=C wc -c | tr -d '[:space:]')" != 0 ]]; then
        scan_unread="${scan_unread}${scan_unread:+, }${path}"
    else
        scan_todo_files+=("${path}")
    fi
done < <(printf '%s\n' "${STORY_TEX_PATHS[@]}")
scan_todos=0
if (( ${#scan_todo_files[@]} > 0 )); then
    scan_todos="$(LC_ALL=C awk "${TEX_AWK}${TODO_AWK}" "${scan_todo_files[@]}" 2>/dev/null)" || scan_todos='unknown'
fi
if [[ -n "${scan_unread}" ]]; then
    printf 'todo markers: %s (not counted in %s, which lint fails on)\n' "${scan_todos}" "${scan_unread}"
else
    printf 'todo markers: %s\n' "${scan_todos}"
fi
pdf="${build_dir}/${scan_base}.pdf"
if [[ -f "${pdf}" ]]; then
    if command -v pdfinfo >/dev/null 2>&1; then
        pdfinfo "${pdf}" 2>/dev/null | awk '/^(Pages|File size|CreationDate):/'
    else
        ls -l "${pdf}"
    fi
    if [[ -f "${build_dir}/${scan_base}.log" ]]; then
        printf 'undefined diagnostics: '
        LC_ALL=C grep -Eic 'undefined citations|undefined references|Citation .* undefined|Reference .* undefined' "${build_dir}/${scan_base}.log" || true
        printf 'overfull hboxes: '
        LC_ALL=C grep -Ec 'Overfull \\hbox' "${build_dir}/${scan_base}.log" || true
    fi
    story_build_freshness "${pdf}"
    if [[ "${STORY_BUILD_STATE}" != current ]]; then
        printf 'build: %s (%s)\n' "${STORY_BUILD_STATE}" "${STORY_BUILD_REASON}"
        if [[ "${STORY_BUILD_STATE}" == unknown ]]; then
            printf 'lint: not run (restore the build input list with the rebuild command above)\n'
        else
            printf 'lint: not run (rebuild with bash execs/scpts/lint.sh)\n'
        fi
    elif [[ ! -f "${build_dir}/${scan_base}.log" ]]; then
        # lint --no-build reads the log, so a PDF whose log an editor clean
        # removed cannot be checked as it stands.
        printf 'build: stale (no build log beside the PDF)\n'
        printf 'lint: not run (the build log is missing; run bash execs/scpts/lint.sh)\n'
    else
        printf 'build: current\n'
        # --no-build reads the existing log and PDF and writes nothing.
        lint_result="$(bash execs/scpts/lint.sh --no-build --main "${scan_main}" 2>&1 | LC_ALL=C grep -F 'Result:' | tail -1)"
        if [[ -n "${lint_result}" ]]; then
            printf 'lint: %s\n' "${lint_result#*Result: }"
        else
            printf 'lint: failed (exited before Result; run bash execs/scpts/lint.sh --no-build --main %q)\n' "${scan_main}"
        fi
    fi
else
    printf '(no build)\n'
    printf 'lint: not run (no build; run bash execs/scpts/lint.sh)\n'
fi

heading 'Git state'
git status --short --branch 2>/dev/null || printf '(not a git repository)\n'
