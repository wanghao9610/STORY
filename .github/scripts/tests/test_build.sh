#!/usr/bin/env bash
# Real engine coverage, separate from the fast fixtures. All build products
# stay in a temporary clone of the starter; the working manuscript is untouched.
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
for tool in latexmk pdflatex xelatex pdfinfo pdftotext; do
    command -v "${tool}" >/dev/null 2>&1 || { printf 'FAIL  build: install %s before this test\n' "${tool}" >&2; exit 1; }
done
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT
cp -R "${ROOT_DIR}/manus" "${ROOT_DIR}/degree" "${ROOT_DIR}/execs" "${WORK_DIR}/"
cp "${ROOT_DIR}/.latexindent.yaml" "${ROOT_DIR}/latexmkrc" "${WORK_DIR}/"
cd "${WORK_DIR}"
for main in main main-zh; do
    if ! env -u STORY_MAIN -u LATEX_ENGINE bash execs/run.sh --main "manus/${main}.tex" > "${main}-build.log" 2>&1; then
        tail -80 "${main}-build.log" >&2
        exit 1
    fi
    [[ -s "wkdrs/builds/${main}.fls" ]] || { printf 'FAIL  build: no recorder for %s\n' "${main}" >&2; exit 1; }
    if [[ "${main}" == main ]]; then
        rm "wkdrs/builds/${main}.fls"
        # Exercise the recovery command printed for old or cleaned builds.
        if ! env -u LATEX_ENGINE bash execs/run.sh --main "manus/${main}.tex" -g > recovery.log 2>&1; then
            cat recovery.log >&2
            exit 1
        fi
        [[ -s "wkdrs/builds/${main}.fls" ]] || { printf 'FAIL  build: forced rebuild did not restore the recorder\n' >&2; exit 1; }
    fi
    if grep -Eq '^!|Missing character:|undefined references|Citation .* undefined' "wkdrs/builds/${main}.log"; then
        printf 'FAIL  build: %s has TeX errors, missing glyphs or unresolved references\n' "${main}" >&2
        exit 1
    fi
    if ! bash execs/scpts/lint.sh --no-build --main "manus/${main}.tex" > "${main}-lint.log" 2>&1; then
        cat "${main}-lint.log" >&2
        exit 1
    fi
    pages="$(pdfinfo "wkdrs/builds/${main}.pdf" | awk '/^Pages:/ {print $2}')"
    printf 'ok    real build: %s.pdf (%s pages), recorder and lint verified\n' "${main}" "${pages}"
done

# Helper for additional real-engine template & external-entry tests.
run_fixture() {
    local name="$1" tex="$2"
    shift 2
    if ! env -u STORY_MAIN -u LATEX_ENGINE bash execs/run.sh --main "${tex}" "$@" > "${name}-build.log" 2>&1; then
        printf 'FAIL  build: fixture %s failed to compile\n' "${name}" >&2
        tail -80 "${name}-build.log" >&2
        exit 1
    fi
}

