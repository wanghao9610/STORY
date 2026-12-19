#!/usr/bin/env bash
set -euo pipefail

# .agents/scripts/rekey.sh — deterministic two-phase chapter, appendix, and
# asset rekeying/renaming/moving across manus/, notes/, active tasks/, and
# active miles/*/response/ledger.md (conventions §5 & §7).

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/../.." && pwd -P)"
DRY_RUN=false
CLI_MAIN=""
SUBCMD=""
ARGS=()

# shellcheck source=execs/scpts/inputs.sh
source "${ROOT_DIR}/execs/scpts/inputs.sh"

log() { printf '[STORY rekey] %s\n' "$*"; }
fail() { printf '[STORY rekey] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
Usage: bash .agents/scripts/rekey.sh [--dry-run] [--main PATH] move <old> <new>
       bash .agents/scripts/rekey.sh [--dry-run] [--main PATH] map <old1>=<new1> [<old2>=<new2> ...]

Deterministically rekeys, renames, or moves chapters, appendices, figures, and
tables using two-phase temp-staged git mv / mv (safe for swaps and cascades
such as 02->03, 03->04, and 1-digit to 2-digit widening including 0_* -> 00_*).

Accepted spec forms for <old> and <new>:
  - Owner key:       02 03  |  0 00  |  a b   (moves chapter/appendix + owned assets)
  - Chapter stem:    02_method 03_approach  |  manus/chaps/02_method.tex manus/chaps/03_approach.tex
  - Appendix stem:   a_proofs b_proofs      |  manus/backs/a_proofs.tex manus/backs/b_proofs.tex
  - Single asset:    manus/figs/02_plot.tex manus/figs/03_plot.tex  (moves figs/srcs/02_plot* too)
                     manus/tabs/02_res.tex  manus/tabs/03_res.tex

Rewrites simultaneously (without double-rewriting swaps):
  - STORY_MAIN \input / \include / \subfile lines
  - manus/{fronts,chaps,backs}/*.tex \input{figs|tabs/...} & \includegraphics
  - manus/figs/*.tex \includegraphics (both figs/srcs/... and bare \graphicspath names)
  - notes/outline.md `### <key>_<slug>` headings and path cells
  - notes/*.md (skipping notes/adopt.md and notes/refs/)
  - active tasks/*.md (skipping tasks/adopt.md and ticked `- [x]` lines)
  - active miles/*/response/ledger.md (skipping completed/cancelled milestones)

Options:
  --dry-run       Preview all moves and reference rewrites without changing files.
  --main PATH     Override STORY_MAIN entry point for \input rewriting.
  -h, --help      Show this help message.
EOF
}

while (( $# > 0 )); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --dry-run) DRY_RUN=true; shift ;;
        --main)
            (( $# >= 2 )) || fail '--main requires a .tex path.'
            CLI_MAIN="$2"; shift 2 ;;
        --main=*)
            CLI_MAIN="${1#*=}"
            [[ -n "${CLI_MAIN}" ]] || fail '--main requires a .tex path.'
            shift ;;
        move|map)
            SUBCMD="$1"; shift
            ARGS=("$@")
            break ;;
        *) fail "unknown argument: $1" ;;
    esac
done

[[ -n "${SUBCMD}" ]] || fail "expected subcommand 'move' or 'map'. Run with --help."

story_resolve_main_and_build "${ROOT_DIR}" "${CLI_MAIN}" ""
MAIN_TEX="${STORY_MAIN_TEX}"

cd "${ROOT_DIR}"

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "${TEMP_DIR}"' EXIT

IN_GIT=false
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    IN_GIT=true
fi

