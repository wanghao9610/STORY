#!/usr/bin/env bash
set -u

VERBOSE=false
while (( $# > 0 )); do
    case "$1" in
        --verbose) VERBOSE=true; shift ;;
        -h|--help)
            printf '%s\n' \
                'Usage: bash .agents/skills/story-flow-status/scripts/scan.sh [--verbose]' \
                '' \
                'Read-only thesis status scan. Default prints a compact structured summary' \
                'with ledger counts, evidence integrity, citation scan, audit recency,' \
                'milestone dispositions, open tasks, build freshness, and full lint' \
                'FAIL/WARN diagnostics. Pass --verbose to include raw ledger excerpts.'
            exit 0
            ;;
        *)
            printf 'Unknown option: %s\n' "$1" >&2
            exit 2
            ;;
    esac
done

if [[ ! -d degree || ! -d notes || ! -d manus ]]; then
    printf 'Run this script from a STORY repository root.\n' >&2
    exit 2
fi

if [[ ! -r execs/scpts/inputs.sh ]]; then
    printf 'Missing execs/scpts/inputs.sh; run from a STORY repository root.\n' >&2
    exit 2
fi
# shellcheck source=execs/scpts/inputs.sh
source execs/scpts/inputs.sh

heading() { printf '\n## %s\n' "$1"; }

show_file() {
    local total
    printf '\n### %s\n' "$1"
    if [[ -f "$1" ]]; then
        LC_ALL=C sed -n '1,220p' "$1"
        total="$(LC_ALL=C wc -l < "$1" | LC_ALL=C tr -d '[:space:]')"
        if (( total > 220 )); then
            printf '(truncated: 220 of %s lines shown — read %s directly before counting rows)\n' "${total}" "$1"
        fi
    else
        printf '(absent)\n'
    fi
}