# 1. story.cls options: letterpaper + twoside,openright + pdftitle/pdfauthor
#    metadata + authoryear citations + story.bst (@misc URL & arXiv dedup).
cat > degree/profile_real.tex <<'TEX'
% degree_level: doctoral
% dissertation_language: en
\title{Metadata Title Test}
\author{Alice Researcher}
\university{Example University}
\department{Computer Science}
\submissionstatement{A dissertation submitted for the degree of}
\degree{Doctor of Philosophy}
\advisor{Prof. Advisor}
\graduationdate{2026}
\copyrightyear{2026}
TEX
cat > manus/bibs/bst_test.bib <<'BIB'
@misc{web2026,
  author = {Alice Researcher},
  title  = {Online Dataset Notes},
  year   = {2026},
  url    = {https://example.org/dataset-notes}
}
@unpublished{pre2026,
  author        = {Bob Scientist},
  title         = {Duplicate Prefix Preprint},
  year          = {2026},
  archiveprefix = {arXiv},
  eprint        = {arXiv:2401.12345}
}
BIB
cat > manus/letter_bst.tex <<'TEX'
\documentclass[letterpaper,twoside,openright]{stys/story}
\usepackage{stys/story}
\input{../degree/profile_real}
\begin{document}
\frontmatter
\maketitle
\mainmatter
\chapter{One}\label{chap:one}
See \citet{web2026} and \citep{pre2026} in \chapref{chap:one}.
\bibliographystyle{stys/story}
\bibliography{bibs/bst_test}
\end{document}
TEX
run_fixture letter_bst manus/letter_bst.tex
pdfinfo wkdrs/builds/letter_bst.pdf > letter_bst.info
grep -qF '612 x 792 pts' letter_bst.info || { cat letter_bst.info >&2; printf 'FAIL  build: letterpaper did not produce 612 x 792 pts\n' >&2; exit 1; }
grep -Eq '^Title:[[:space:]]*Metadata Title Test$' letter_bst.info || { cat letter_bst.info >&2; printf 'FAIL  build: pdftitle metadata missing\n' >&2; exit 1; }
grep -Eq '^Author:[[:space:]]*Alice Researcher$' letter_bst.info || { cat letter_bst.info >&2; printf 'FAIL  build: pdfauthor metadata missing\n' >&2; exit 1; }
pdftotext wkdrs/builds/letter_bst.pdf letter_bst.txt
grep -qF 'https://example.org/dataset-notes' wkdrs/builds/letter_bst.bbl || { cat wkdrs/builds/letter_bst.bbl >&2; printf 'FAIL  build: story.bst dropped @misc URL in .bbl\n' >&2; exit 1; }
grep -qF 'https://example.org/' letter_bst.txt && grep -qF 'dataset-notes' letter_bst.txt || { cat letter_bst.txt >&2; printf 'FAIL  build: story.bst dropped @misc URL in PDF\n' >&2; exit 1; }
grep -qF 'arXiv:2401.12345' letter_bst.txt || { cat letter_bst.txt >&2; printf 'FAIL  build: story.bst omitted arXiv eprint\n' >&2; exit 1; }
if grep -qF 'arXiv:arXiv:' wkdrs/builds/letter_bst.bbl || grep -qF 'arXiv:arXiv:' letter_bst.txt; then
    cat letter_bst.txt >&2
    printf 'FAIL  build: story.bst produced duplicate arXiv:arXiv: prefix\n' >&2
    exit 1
fi
printf 'ok    real build: story.cls letterpaper/openright/PDF metadata and story.bst @misc URL & arXiv dedup verified\n'

# 2. story.cls nobib (verifying natbib is not loaded) and authoryear options.
cat > manus/nobib_opt.tex <<'TEX'
\documentclass[nobib]{stys/story}
\usepackage{stys/story}
\makeatletter
\@ifpackageloaded{natbib}{\errmessage{natbib should not load with nobib}}{}
\makeatother
\begin{document}
\chapter{NoBib}\label{chap:nb}
Text referencing \chapref{chap:nb}.
\end{document}
TEX
run_fixture nobib_opt manus/nobib_opt.tex

cat > manus/authoryear_opt.tex <<'TEX'
\documentclass[authoryear]{stys/story}
\usepackage{stys/story}
\begin{document}
\chapter{AuthorYear}
See \citet{web2026}.
\bibliographystyle{plainnat}
\bibliography{bibs/bst_test}
\end{document}
TEX
run_fixture authoryear_opt manus/authoryear_opt.tex
pdftotext wkdrs/builds/authoryear_opt.pdf authoryear_opt.txt
grep -qF 'Researcher' authoryear_opt.txt || { cat authoryear_opt.txt >&2; printf 'FAIL  build: authoryear citation did not render author name\n' >&2; exit 1; }
if command -v kpsewhich >/dev/null 2>&1 && kpsewhich biblatex.sty >/dev/null 2>&1; then
    cat > manus/biblatex_opt.tex <<'TEX'
\documentclass[biblatex]{stys/story}
\usepackage{stys/story}
\makeatletter
\@ifpackageloaded{natbib}{\errmessage{natbib should not load with biblatex}}{}
\makeatother
\begin{document}
\chapter{BibLaTeX}
Clean handoff.
\end{document}
TEX
    run_fixture biblatex_opt manus/biblatex_opt.tex
fi
printf 'ok    real build: story.cls nobib and authoryear options verified\n'

# 3. story.cls zh + fontset=fandol + Chinese cleveref labels & conjunctions.
cat > manus/zh_cref.tex <<'TEX'
% !TeX program = xelatex
\documentclass[zh,fontset=fandol]{stys/story}
\usepackage{stys/story}
\title{中文论文元数据}
\author{测试作者}
\begin{document}
\chapter{绪论}\label{chap:c1}
\section{背景}\label{sec:s1}
\chapter{方法}\label{chap:c2}
\chapter{实验}\label{chap:c3}
参见 \chapref{chap:c1}、\cref{chap:c1,chap:c2} 以及 \crefrange{chap:c1}{chap:c3} 和 \cref{sec:s1}。
\end{document}
TEX
run_fixture zh_cref manus/zh_cref.tex
if grep -Eq '^!|Missing character:' wkdrs/builds/zh_cref.log; then
    printf 'FAIL  build: zh_cref had TeX errors or missing characters\n' >&2
    exit 1
fi
pdftotext wkdrs/builds/zh_cref.pdf zh_cref.txt
for expected in '第 一 章' '第 一 章和第 二 章' '第 一 章至第 三 章' '第 1.1 节'; do
    grep -qF "${expected}" zh_cref.txt || { cat zh_cref.txt >&2; printf 'FAIL  build: zh cleveref output omitted %s\n' "${expected}" >&2; exit 1; }
done
printf 'ok    real build: story.cls zh fontset=fandol and Chinese cleveref labels/conjunctions verified\n'

# 4. Institutional class swap: \documentclass{book} + \usepackage{stys/story}
#    + \input{../degree/profile} compiles cleanly without story.cls.
cat > manus/inst_swap.tex <<'TEX'
\documentclass{book}
\usepackage{stys/story}
\input{../degree/profile_real}
\begin{document}
\chapter{Swapped Class}\label{chap:swap}
\parahead{Finding}
Reference via \chapref{chap:swap} compiles cleanly with fallback macros.
\end{document}
TEX
run_fixture inst_swap manus/inst_swap.tex
pdftotext wkdrs/builds/inst_swap.pdf inst_swap.txt
grep -qF 'Chapter 1' inst_swap.txt || { cat inst_swap.txt >&2; printf 'FAIL  build: institutional swap fallback \\chapref did not render Chapter 1\n' >&2; exit 1; }
printf 'ok    real build: institutional class swap (book + stys/story + degree/profile) verified\n'

# 5. External defense deck under miles/def/materials/ with % !TeX program = xelatex
#    overriding .env LATEX_ENGINE=pdflatex and recursive TEXINPUTS finding stys/story.
mkdir -p miles/def/materials
printf 'LATEX_ENGINE=pdflatex\n' > .env
DECK_CLASS=article
if command -v kpsewhich >/dev/null 2>&1 && kpsewhich beamer.cls >/dev/null 2>&1; then
    DECK_CLASS=beamer
fi
if [[ "${DECK_CLASS}" == beamer ]]; then
    cat > miles/def/materials/deck.tex <<'TEX'
% !TeX program = xelatex
\documentclass{beamer}
\usepackage{stys/story}
\begin{document}
\begin{frame}{Defense Overview}
\parahead{Result} Clean beamer compile with recursive TEXINPUTS.
\end{frame}
\end{document}
TEX
else
    cat > miles/def/materials/deck.tex <<'TEX'
% !TeX program = xelatex
\documentclass{article}
\usepackage{stys/story}
\begin{document}
\parahead{Result} Clean external deck compile with recursive TEXINPUTS.
\end{document}
TEX
fi
if ! env -u STORY_MAIN -u LATEX_ENGINE bash execs/run.sh --main miles/def/materials/deck.tex > deck-build.log 2>&1; then
    tail -80 deck-build.log >&2
    printf 'FAIL  build: external defense deck failed to compile\n' >&2
    exit 1
fi
grep -qF 'engine: xelatex' deck-build.log || { cat deck-build.log >&2; printf 'FAIL  build: external deck did not override .env LATEX_ENGINE with %% !TeX program\n' >&2; exit 1; }
[[ -s miles/def/materials/.build/deck.pdf ]] || { printf 'FAIL  build: external deck PDF missing\n' >&2; exit 1; }
rm -f .env
printf 'ok    real build: external defense deck (%s + stys/story + %% !TeX program override) verified\n' "${DECK_CLASS}"

# A real directory-outside-manus input must be detected from the generated
# recorder, including when the PDF itself typesets the TODO successfully.
mkdir -p draft shared
cat > draft/main.tex <<'TEX'
\documentclass{article}
\newcommand{\todo}[1]{TODO: #1}
\begin{document}
\input{../shared/chapter}
\end{document}
TEX
printf '\\todo{unresolved evidence}\n' > shared/chapter.tex
if ! env -u LATEX_ENGINE bash execs/run.sh --main draft/main.tex > external-build.log 2>&1; then
    cat external-build.log >&2
    exit 1
fi
pdftotext draft/.build/main.pdf external.txt
grep -qF 'TODO: unresolved evidence' external.txt
rc=0
bash execs/scpts/lint.sh --no-build --main draft/main.tex > external-lint.log 2>&1 || rc=$?
if [[ "${rc}" != 1 ]] || ! grep -qF '1 visible \todo marker(s)' external-lint.log; then
    printf 'FAIL  build: a visible TODO in a real external input escaped lint\n' >&2
    cat external-lint.log >&2
    exit 1
fi
printf 'ok    real external-entry PDF contains a TODO and lint rejects its recorded input\n'

# 6. Real .failed marker lifecycle (BibTeX error with clean TeX .log, recovery on rebuild, and -C clean).
cp manus/bibs/bst_test.bib bst_test.bib.bak
cat > manus/failed_marker.tex <<'TEX'
\documentclass{stys/story}
\usepackage{stys/story}
\begin{document}
\chapter{Marker}
See \cite{web2026}.
\bibliographystyle{stys/story}
\bibliography{bibs/bst_test}
\end{document}
TEX
run_fixture failed_marker manus/failed_marker.tex
[[ ! -e wkdrs/builds/failed_marker.failed ]] || { printf 'FAIL  build: clean build left .failed marker behind\n' >&2; exit 1; }
bash execs/scpts/lint.sh --no-build --main manus/failed_marker.tex > marker-clean-lint.log 2>&1 || {
    cat marker-clean-lint.log >&2
    printf 'FAIL  build: clean failed_marker fixture did not pass lint --no-build\n' >&2
    exit 1
}
# Corrupt the bibliography so BibTeX fails on rebuild while leaving the prior PDF
# and a TeX .log with no '^!' error line.
printf '@misc{broken_entry\n  author = {Missing Comma\n' > manus/bibs/bst_test.bib
rc=0
env -u STORY_MAIN -u LATEX_ENGINE bash execs/run.sh --main manus/failed_marker.tex > marker-fail-build.log 2>&1 || rc=$?
[[ "${rc}" -ne 0 ]] || { printf 'FAIL  build: broken .bib did not fail execs/run.sh\n' >&2; exit 1; }
[[ -f wkdrs/builds/failed_marker.failed ]] || { printf 'FAIL  build: failed execs/run.sh did not write failed_marker.failed\n' >&2; exit 1; }
rc=0
bash execs/scpts/lint.sh --no-build --main manus/failed_marker.tex > marker-fail-lint.log 2>&1 || rc=$?
if [[ "${rc}" != 1 ]] || ! grep -qF 'the last build failed' marker-fail-lint.log; then
    cat marker-fail-lint.log >&2
    printf 'FAIL  build: lint --no-build did not hard-fail on failed_marker.failed (exit %s)\n' "${rc}" >&2
    exit 1
fi
cp bst_test.bib.bak manus/bibs/bst_test.bib
run_fixture failed_marker_recover manus/failed_marker.tex
[[ ! -e wkdrs/builds/failed_marker.failed ]] || { printf 'FAIL  build: successful rebuild did not remove failed_marker.failed\n' >&2; exit 1; }
bash execs/scpts/lint.sh --no-build --main manus/failed_marker.tex > marker-recover-lint.log 2>&1 || {
    cat marker-recover-lint.log >&2
    printf 'FAIL  build: recovered failed_marker fixture failed lint --no-build\n' >&2
    exit 1
}
: > wkdrs/builds/failed_marker.failed
env -u STORY_MAIN -u LATEX_ENGINE bash execs/run.sh --main manus/failed_marker.tex -C > marker-clean.log 2>&1 || {
    cat marker-clean.log >&2
    printf 'FAIL  build: run.sh -C failed\n' >&2
    exit 1
}
[[ ! -e wkdrs/builds/failed_marker.failed ]] || { printf 'FAIL  build: run.sh -C did not remove failed_marker.failed\n' >&2; exit 1; }
printf 'ok    real build: .failed marker written on BibTeX fail, caught by lint --no-build, cleared on rebuild and -C clean\n'
