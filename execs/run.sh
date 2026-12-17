#!/usr/bin/env bash
set -euo pipefail

EXEC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "${EXEC_DIR}/.." && pwd -P)"
ENV_FILE="${ROOT_DIR}/.env"
CLI_MAIN=""
CLI_OUTDIR=""
CLI_ENGINE=""

if [[ -r "${EXEC_DIR}/scpts/inputs.sh" ]]; then
    # shellcheck source=execs/scpts/inputs.sh
    source "${EXEC_DIR}/scpts/inputs.sh"
fi

log() { printf '[STORY run] %s\n' "$*"; }
fail() { printf '[STORY run] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    printf '%s\n' \
        'Usage: bash execs/run.sh [--main FILE.tex] [--outdir DIR] [--engine ENGINE] [latexmk args...]' \
        '' \
        'Builds the entry point selected by --main, STORY_MAIN, or manus/main.tex' \
        'out-of-tree in wkdrs/builds/; an entry point outside manus/ builds into a' \
        '.build/ directory beside it, which git ignores. Engine priority: --engine,' \
        'environment LATEX_ENGINE, then % !TeX [TS-]program (winning over .env' \
        'LATEX_ENGINE when --main selects a non-default entry point such as a' \
        'defense deck), .env LATEX_ENGINE, and finally pdflatex.' \
        '' \
        'Clean and info flags (-c, -C, -v) pass through to latexmk without' \
        'requiring a built PDF.'
}

while (( $# > 0 )); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --main)
            (( $# >= 2 )) || fail '--main requires a .tex path.'
            CLI_MAIN="$2"; shift 2 ;;
        --main=*)
            CLI_MAIN="${1#*=}"
            [[ -n "${CLI_MAIN}" ]] || fail '--main requires a .tex path.'
            shift ;;
        --outdir)
            (( $# >= 2 )) || fail '--outdir requires a directory.'
            CLI_OUTDIR="$2"; shift 2 ;;
        --outdir=*)
            CLI_OUTDIR="${1#*=}"
            [[ -n "${CLI_OUTDIR}" ]] || fail '--outdir requires a directory.'
            shift ;;
        --engine)
            (( $# >= 2 )) || fail '--engine requires an engine name (pdflatex, xelatex, or lualatex).'
            CLI_ENGINE="$2"; shift 2 ;;
        --engine=*)
            CLI_ENGINE="${1#*=}"
            [[ -n "${CLI_ENGINE}" ]] || fail '--engine requires an engine name (pdflatex, xelatex, or lualatex).'
            shift ;;
        *) break ;;
    esac
done

command -v latexmk >/dev/null 2>&1 || fail 'latexmk not found; install TeX Live or MacTeX.'

# Classify pass-through clean/version flags so they do not fail on a missing PDF.
IS_INFO_ONLY=false
IS_CLEAN=false
for arg in ${1+"$@"}; do
    case "${arg}" in
        -v|-version|--version|-commands|-showextraoptions) IS_INFO_ONLY=true ;;
        -c|-C|-CA) IS_CLEAN=true ;;
    esac
done

if [[ "${IS_INFO_ONLY}" == true ]]; then
    exec latexmk ${1+"$@"}
fi

story_resolve_main_and_build "${ROOT_DIR}" "${CLI_MAIN}" "${CLI_OUTDIR}"
MAIN_TEX="${STORY_MAIN_TEX}"
MAIN_DIR="${STORY_MAIN_DIR}"
MAIN_BASE="${STORY_MAIN_BASE}"
BUILD_DIR="${STORY_BUILD_DIR}"

[[ -f "${MAIN_TEX}" ]] || fail "Entry point not found: ${MAIN_TEX}"

detect_magic_engine() {
    LC_ALL=C awk '
        NR == 1 { sub(/^\357\273\277/, "") }
        NR > 20 { exit }
        {
            line = $0
            sub(/\r$/, "", line)
            low = tolower(line)
            if (low ~ /^[[:space:]]*%[[:space:]]*!tex[[:space:]]+(ts-)?program[[:space:]]*=[[:space:]]*(pdflatex|xelatex|lualatex)[[:space:]]*$/) {
                sub(/^[[:space:]]*%[[:space:]]*!tex[[:space:]]+(ts-)?program[[:space:]]*=[[:space:]]*/, "", low)
                sub(/[[:space:]]*$/, "", low)
                print low
                exit
            }
        }
    ' "$1"
}

ENV_VAR_ENGINE="${LATEX_ENGINE:-}"
DOTENV_ENGINE="$(story_env_value LATEX_ENGINE "${ENV_FILE}")"
MAGIC_ENGINE="$(detect_magic_engine "${MAIN_TEX}")"

if [[ -n "${CLI_ENGINE}" ]]; then
    LATEX_ENGINE="${CLI_ENGINE}"
elif [[ -n "${ENV_VAR_ENGINE}" ]]; then
    LATEX_ENGINE="${ENV_VAR_ENGINE}"
elif [[ "${STORY_MAIN_EXPLICIT}" == true && "${STORY_MAIN_IS_DEFAULT}" == false ]]; then
    LATEX_ENGINE="${MAGIC_ENGINE:-${DOTENV_ENGINE}}"
else
    LATEX_ENGINE="${DOTENV_ENGINE:-${MAGIC_ENGINE}}"