# One line per Markdown table that has the named column, labeled by the heading
# above it, counting each value in first-seen order. Handles GFM rows with or
# without trailing '|', skips fenced code blocks, and preserves escaped '\|'.
column_counts() {
    local file="$1" column="$2" absent_note="${3:-}"
    if [[ ! -f "${file}" ]]; then
        printf '%s: (absent)\n' "${file}"
        return 0
    fi
    STORY_WANT="${column}" STORY_FILE="${file}" STORY_EMPTY_NOTE="${absent_note}" LC_ALL=C awk '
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
        BEGIN { want = ENVIRON["STORY_WANT"]; file = ENVIRON["STORY_FILE"]; empty_note = ENVIRON["STORY_EMPTY_NOTE"] }
        { sub(/\r$/, "") }
        /^[[:space:]]*(```|~~~)/ {
            if (header) flush()
            in_fence = !in_fence
            next
        }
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
            if (!printed) {
                if (empty_note != "") printf "%s: %s\n", file, empty_note
                else printf "%s %s: (no table with this column)\n", file, want
            }
        }
    ' "${file}"
}

printf '# STORY workflow scan\n'
printf 'date: %s\n' "$(date +%Y-%m-%d)"

story_resolve_main_and_build "." "" ""
scan_main="${STORY_MAIN_TEX#"${STORY_ROOT_DIR}/"}"
scan_base="${STORY_MAIN_BASE}"
build_dir="${STORY_BUILD_DIR#"${STORY_ROOT_DIR}/"}"

heading 'Runtime'
if [[ -f .env ]]; then
    LC_ALL=C grep -sE '^[[:space:]]*(export[[:space:]]+)?(RESEARCH_HOME|STORY_MAIN|LATEX_ENGINE|STORY_REPOSITORY|STORY_HARNESSES|STORY_LANG|INVOLVE)=' .env || printf '(defaults)\n'
else
    printf '.env absent; defaults apply.\n'
fi
printf 'resolved entry point: %s (build dir: %s)\n' "${scan_main}" "${build_dir}"

heading 'Degree'
degree_level="$(story_profile_value degree_level degree/profile.tex)"
case "${degree_level}" in
    master|doctoral) printf 'degree-level: %s\n' "${degree_level}" ;;
    "") printf 'degree-level: unknown (set degree_level to master or doctoral in degree/profile.tex)\n' ;;
    *) printf 'degree-level: invalid (%s; expected master or doctoral)\n' "${degree_level}" ;;
esac
thesis_type="$(story_profile_value thesis_type degree/profile.tex)"
printf 'thesis-type: %s\n' "${thesis_type:-unknown (unconfirmed)}"
dissertation_language="$(story_profile_value dissertation_language degree/profile.tex)"
case "${dissertation_language}" in
    en|zh) printf 'dissertation-language: %s\n' "${dissertation_language}" ;;
    "") printf 'dissertation-language: unknown (unconfirmed)\n' ;;
    *) printf 'dissertation-language: invalid (%s; expected en or zh)\n' "${dissertation_language}" ;;
esac
if [[ -f degree/requirements.md ]]; then
    printf 'unresolved requirement rows: %s\n' "$(LC_ALL=C grep -cE '^[[:space:]]*- \[ \]' degree/requirements.md 2>/dev/null || printf '0')"
else
    printf 'degree/requirements.md: (absent)\n'
fi
if [[ -f degree/committee.md ]]; then
    LC_ALL=C awk '
        function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
        { sub(/\r$/, "") }
        /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; header = 0; next }
        in_fence { next }
        /^[[:space:]]*\|/ {
            line = $0; gsub(/\\[|]/, "\001", line); sub(/^[[:space:]]*\|/, "", line); sub(/\|[[:space:]]*$/, "", line)
            n = split(line, c, "|")
            if (!header) {
                header = 1; c_col = 0; n_col = 0
                for (i = 1; i <= n; i++) { h = trim(c[i]); if (h == "Confirmed") c_col = i; if (h == "Name") n_col = i }
                next
            }
            if ($0 ~ /^[[:space:]]*\|[-:| [:space:]]+\|?[[:space:]]*$/ && $0 ~ /-/) next
            if (!c_col) next
            total++
            if (trim(c[c_col]) == "yes" && (!n_col || trim(c[n_col]) != "")) confirmed++
            next
        }
        { header = 0 }
        END {
            if (total + 0 == 0) printf "committee: (no rows)\n"
            else printf "committee: %d/%d confirmed\n", confirmed + 0, total + 0
        }
    ' degree/committee.md
else
    printf 'committee: (absent)\n'
fi
if [[ "${VERBOSE}" == true ]]; then
    show_file degree/profile.tex
    show_file degree/requirements.md
    show_file degree/committee.md
fi

heading 'Narrative and ledgers'
if [[ -f notes/story.md ]]; then
    story_status="$(story_yml_value notes/story.md status C)"
    story_updated="$(story_yml_value notes/story.md updated C)"
    printf 'notes/story.md: status=%s updated=%s\n' "${story_status:-unset}" "${story_updated:-unset}"
else
    printf 'notes/story.md: (absent)\n'
fi
if [[ -f notes/outline.md ]]; then
    outline_prov="$(story_yml_value notes/outline.md provisional C)"
    if [[ "${outline_prov}" == true ]]; then
        printf 'notes/outline.md: present (provisional: true)\n'
    else
        printf 'notes/outline.md: present (provisional: false)\n'
    fi
else
    printf 'notes/outline.md: (absent)\n'
fi
present_notes=''; absent_notes=''
for file in notes/contributions.md notes/publications.md notes/claims.md notes/notation.md notes/style.md notes/adopt.md; do
    if [[ -f "${file}" ]]; then
        present_notes="${present_notes:+${present_notes}, }${file#notes/}"
    else
        absent_notes="${absent_notes:+${absent_notes}, }${file#notes/}"
    fi
done
printf 'other notes present: %s\n' "${present_notes:-none}"
printf 'other notes absent: %s\n' "${absent_notes:-none}"

legacy_twins="$(find notes -name '*.zh-CN.md' 2>/dev/null | LC_ALL=C sort)"
if [[ -n "${legacy_twins}" ]]; then
    printf 'legacy translated twins (author-owned; unused): %s\n' "$(printf '%s' "${legacy_twins}" | LC_ALL=C tr '\n' ' ')"
fi

column_counts notes/claims.md Status
column_counts notes/contributions.md Status
column_counts notes/publications.md Status 'confirmed absence (no publications table in scope)'
column_counts notes/outline.md Status
column_counts notes/refs/refs_index.md 'Verification status'

# Count verified claims whose @<12hex> stamp is missing or stale vs mates/MANIFEST.md.
if [[ -f notes/claims.md && -r notes/claims.md ]]; then
    stale_claims_out="$(LC_ALL=C awk '
        function trim(s) { gsub(/`/, "", s); gsub(/\001/, "|", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
        NR == FNR {
            sub(/\r$/, "")
            if (/^## /) { mkey = substr($0, 4); sub(/[[:space:]]+$/, "", mkey); next }
            if (/^- sha256:[[:space:]]*/ && mkey != "") {
                s = $0; sub(/^- sha256:[[:space:]]*/, "", s); sub(/[[:space:]]+$/, "", s)
                mf_sha[mkey] = substr(s, 1, 12)
            }
            next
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
            if (!st_col || trim(c[st_col]) != "verified") next
            id = (id_col ? trim(c[id_col]) : "row" FNR)
            ev = (ev_col ? c[ev_col] : ""); nt = (nt_col ? c[nt_col] : "")
            delete ev_keys; n_ev = 0; rest = ev
            while (match(rest, /mates\/[^[:space:],;#`|"'\''()]+/)) {
                ref = substr(rest, RSTART + 6, RLENGTH - 6); sub(/[.:]+$/, "", ref)
                if (!(ref in ev_seen)) { ev_keys[++n_ev] = ref; ev_seen[ref] = 1 }
                rest = substr(rest, RSTART + RLENGTH)
            }
            delete ev_seen
            if (n_ev == 0) next
            delete stamps; n_st = 0; last_st = ""; nrest = nt
            while (match(nrest, /@[0-9a-f]{12}/)) {
                h12 = substr(nrest, RSTART + 1, 12); stamps[h12] = 1; last_st = h12; n_st++
                nrest = substr(nrest, RSTART + RLENGTH)
            }
            bad = 0
            if (n_st == 0) bad = 1
            else if (n_ev == 1) {
                if (!(ev_keys[1] in mf_sha) || mf_sha[ev_keys[1]] != last_st) bad = 1
            } else {
                for (j = 1; j <= n_ev; j++) {
                    if (!(ev_keys[j] in mf_sha) || !(mf_sha[ev_keys[j]] in stamps)) { bad = 1; break }
                }
            }
            if (bad) { bad_n++; bad_ids = bad_ids (bad_n > 1 ? ", " : "") id }
            next
        }
        { header = 0 }
        END { printf "%d\t%s\n", bad_n + 0, bad_ids }
    ' "$([[ -f mates/MANIFEST.md ]] && printf 'mates/MANIFEST.md' || printf '/dev/null')" notes/claims.md)"
    stale_n="${stale_claims_out%%$'\t'*}"
    stale_ids="${stale_claims_out#*$'\t'}"
    printf 'verified claims with stale/missing @sha256: %s%s\n' "${stale_n}" "${stale_ids:+ (${stale_ids})}"
fi

if [[ "${VERBOSE}" == true ]]; then
    for file in notes/story.md notes/contributions.md notes/publications.md notes/outline.md notes/claims.md notes/notation.md notes/style.md notes/adopt.md; do
        show_file "${file}"
    done
fi

heading 'References'
if [[ -r .agents/scripts/refs.sh ]]; then
    bash .agents/scripts/refs.sh --main "${scan_main}" --scan || printf 'refs.sh --scan failed\n'
elif [[ -f manus/bibs/reference.bib ]]; then
    printf 'bibliography entries: %s (manus/bibs/reference.bib)\n' "$(LC_ALL=C awk '
        tolower($0) ~ /^[[:space:]]*@[a-z]+[[:space:]]*[{(]/ && tolower($0) !~ /^[[:space:]]*@(comment|string|preamble)/ { n++ }
        END { print n + 0 }' manus/bibs/reference.bib)"
else
    printf 'bibliography: manus/bibs/reference.bib absent\n'
fi
if [[ "${VERBOSE}" == true ]]; then
    show_file notes/refs/refs_index.md
fi

heading 'Evidence'
if [[ -f mates/MANIFEST.md ]]; then
    if command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1; then
        ok=0; pinned_n=0; tampered=''; missing=''; registered=$'\n'; total_entries=0
        while IFS=$'\037' read -r key want pinned; do
            [[ -n "${key}" ]] || continue
            total_entries=$((total_entries + 1))
            registered="${registered}${key}"$'\n'
            [[ -z "${pinned}" ]] || pinned_n=$((pinned_n + 1))
            if [[ ! -f "mates/${key}" ]]; then
                missing="${missing}  missing      mates/${key}"$'\n'
            elif [[ "$(story_sha256 "mates/${key}" 2>/dev/null || true)" == "${want}" ]]; then
                ok=$((ok + 1))
            else
                tampered="${tampered}  tampered     mates/${key}"$'\n'
            fi
        done < <(LC_ALL=C awk '
            function flush() { if (key != "") printf "%s\037%s\037%s\n", key, sha, pin; key = ""; sha = ""; pin = "" }
            { sub(/\r$/, "") }
            /^## / { flush(); key = substr($0, 4); sub(/[[:space:]]+$/, "", key); next }
            /^- sha256:[[:space:]]*/ && key != "" { sha = $0; sub(/^- sha256:[[:space:]]*/, "", sha); sub(/[[:space:]]+$/, "", sha); next }
            /^- pinned:[[:space:]]*/ && key != "" { pin = $0; sub(/^- pinned:[[:space:]]*/, "", pin); sub(/[[:space:]]+$/, "", pin); next }
            END { flush() }
        ' mates/MANIFEST.md)
        unregistered=''
        while IFS= read -r path; do
            [[ -n "${path}" ]] || continue
            rel="${path#mates/}"
            case "${registered}" in
                *$'\n'"${rel}"$'\n'*) ;;
                *) unregistered="${unregistered}  unregistered mates/${rel}"$'\n' ;;
            esac
        done < <(find mates -type f -not -name 'MANIFEST.md' -not -name '.*' -not -path '*/.*' 2>/dev/null | LC_ALL=C sort)
        printf 'manifest entries: %d (pinned: %d)\n' "${total_entries}" "${pinned_n}"
        printf 'integrity: ok=%s tampered=%s missing=%s unregistered=%s\n' "${ok}" \
            "$(printf '%s' "${tampered}" | LC_ALL=C grep -c . | LC_ALL=C tr -d '[:space:]')" \
            "$(printf '%s' "${missing}" | LC_ALL=C grep -c . | LC_ALL=C tr -d '[:space:]')" \
            "$(printf '%s' "${unregistered}" | LC_ALL=C grep -c . | LC_ALL=C tr -d '[:space:]')"
        printf '%s%s%s' "${tampered}" "${missing}" "${unregistered}"
    else
        printf 'integrity: not checked (no shasum or sha256sum)\n'
    fi
    if [[ "${VERBOSE}" == true ]]; then
        printf '\n### mates/MANIFEST.md\n'
        LC_ALL=C grep -nE '^## |^- (source-type|source|source-commit|sha256|imported|pinned|covers|owner|created):' mates/MANIFEST.md || printf '(no entries)\n'
    fi
else
    printf '(absent)\n'
fi

heading 'Audits'
if [[ -f tasks/audits.md && -r tasks/audits.md ]]; then
    in_git=false
    if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        in_git=true
    fi
    for sec in Claims Citations; do
        sec_info="$(STORY_SEC="## ${sec}" LC_ALL=C awk '
            BEGIN { want = ENVIRON["STORY_SEC"]; run_val = ""; open_n = 0 }
            { sub(/\r$/, "") }
            $0 == want { inside = 1; next }
            /^## / { inside = 0 }
            inside && /^[[:space:]]*Last full run:[[:space:]]*/ && run_val == "" {
                run_val = $0; sub(/^[[:space:]]*Last full run:[[:space:]]*/, "", run_val); sub(/[[:space:]]+$/, "", run_val)
            }
            inside && /^[[:space:]]*- \[ \]/ { open_n++ }
            END { printf "%s\t%d\n", run_val, open_n }
        ' tasks/audits.md)"
        run_val="${sec_info%%$'\t'*}"
        open_n="${sec_info#*$'\t'}"
        fresh_note=''
        if [[ "${in_git}" == true && "${run_val}" =~ @([0-9a-fA-F]{7,40})$ ]]; then
            sha="${BASH_REMATCH[1]}"
            if ! git rev-parse --verify --quiet "${sha}^{commit}" >/dev/null 2>&1; then
                fresh_note=' (invalid commit)'
            elif git diff --quiet "${sha}" -- manus mates 2>/dev/null && \
                 [[ -z "$(git status --porcelain -- manus mates 2>/dev/null)" ]]; then
                fresh_note=' (clean since commit)'
            elif git diff --quiet "${sha}..HEAD" -- manus mates 2>/dev/null; then
                fresh_note=' (uncommitted working-tree edits under manus/ or mates/)'
            else
                fresh_note=' (manus/ or mates/ changed since commit)'
            fi
        fi
        printf '%s: Last full run: %s%s; open=%s\n' "${sec}" "${run_val:-missing}" "${fresh_note}" "${open_n}"
    done
else
    printf 'tasks/audits.md: (absent)\n'
fi

heading 'Milestones'
active=''
active_count=0
for yml in miles/*/milestone.yml; do
    [[ -f "${yml}" ]] || continue
    slug="$(basename -- "$(dirname -- "${yml}")")"
    kind="$(story_yml_value "${yml}" kind C)"
    status="$(story_yml_value "${yml}" status C)"
    due="$(story_yml_value "${yml}" due C)"
    printf '%s: kind=%s status=%s due=%s\n' "${slug}" "${kind:-?}" "${status:-?}" "${due}"
    if [[ "${status}" == active && "${kind}" != supervision ]]; then
        active_count=$((active_count + 1))
        active="${active:+${active}, }${slug}"
    fi
done
case "${active_count}" in
    0) printf 'active milestone: none\n' ;;
    1) printf 'active milestone: %s\n' "${active}" ;;
    *) printf 'active milestone: ambiguous — %s have status: active\n' "${active}" ;;
esac
for rledger in miles/*/response/ledger.md; do
    [[ -f "${rledger}" ]] || continue
    column_counts "${rledger}" Disposition
done
if [[ "${VERBOSE}" == true ]]; then
    find miles -maxdepth 3 -type f -not -name '.*' 2>/dev/null | LC_ALL=C sort || true
fi

heading 'Open tasks'
blocking_tasks=''
advisory_count=0
if [[ -d tasks ]]; then
    while IFS= read -r tfile; do
        [[ -n "${tfile}" ]] || continue
        if [[ "${tfile}" == tasks/prose.md ]]; then
            advisory_count="$(LC_ALL=C grep -cE '^[[:space:]]*- \[ \]' "${tfile}" 2>/dev/null || printf '0')"
        else
            hits="$(LC_ALL=C grep -nE '^[[:space:]]*- \[ \]' "${tfile}" 2>/dev/null | LC_ALL=C sed "s#^#${tfile}:#" || true)"
            [[ -z "${hits}" ]] || blocking_tasks="${blocking_tasks}${hits}"$'\n'
        fi
    done < <(find tasks -type f -name '*.md' 2>/dev/null | LC_ALL=C sort || true)
fi
blocking_count="$(printf '%s' "${blocking_tasks}" | LC_ALL=C grep -c . | LC_ALL=C tr -d '[:space:]')"
printf 'blocking open tasks: %s\n' "${blocking_count}"
if (( blocking_count > 0 )); then
    if [[ "${VERBOSE}" == true ]]; then
        printf '%s' "${blocking_tasks}"
    else
        printf '%s' "${blocking_tasks}" | LC_ALL=C sed -n '1,30p'
        if (( blocking_count > 30 )); then
            printf '  (... %d more; pass --verbose to list all)\n' "$(( blocking_count - 30 ))"
        fi
    fi
fi
printf 'advisory open tasks (tasks/prose.md): %s\n' "${advisory_count}"
if [[ "${VERBOSE}" == true && "${advisory_count}" -gt 0 ]]; then
    LC_ALL=C grep -nE '^[[:space:]]*- \[ \]' tasks/prose.md 2>/dev/null | LC_ALL=C sed 's#^#tasks/prose.md:#' || true
fi

if [[ "${VERBOSE}" == true ]]; then
    heading 'Manuscript files'
    find manus/fronts manus/chaps manus/backs manus/figs manus/tabs manus/bibs \
        -type f -not -name '.*' 2>/dev/null | LC_ALL=C sort || true
fi

heading 'Latest build'
printf 'entry point: %s\n' "${scan_main}"
story_collect_inputs "${scan_main}" "${build_dir}/${scan_base}.fls"

scan_todo_files=()
scan_unread=''
for path in ${STORY_TEX_PATHS[@]+"${STORY_TEX_PATHS[@]}"}; do
    [[ -n "${path}" ]] || continue
    if [[ -d "${path}" ]]; then
        [[ -r "${path}" && -x "${path}" ]] || scan_unread="${scan_unread}${scan_unread:+, }${path}/"
    elif [[ -L "${path}" && ! -e "${path}" ]]; then
        scan_unread="${scan_unread}${scan_unread:+, }${path}"
    elif [[ ! -f "${path}" ]]; then
        scan_unread="${scan_unread}${scan_unread:+, }${path}"
    elif [[ ! -r "${path}" || "$(LC_ALL=C tr -cd '\000' < "${path}" 2>/dev/null | LC_ALL=C wc -c | LC_ALL=C tr -d '[:space:]')" != 0 ]]; then
        scan_unread="${scan_unread}${scan_unread:+, }${path}"
    else
        scan_todo_files+=("${path}")
    fi
done
for bsym in ${STORY_BROKEN_SYMLINKS[@]+"${STORY_BROKEN_SYMLINKS[@]}"}; do
    [[ -n "${bsym}" ]] || continue
    case ", ${scan_unread}, " in
        *", ${bsym}, "*) ;;
        *) scan_unread="${scan_unread}${scan_unread:+, }${bsym}" ;;
    esac
done
scan_todos=0
if (( ${#scan_todo_files[@]} > 0 )); then
    scan_todos="$(LC_ALL=C awk "${STORY_TEX_AWK}${STORY_TODO_AWK}" "${scan_todo_files[@]}" 2>/dev/null)" || scan_todos='unknown'
fi
if [[ -n "${scan_unread}" ]]; then
    printf 'todo markers: %s (not counted in %s, which lint fails on)\n' "${scan_todos}" "${scan_unread}"
else
    printf 'todo markers: %s\n' "${scan_todos}"
fi

pdf="${build_dir}/${scan_base}.pdf"
if [[ -f "${pdf}" ]]; then
    if command -v pdfinfo >/dev/null 2>&1; then
        LC_ALL=C pdfinfo "${pdf}" 2>/dev/null | LC_ALL=C awk '/^(Pages|File size|CreationDate):/' || true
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
        printf 'build: stale (no build log beside the PDF)\n'
        printf 'lint: not run (the build log is missing; run bash execs/scpts/lint.sh)\n'
    else
        printf 'build: current\n'
        lint_out="$(bash execs/scpts/lint.sh --no-build --main "${scan_main}" 2>&1 || true)"
        lint_result="$(printf '%s\n' "${lint_out}" | LC_ALL=C grep -F 'Result:' | tail -1)"
        if [[ -n "${lint_result}" ]]; then
            printf 'lint: %s\n' "${lint_result#*Result: }"
        else
            printf 'lint: failed (exited before Result; run bash execs/scpts/lint.sh --no-build --main %q)\n' "${scan_main}"
        fi
        # Print every FAIL: and WARN: diagnostic line so the caller sees all findings without rerunning lint.
        lint_diags="$(printf '%s\n' "${lint_out}" | LC_ALL=C grep -E '^\[STORY lint\] (FAIL|WARN):' || true)"
        if [[ -n "${lint_diags}" ]]; then
            printf '%s\n' "${lint_diags}"
        fi
    fi
else
    printf '(no build)\n'
    printf 'lint: not run (no build; run bash execs/scpts/lint.sh)\n'
fi

heading 'Git state'
git status --short --branch 2>/dev/null || printf '(not a git repository)\n'