# Collect raw pairs: OLD_SPECS[i] -> NEW_SPECS[i]
OLD_SPECS=()
NEW_SPECS=()
if [[ "${SUBCMD}" == move ]]; then
    (( ${#ARGS[@]} == 2 )) || fail "'move' requires exactly two arguments: <old> <new>."
    OLD_SPECS+=("${ARGS[0]}")
    NEW_SPECS+=("${ARGS[1]}")
else
    (( ${#ARGS[@]} >= 1 )) || fail "'map' requires at least one <old>=<new> pair."
    for pair in "${ARGS[@]}"; do
        [[ "${pair}" == *=* ]] || fail "invalid map pair '${pair}' (expected <old>=<new>)."
        o="${pair%%=*}"
        n="${pair#*=}"
        [[ -n "${o}" && -n "${n}" ]] || fail "invalid map pair '${pair}' (empty side)."
        OLD_SPECS+=("${o}")
        NEW_SPECS+=("${n}")
    done
fi

SLUG_RE='[a-z][a-z0-9]*(-[a-z0-9]+)*'

MOVE_SRCS=()
MOVE_DSTS=()
CHAPTER_STEM_OLD=()
CHAPTER_STEM_NEW=()

add_move() {
    local s="$1" d="$2" i
    s="${s#./}"; d="${d#./}"
    [[ "${s}" != "${d}" ]] || return 0
    for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
        if [[ "${MOVE_SRCS[i]}" == "${s}" ]]; then
            [[ "${MOVE_DSTS[i]}" == "${d}" ]] || fail "conflicting destinations for ${s}: ${MOVE_DSTS[i]} vs ${d}."
            return 0
        fi
    done
    MOVE_SRCS+=("${s}")
    MOVE_DSTS+=("${d}")
}

add_chapter_stem_map() {
    local os="$1" ns="$2" i
    [[ "${os}" != "${ns}" ]] || return 0
    for (( i = 0; i < ${#CHAPTER_STEM_OLD[@]}; i++ )); do
        [[ "${CHAPTER_STEM_OLD[i]}" == "${os}" ]] && return 0
    done
    CHAPTER_STEM_OLD+=("${os}")
    CHAPTER_STEM_NEW+=("${ns}")
}

add_owner_assets() {
    local okey="$1" nkey="$2" f base rest
    [[ "${okey}" != "${nkey}" ]] || return 0
    for f in "manus/figs/${okey}_"*.tex; do
        [[ -e "${f}" || -L "${f}" ]] || continue
        base="$(basename -- "${f}")"
        rest="${base#"${okey}_"}"
        add_move "${f}" "manus/figs/${nkey}_${rest}"
    done
    for f in "manus/figs/srcs/${okey}_"*; do
        [[ -e "${f}" || -L "${f}" ]] || continue
        base="$(basename -- "${f}")"
        rest="${base#"${okey}_"}"
        add_move "${f}" "manus/figs/srcs/${nkey}_${rest}"
    done
    for f in "manus/tabs/${okey}_"*.tex; do
        [[ -e "${f}" || -L "${f}" ]] || continue
        base="$(basename -- "${f}")"
        rest="${base#"${okey}_"}"
        add_move "${f}" "manus/tabs/${nkey}_${rest}"
    done
}

expand_spec() {
    local raw_o="${1#./}" raw_n="${2#./}" f base rest ostem nstem okey nkey matched=0

    # Form A: key-only (0->00, 1->01, 02->03, a->b)
    if [[ "${raw_o}" =~ ^([0-9]{1,2}|[a-z])$ && "${raw_n}" =~ ^([0-9]{1,2}|[a-z])$ ]]; then
        okey="${raw_o}"; nkey="${raw_n}"
        if [[ "${okey}" == 0 || "${okey}" == 00 ]]; then
            [[ "${nkey}" == 0 || "${nkey}" == 00 ]] || fail "zero key '${okey}' can only rekey to '0' or '00', not '${nkey}'."
            add_owner_assets "${okey}" "${nkey}"
            return 0
        elif [[ "${okey}" =~ ^[0-9]{1,2}$ ]]; then
            [[ "${nkey}" =~ ^[0-9]{1,2}$ && "${nkey}" != 0 && "${nkey}" != 00 ]] || fail "chapter key '${okey}' must map to a chapter numeric key, not '${nkey}'."
            for f in "manus/chaps/${okey}_"*.tex; do
                [[ -e "${f}" || -L "${f}" ]] || continue
                base="$(basename -- "${f}")"
                rest="${base#"${okey}_"}"
                add_move "${f}" "manus/chaps/${nkey}_${rest}"
                add_chapter_stem_map "${base%.tex}" "${nkey}_${rest%.tex}"
                matched=$((matched + 1))
            done
            add_owner_assets "${okey}" "${nkey}"
            (( matched > 0 )) || log "note: no manus/chaps/${okey}_*.tex found (moved any matching assets only)."
            return 0
        else
            [[ "${nkey}" =~ ^[a-z]$ ]] || fail "appendix key '${okey}' must map to an appendix letter key, not '${nkey}'."
            for f in "manus/backs/${okey}_"*.tex; do
                [[ -e "${f}" || -L "${f}" ]] || continue
                base="$(basename -- "${f}")"
                rest="${base#"${okey}_"}"
                add_move "${f}" "manus/backs/${nkey}_${rest}"
                add_chapter_stem_map "${base%.tex}" "${nkey}_${rest%.tex}"
                matched=$((matched + 1))
            done
            add_owner_assets "${okey}" "${nkey}"
            (( matched > 0 )) || log "note: no manus/backs/${okey}_*.tex found (moved any matching assets only)."
            return 0
        fi
    fi

    # Form B1: single figure file (manus/figs/<stem>.tex or figs/<stem>[.tex])
    if [[ "${raw_o}" == manus/figs/* || "${raw_o}" == figs/* ]]; then
        [[ "${raw_n}" == manus/figs/* || "${raw_n}" == figs/* ]] || fail "figure '${raw_o}' must map to a manus/figs/<owner>_<slug>.tex path, not '${raw_n}'."
        ostem="$(basename -- "${raw_o}" .tex)"
        nstem="$(basename -- "${raw_n}" .tex)"
        [[ "${nstem}" =~ ^([0-9]{1,2}|[a-z])_${SLUG_RE}$ ]] || fail "invalid figure target name '${nstem}.tex'."
        add_move "manus/figs/${ostem}.tex" "manus/figs/${nstem}.tex"
        if [[ -e "manus/figs/srcs/${ostem}" || -L "manus/figs/srcs/${ostem}" ]]; then
            add_move "manus/figs/srcs/${ostem}" "manus/figs/srcs/${nstem}"
        fi
        for f in "manus/figs/srcs/${ostem}".*; do
            [[ -e "${f}" || -L "${f}" ]] || continue
            base="$(basename -- "${f}")"
            rest="${base#"${ostem}"}"
            add_move "${f}" "manus/figs/srcs/${nstem}${rest}"
        done
        return 0
    fi

    # Form B2: single table file (manus/tabs/<stem>.tex or tabs/<stem>[.tex])
    if [[ "${raw_o}" == manus/tabs/* || "${raw_o}" == tabs/* ]]; then
        [[ "${raw_n}" == manus/tabs/* || "${raw_n}" == tabs/* ]] || fail "table '${raw_o}' must map to a manus/tabs/<owner>_<slug>.tex path, not '${raw_n}'."
        ostem="$(basename -- "${raw_o}" .tex)"
        nstem="$(basename -- "${raw_n}" .tex)"
        [[ "${nstem}" =~ ^([0-9]{1,2}|[a-z])_${SLUG_RE}$ ]] || fail "invalid table target name '${nstem}.tex'."
        add_move "manus/tabs/${ostem}.tex" "manus/tabs/${nstem}.tex"
        return 0
    fi

    # Form C1: chapter path or stem
    if [[ "${raw_o}" == manus/chaps/* || "${raw_o}" == chaps/* || "${raw_o}" =~ ^[0-9]{1,2}_${SLUG_RE}(\.tex)?$ ]]; then
        ostem="$(basename -- "${raw_o}" .tex)"
        nstem="$(basename -- "${raw_n}" .tex)"
        [[ "${nstem}" =~ ^([0-9]{1,2})_${SLUG_RE}$ ]] || fail "invalid chapter target name '${nstem}.tex'."
        okey="${ostem%%_*}"
        nkey="${nstem%%_*}"
        add_move "manus/chaps/${ostem}.tex" "manus/chaps/${nstem}.tex"
        add_chapter_stem_map "${ostem}" "${nstem}"
        if [[ "${okey}" != "${nkey}" ]]; then
            add_owner_assets "${okey}" "${nkey}"
        fi
        return 0
    fi

    # Form C2: appendix path or stem
    if [[ "${raw_o}" == manus/backs/* || "${raw_o}" == backs/* || "${raw_o}" =~ ^[a-z]_${SLUG_RE}(\.tex)?$ ]]; then
        ostem="$(basename -- "${raw_o}" .tex)"
        nstem="$(basename -- "${raw_n}" .tex)"
        [[ "${nstem}" =~ ^([a-z])_${SLUG_RE}$ ]] || fail "invalid appendix target name '${nstem}.tex'."
        okey="${ostem%%_*}"
        nkey="${nstem%%_*}"
        add_move "manus/backs/${ostem}.tex" "manus/backs/${nstem}.tex"
        add_chapter_stem_map "${ostem}" "${nstem}"
        if [[ "${okey}" != "${nkey}" ]]; then
            add_owner_assets "${okey}" "${nkey}"
        fi
        return 0
    fi

    fail "unrecognized rekey spec: '${raw_o}' -> '${raw_n}'."
}

for (( i = 0; i < ${#OLD_SPECS[@]}; i++ )); do
    expand_spec "${OLD_SPECS[i]}" "${NEW_SPECS[i]}"
done

if (( ${#MOVE_SRCS[@]} == 0 )); then
    log 'Nothing to move.'
    exit 0
fi

# Validate sources exist, destinations are unique, and no existing non-source is clobbered.
for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
    s="${MOVE_SRCS[i]}"
    d="${MOVE_DSTS[i]}"
    [[ -e "${s}" || -L "${s}" ]] || fail "source does not exist: ${s}"
    for (( j = i + 1; j < ${#MOVE_DSTS[@]}; j++ )); do
        [[ "${d}" != "${MOVE_DSTS[j]}" ]] || fail "duplicate destination: ${d}"
    done
    if [[ -e "${d}" || -L "${d}" ]]; then
        is_src=false
        for (( j = 0; j < ${#MOVE_SRCS[@]}; j++ )); do
            if [[ "${MOVE_SRCS[j]}" == "${d}" ]]; then is_src=true; break; fi
        done
        [[ "${is_src}" == true ]] || fail "destination already exists and is not being moved: ${d}"
    fi
done

# Record whether each moved source is a directory BEFORE moving.
MOVE_IS_DIR=()
for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
    if [[ -d "${MOVE_SRCS[i]}" && ! -L "${MOVE_SRCS[i]}" ]]; then
        MOVE_IS_DIR+=("1")
    else
        MOVE_IS_DIR+=("0")
    fi
done

# Helper: git mv if tracked, else mv.
do_mv() {
    local src="$1" dst="$2" tracked=false
    mkdir -p "$(dirname -- "${dst}")"
    if [[ "${IN_GIT}" == true ]]; then
        if [[ -d "${src}" && ! -L "${src}" ]]; then
            [[ -n "$(git ls-files -- "${src}" 2>/dev/null)" ]] && tracked=true
        elif git ls-files --error-unmatch -- "${src}" >/dev/null 2>&1; then
            tracked=true
        fi
    fi
    if [[ "${tracked}" == true ]]; then
        git mv -- "${src}" "${dst}"
    else
        mv -- "${src}" "${dst}"
    fi
}

log "File moves (${#MOVE_SRCS[@]}):"
for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
    printf '  move  %s -> %s\n' "${MOVE_SRCS[i]}" "${MOVE_DSTS[i]}"
done

if [[ "${DRY_RUN}" == false ]]; then
    TMP_PATHS=()
    for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
        s="${MOVE_SRCS[i]}"
        t="$(dirname -- "${s}")/.story-rekey-$$-${i}-$(basename -- "${s}")"
        do_mv "${s}" "${t}"
        TMP_PATHS+=("${t}")
    done
    for (( i = 0; i < ${#TMP_PATHS[@]}; i++ )); do
        do_mv "${TMP_PATHS[i]}" "${MOVE_DSTS[i]}"
    done
fi

# ---- Build simultaneous rewrite tables --------------------------------------
PATH_MAP="${TEMP_DIR}/path_map.tsv"
INPUT_MAP="${TEMP_DIR}/input_map.tsv"
GFX_MAP="${TEMP_DIR}/gfx_map.tsv"
HEADING_MAP="${TEMP_DIR}/heading_map.tsv"
: > "${PATH_MAP}"; : > "${INPUT_MAP}"; : > "${GFX_MAP}"; : > "${HEADING_MAP}"

for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
    s="${MOVE_SRCS[i]}"
    d="${MOVE_DSTS[i]}"
    isd="${MOVE_IS_DIR[i]}"
    printf '%s\t%s\t%s\n' "${s}" "${d}" "${isd}" >> "${PATH_MAP}"
    if [[ "${isd}" == 1 ]]; then
        printf '%s/\t%s/\t1\n' "${s}" "${d}" >> "${PATH_MAP}"
    fi
    case "${s}" in
        manus/chaps/*.tex|manus/backs/*.tex|manus/figs/*.tex|manus/tabs/*.tex)
            s_rel="${s#manus/}"; d_rel="${d#manus/}"
            printf '%s\t%s\n' "${s_rel}" "${d_rel}" >> "${INPUT_MAP}"
            printf '%s\t%s\n' "${s_rel%.tex}" "${d_rel%.tex}" >> "${INPUT_MAP}"
            ;;
        manus/figs/srcs/*)
            s_rel="${s#manus/}"; d_rel="${d#manus/}"
            s_base="${s#manus/figs/srcs/}"; d_base="${d#manus/figs/srcs/}"
            printf '%s\t%s\t%s\n' "${s_rel}" "${d_rel}" "${isd}" >> "${GFX_MAP}"
            printf '%s\t%s\t%s\n' "${s_base}" "${d_base}" "${isd}" >> "${GFX_MAP}"
            if [[ "${isd}" == 0 && "${s_base}" == *.* ]]; then
                s_stem="${s_base%.*}"; d_stem="${d_base%.*}"
                if [[ "${s_stem}" != "${d_stem}" ]]; then
                    printf 'figs/srcs/%s\tfigs/srcs/%s\t0\n' "${s_stem}" "${d_stem}" >> "${GFX_MAP}"
                    printf '%s\t%s\t0\n' "${s_stem}" "${d_stem}" >> "${GFX_MAP}"
                fi
            fi
            ;;
    esac
done

for (( i = 0; i < ${#CHAPTER_STEM_OLD[@]}; i++ )); do
    printf '%s\t%s\n' "${CHAPTER_STEM_OLD[i]}" "${CHAPTER_STEM_NEW[i]}" >> "${HEADING_MAP}"
done

sort_map() {
    local f="$1"
    [[ -s "${f}" ]] || return 0
    LC_ALL=C awk -F '\t' '!seen[$1]++ { printf "%06d\t%s\n", length($1), $0 }' "${f}" | \
        LC_ALL=C sort -rn -k1,1 | LC_ALL=C cut -f2- > "${f}.sorted"
    mv -f "${f}.sorted" "${f}"
}
sort_map "${PATH_MAP}"
sort_map "${INPUT_MAP}"
sort_map "${GFX_MAP}"
sort_map "${HEADING_MAP}"

REWRITTEN=0
apply_rewrite() {
    local file="$1" out_tmp="$2"
    if ! cmp -s "${file}" "${out_tmp}"; then
        REWRITTEN=$((REWRITTEN + 1))
        if [[ "${DRY_RUN}" == true ]]; then
            printf '  rewrite  %s (dry-run)\n' "${file#"${ROOT_DIR}/"}"
        else
            mv -f "${out_tmp}" "${file}"
            printf '  rewrite  %s\n' "${file#"${ROOT_DIR}/"}"
        fi
    fi
    rm -f -- "${out_tmp}"
}

rewrite_tex_file() {
    local file="$1" do_inputs="$2" do_gfx="$3" tmp
    [[ -f "${file}" && -r "${file}" ]] || return 0
    tmp="$(mktemp "${TEMP_DIR}/tex.XXXXXX")"
    STORY_INMAP="${INPUT_MAP}" STORY_GFXMAP="${GFX_MAP}" \
    STORY_DO_IN="${do_inputs}" STORY_DO_GFX="${do_gfx}" LC_ALL=C awk '
        BEGIN {
            do_in = ENVIRON["STORY_DO_IN"] + 0
            do_gfx = ENVIRON["STORY_DO_GFX"] + 0
            n_gfx = 0
            if (do_in) {
                mf = ENVIRON["STORY_INMAP"]
                while ((getline l < mf) > 0) {
                    t = index(l, "\t"); if (!t) continue
                    in_map[substr(l, 1, t - 1)] = substr(l, t + 1)
                }
                close(mf)
            }
            if (do_gfx) {
                mf = ENVIRON["STORY_GFXMAP"]
                while ((getline l < mf) > 0) {
                    m = split(l, f, "\t")
                    if (m >= 3) {
                        gfx_old[++n_gfx] = f[1]; gfx_new[n_gfx] = f[2]; gfx_dir[n_gfx] = f[3] + 0
                    }
                }
                close(mf)
            }
        }
        function map_input_arg(arg,    pre, clean) {
            pre = ""; clean = arg
            if (substr(clean, 1, 2) == "./") { pre = "./"; clean = substr(clean, 3) }
            if (clean in in_map) return pre in_map[clean]
            return arg
        }
        function map_gfx_arg(arg,    pre, clean, i, o, n) {
            pre = ""; clean = arg
            if (substr(clean, 1, 2) == "./") { pre = "./"; clean = substr(clean, 3) }
            for (i = 1; i <= n_gfx; i++) {
                o = gfx_old[i]; n = gfx_new[i]
                if (clean == o) return pre n
                if (gfx_dir[i] && index(clean, o "/") == 1) {
                    return pre n substr(clean, length(o) + 1)
                }
            }
            return arg
        }
        {
            line = $0; cr = ""
            if (substr(line, length(line), 1) == "\r") { cr = "\r"; line = substr(line, 1, length(line) - 1) }
            if (line ~ /^[[:space:]]*%/) { print $0; next }

            out = ""; rest = line
            while (length(rest) > 0) {
                if (substr(rest, 1, 1) == "%") { out = out rest; break }
                if (match(rest, /(^|[^\\])(\\\\)*(%|\\(input|include|subfile)[[:space:]]*\{[^}]*\}|\\(includegraphics[*]?|thesislogo)([[:space:]]*\[([^]{}]|\{[^}]*\})*\])*[[:space:]]*\{[^}]*\})/)) {
                    pre = substr(rest, 1, RSTART - 1)
                    tok = substr(rest, RSTART, RLENGTH)
                    after = substr(rest, RSTART + RLENGTH)
                    if (substr(tok, length(tok), 1) == "%") {
                        out = out pre tok after
                        break
                    }
                    # Extract leading non-backslash/backslash prefix before \cmd.
                    cstart = index(tok, "\\")
                    while (substr(tok, cstart, 2) == "\\\\") cstart += 2
                    out = out pre substr(tok, 1, cstart - 1)
                    cmd = substr(tok, cstart)
                    match(cmd, /\{[^}]*\}$/)
                    prefix = substr(cmd, 1, RSTART)
                    inner = substr(cmd, RSTART + 1, RLENGTH - 2)
                    trimmed = inner; lead = ""; trail = ""
                    if (match(trimmed, /^[[:space:]]+/)) { lead = substr(trimmed, 1, RLENGTH); trimmed = substr(trimmed, RLENGTH + 1) }
                    if (match(trimmed, /[[:space:]]+$/)) { trail = substr(trimmed, RSTART); trimmed = substr(trimmed, 1, RSTART - 1) }
                    if (cmd ~ /^\\(includegraphics|thesislogo)/) {
                        if (do_gfx) trimmed = map_gfx_arg(trimmed)
                    } else {
                        if (do_in) trimmed = map_input_arg(trimmed)
                    }
                    out = out prefix lead trimmed trail "}"
                    rest = after
                } else {
                    out = out rest
                    break
                }
            }
            print out cr
        }
    ' "${file}" > "${tmp}"
    apply_rewrite "${file}" "${tmp}"
}

rewrite_md_file() {
    local file="$1" do_headings="$2" skip_ticked="$3" tmp
    [[ -f "${file}" && -r "${file}" ]] || return 0
    tmp="$(mktemp "${TEMP_DIR}/md.XXXXXX")"
    STORY_PMAP="${PATH_MAP}" STORY_HMAP="${HEADING_MAP}" \
    STORY_DO_H="${do_headings}" STORY_SKIP_TICKED="${skip_ticked}" LC_ALL=C awk '
        BEGIN {
            do_h = ENVIRON["STORY_DO_H"] + 0
            skip_t = ENVIRON["STORY_SKIP_TICKED"] + 0
            n_p = 0
            mf = ENVIRON["STORY_PMAP"]
            while ((getline l < mf) > 0) {
                m = split(l, f, "\t")
                if (m >= 3) { p_old[++n_p] = f[1]; p_new[n_p] = f[2]; p_dir[n_p] = f[3] + 0 }
            }
            close(mf)
            if (do_h) {
                hf = ENVIRON["STORY_HMAP"]
                while ((getline l < hf) > 0) {
                    t = index(l, "\t"); if (!t) continue
                    h_map[substr(l, 1, t - 1)] = substr(l, t + 1)
                }
                close(hf)
            }
        }
        function is_boundary_before(ch) {
            return (ch == "" || ch !~ /[A-Za-z0-9_.-]/)
        }
        function is_boundary_after(ch, isd) {
            if (ch == "") return 1
            if (isd && ch == "/") return 1
            return (ch !~ /[A-Za-z0-9_.\/-]/)
        }
        {
            line = $0; cr = ""
            if (substr(line, length(line), 1) == "\r") { cr = "\r"; line = substr(line, 1, length(line) - 1) }
            if (skip_t && line ~ /^[[:space:]]*-[[:space:]]*\[[xX]\]/) { print $0; next }

            if (do_h && match(line, /^###[[:space:]]+([0-9]{1,2}|[a-z])_[a-z][a-z0-9-]*[[:space:]]*$/)) {
                stem = line
                sub(/^###[[:space:]]+/, "", stem)
                sub(/[[:space:]]+$/, "", stem)
                if (stem in h_map) {
                    print "### " h_map[stem] cr
                    next
                }
            }

            out = ""; pos = 1; len = length(line)
            while (pos <= len) {
                best_pos = 0; best_idx = 0; best_len = 0
                rest = substr(line, pos)
                for (i = 1; i <= n_p; i++) {
                    o = p_old[i]
                    rel = index(rest, o)
                    if (!rel) continue
                    abs = pos + rel - 1
                    before = (abs > 1) ? substr(line, abs - 1, 1) : ""
                    after = (abs + length(o) <= len) ? substr(line, abs + length(o), 1) : ""
                    if (!is_boundary_before(before) || !is_boundary_after(after, p_dir[i])) continue
                    if (best_pos == 0 || abs < best_pos || (abs == best_pos && length(o) > best_len)) {
                        best_pos = abs; best_idx = i; best_len = length(o)
                    }
                }
                if (best_pos == 0) { out = out rest; break }
                out = out substr(line, pos, best_pos - pos) p_new[best_idx]
                pos = best_pos + best_len
            }
            print out cr
        }
    ' "${file}" > "${tmp}"
    apply_rewrite "${file}" "${tmp}"
}

if [[ -f "${MAIN_TEX}" ]]; then
    rewrite_tex_file "${MAIN_TEX}" 1 1
fi
if [[ -f degree/profile.tex ]]; then
    rewrite_tex_file degree/profile.tex 0 1
fi

for dir in manus/fronts manus/chaps manus/backs; do
    [[ -d "${dir}" ]] || continue
    for f in "${dir}"/*.tex; do
        [[ -f "${f}" ]] || continue
        rewrite_tex_file "${f}" 1 1
    done
done

if [[ -d manus/figs ]]; then
    for f in manus/figs/*.tex; do
        [[ -f "${f}" ]] || continue
        rewrite_tex_file "${f}" 0 1
    done
fi

if [[ -f notes/outline.md ]]; then
    rewrite_md_file notes/outline.md 1 0
fi
if [[ -d notes ]]; then
    for f in notes/*.md; do
        [[ -f "${f}" ]] || continue
        case "${f}" in
            notes/outline.md|notes/adopt.md) continue ;;
        esac
        rewrite_md_file "${f}" 0 0
    done
fi

if [[ -d tasks ]]; then
    for f in tasks/*.md; do
        [[ -f "${f}" ]] || continue
        [[ "${f}" != tasks/adopt.md ]] || continue
        rewrite_md_file "${f}" 0 1
    done
fi

for ledger in miles/*/response/ledger.md; do
    [[ -f "${ledger}" ]] || continue
    mdir="$(dirname -- "$(dirname -- "${ledger}")")"
    yml="${mdir}/milestone.yml"
    if [[ -f "${yml}" ]]; then
        mst="$(story_yml_value "${yml}" status C)"
        if [[ "${mst}" == completed || "${mst}" == cancelled ]]; then
            continue
        fi
    fi
    rewrite_md_file "${ledger}" 0 0
done

if [[ -f notes/refs/refs_index.md && -r notes/refs/refs_index.md ]]; then
    for (( i = 0; i < ${#MOVE_SRCS[@]}; i++ )); do
        if LC_ALL=C grep -qF -- "${MOVE_SRCS[i]}" notes/refs/refs_index.md; then
            log "NOTE: notes/refs/refs_index.md still references moved path(s) (e.g. ${MOVE_SRCS[i]}); run 'bash .agents/scripts/refs.sh --sync-index'."
            break
        fi
    done
fi

if [[ "${DRY_RUN}" == true ]]; then
    log "Dry run complete: ${#MOVE_SRCS[@]} move(s), ${REWRITTEN} file(s) would be rewritten."
else
    log "Done: ${#MOVE_SRCS[@]} move(s), ${REWRITTEN} file(s) rewritten."
fi