fi
LATEX_ENGINE="${LATEX_ENGINE:-pdflatex}"
LATEX_ENGINE="$(printf '%s' "${LATEX_ENGINE}" | LC_ALL=C tr '[:upper:]' '[:lower:]')"

case "${LATEX_ENGINE}" in
    pdflatex) ENGINE_FLAG='-pdf' ;;
    xelatex)  ENGINE_FLAG='-xelatex' ;;
    lualatex) ENGINE_FLAG='-lualatex' ;;
    *) fail "Unsupported LATEX_ENGINE '${LATEX_ENGINE}'; expected pdflatex, xelatex, or lualatex." ;;
esac

if [[ "${IS_CLEAN}" == false ]]; then
    command -v "${LATEX_ENGINE}" >/dev/null 2>&1 || \
        fail "${LATEX_ENGINE} not found on PATH; install TeX Live or MacTeX (or pass --engine)."
fi

mkdir -p "${BUILD_DIR}"
# wkdrs/ is ignored by the repository's .gitignore; a .build/ beside an entry
# point elsewhere (a defense deck, an adopted draft) is not, so it ignores
# itself and a directory-scoped git add cannot stage the PDF and aux files.
if [[ "${BUILD_DIR}" == "${MAIN_DIR}/.build" && ! -e "${BUILD_DIR}/.gitignore" ]]; then
    printf '*\n' > "${BUILD_DIR}/.gitignore"
fi

# Recursive TEXINPUTS/BSTINPUTS so external entries (such as a defense deck)
# find local files ('.:'), \usepackage{stys/story} via manus/, and shared styles
# under manus/stys//, while trailing ':' keeps kpathsea defaults.
if [[ "${MAIN_DIR}" == "${ROOT_DIR}/manus" ]]; then
    export TEXINPUTS=".:${MAIN_DIR}/stys//:${TEXINPUTS:-}:"
    export BSTINPUTS=".:${MAIN_DIR}/stys//:${BSTINPUTS:-}:"
else
    export TEXINPUTS=".:${MAIN_DIR}/stys//:${ROOT_DIR}/manus:${ROOT_DIR}/manus/stys//:${TEXINPUTS:-}:"
    export BSTINPUTS=".:${MAIN_DIR}/stys//:${ROOT_DIR}/manus:${ROOT_DIR}/manus/stys//:${BSTINPUTS:-}:"
fi

log "Main: ${MAIN_TEX}; engine: ${LATEX_ENGINE}; output: ${BUILD_DIR}"

LATEXMK_RC_ARGS=()
if [[ -f "${ROOT_DIR}/latexmkrc" ]]; then
    LATEXMK_RC_ARGS=(-r "${ROOT_DIR}/latexmkrc")
fi

FAILED_MARKER="${BUILD_DIR}/${MAIN_BASE}.failed"

if [[ "${IS_CLEAN}" == true ]]; then
    latexmk ${LATEXMK_RC_ARGS[@]+"${LATEXMK_RC_ARGS[@]}"} -cd -outdir="${BUILD_DIR}" ${1+"$@"} "${MAIN_TEX}" \
        || fail "latexmk clean failed for ${MAIN_TEX}."
    rm -f "${FAILED_MARKER}"
    log "Cleaned ${BUILD_DIR} for ${MAIN_BASE}."
    exit 0
fi

# A failed build leaves <main>.failed beside its log: a BibTeX/Biber error can
# keep the previous PDF and a clean .log, and lint.sh --no-build reads this
# marker rather than mistake that PDF for a finished build. Any successful run
# (clean included) removes it.
if ! latexmk ${LATEXMK_RC_ARGS[@]+"${LATEXMK_RC_ARGS[@]}"} "${ENGINE_FLAG}" \
        -file-line-error -interaction=nonstopmode -halt-on-error -recorder -cd \
        -outdir="${BUILD_DIR}" ${1+"$@"} "${MAIN_TEX}"; then
    : > "${FAILED_MARKER}"
    BLG_FILE="${BUILD_DIR}/${MAIN_BASE}.blg"
    if [[ -f "${BLG_FILE}" ]] && LC_ALL=C grep -Eqi \
        'There (was|were) [0-9]+ error message|^ERROR -|ERRORS: [1-9]|I found no \\citation|I found no \\bibdata|I couldn'\''t open database|I couldn'\''t open style' \
        "${BLG_FILE}"; then
        fail "latexmk failed; inspect ${BUILD_DIR}/${MAIN_BASE}.log and ${BLG_FILE} (bibliography tool reported errors)."
    fi
    fail "latexmk failed; inspect ${BUILD_DIR}/${MAIN_BASE}.log."
fi

PDF_FILE="${BUILD_DIR}/${MAIN_BASE}.pdf"
if [[ ! -f "${PDF_FILE}" ]]; then
    : > "${FAILED_MARKER}"
    fail "latexmk completed without ${PDF_FILE}."
fi
rm -f "${FAILED_MARKER}"
if command -v pdfinfo >/dev/null 2>&1; then
    PAGES="$(LC_ALL=C pdfinfo "${PDF_FILE}" 2>/dev/null | LC_ALL=C awk '/^Pages:/ {print $2}' || true)"
    log "Built ${PDF_FILE} (${PAGES:-?} pages)"
else
    log "Built ${PDF_FILE} (install pdfinfo for a page count)"
fi
