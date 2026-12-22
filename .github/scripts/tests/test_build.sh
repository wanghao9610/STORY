#!/usr/bin/env bash
# Real engine coverage, separate from the fast fixtures. All build products
# stay in a temporary clone of the starter; the working manuscript is untouched.
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
for tool in latexmk pdflatex xelatex pdfinfo pdftotext pdffonts; do
    command -v "${tool}" >/dev/null 2>&1 || { printf 'FAIL  build: install %s before this test\n' "${tool}" >&2; exit 1; }
done
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT
cp -R "${ROOT_DIR}/manus" "${ROOT_DIR}/degree" "${ROOT_DIR}/execs" "${WORK_DIR}/"
cp "${ROOT_DIR}/.latexindent.yaml" "${ROOT_DIR}/latexmkrc" "${WORK_DIR}/"
cd "${WORK_DIR}"

check_tex_log() {
    local label="$1" log="$2"
    if LC_ALL=C grep -a -Eq '^!|Missing character:|undefined references|undefined citations|(Citation|Reference) .* undefined|Label .* multiply defined|There were multiply-defined labels' "${log}"; then
        printf 'FAIL  build: %s has TeX errors, missing glyphs, multiply-defined labels, or unresolved references\n' "${label}" >&2
        LC_ALL=C grep -a -En '^!|Missing character:|undefined references|undefined citations|(Citation|Reference) .* undefined|Label .* multiply defined|There were multiply-defined labels' "${log}" | head -40 >&2 || true
        exit 1
    fi
}

check_pdffonts() {
    local label="$1" pdf="$2"
    command -v pdffonts >/dev/null 2>&1 || { printf 'FAIL  build: pdffonts missing when checking %s (%s)\n' "${label}" "${pdf}" >&2; exit 1; }
    local out counts total unembedded type3
    if ! out="$(LC_ALL=C pdffonts "${pdf}" 2>&1)"; then
        printf '%s\n' "${out}" >&2
        printf 'FAIL  build: pdffonts failed on %s (%s)\n' "${label}" "${pdf}" >&2
        exit 1
    fi
    counts="$(printf '%s\n' "${out}" | LC_ALL=C awk '
        NR <= 2 { next }
        NF >= 5 {
            total++
            emb_idx = 0
            if (($(NF - 4) == "yes" || $(NF - 4) == "no") && ($(NF - 3) == "yes" || $(NF - 3) == "no") && ($(NF - 2) == "yes" || $(NF - 2) == "no")) {
                emb_idx = NF - 4
            } else if (($(NF - 3) == "yes" || $(NF - 3) == "no") && ($(NF - 2) == "yes" || $(NF - 2) == "no") && ($(NF - 1) == "yes" || $(NF - 1) == "no")) {
                emb_idx = NF - 3
            }
            if (emb_idx > 0) {
                if ($(emb_idx) != "yes") unemb++
                if ((emb_idx >= 4 && $(emb_idx - 3) == "Type" && $(emb_idx - 2) == "3") ||
                    (emb_idx >= 3 && $(emb_idx - 2) == "Type" && $(emb_idx - 1) == "3") ||
                    (emb_idx >= 3 && $(emb_idx - 2) == "Type3")) {
                    type3++
                }
            } else {
                unemb++
            }
        }
        END { printf "%d %d %d\n", total + 0, unemb + 0, type3 + 0 }
    ')"
    read -r total unembedded type3 <<< "${counts:-0 0 0}"
    if (( total == 0 )); then
        printf '%s\n' "${out}" >&2
        printf 'FAIL  build: %s (%s) reported zero fonts in pdffonts\n' "${label}" "${pdf}" >&2
        exit 1
    fi
    if (( unembedded > 0 )); then
        printf '%s\n' "${out}" >&2
        printf 'FAIL  build: %s (%s) has %d non-embedded font(s)\n' "${label}" "${pdf}" "${unembedded}" >&2
        exit 1
    fi
    if (( type3 > 0 )); then
        printf '%s\n' "${out}" >&2
        printf 'FAIL  build: %s (%s) has %d Type 3 font(s)\n' "${label}" "${pdf}" "${type3}" >&2
        exit 1
    fi
}

# Write a minimal valid 1-page vector-only PDF (zero fonts, exact xref offsets)
# accepted cleanly by both pdfTeX and XeTeX/xdvipdfmx.
write_minimal_pdf() {
    local dest="$1"
    local hdr obj1 obj2 obj3 obj4 stream off1 off2 off3 off4 xref_off
    hdr=$'%PDF-1.4\n'
    stream=$'0.1 0.1 0.1 rg 0 0 120 40 re f\n'
    obj1=$'1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n'
    obj2=$'2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n'
    obj3=$'3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 120 40] /Resources << >> /Contents 4 0 R >>\nendobj\n'
    obj4="4 0 obj"$'\n'"<< /Length ${#stream} >>"$'\n'"stream"$'\n'"${stream}endstream"$'\n'"endobj"$'\n'
    off1=${#hdr}
    off2=$((off1 + ${#obj1}))
    off3=$((off2 + ${#obj2}))
    off4=$((off3 + ${#obj3}))
    xref_off=$((off4 + ${#obj4}))
    LC_ALL=C printf '%s%s%s%s%sxref\n0 5\n0000000000 65535 f \n%010d 00000 n \n%010d 00000 n \n%010d 00000 n \n%010d 00000 n \ntrailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n%d\n%s\n' \
        "${hdr}" "${obj1}" "${obj2}" "${obj3}" "${obj4}" \
        "${off1}" "${off2}" "${off3}" "${off4}" "${xref_off}" '%%EOF' > "${dest}"
}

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
    check_tex_log "${main}" "wkdrs/builds/${main}.log"
    if ! bash execs/scpts/lint.sh --no-build --main "manus/${main}.tex" > "${main}-lint.log" 2>&1; then
        cat "${main}-lint.log" >&2
        exit 1
    fi
    check_pdffonts "${main}" "wkdrs/builds/${main}.pdf"
    pages="$(pdfinfo "wkdrs/builds/${main}.pdf" | awk '/^Pages:/ {print $2}')"
    printf 'ok    real build: %s.pdf (%s pages), recorder, lint and embedded non-Type-3 fonts verified\n' "${main}" "${pages}"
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

# 1. story.cls options: letterpaper + 12pt + twoside,openright + pdftitle/pdfauthor
#    metadata + story.bst (@misc URL & arXiv dedup).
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
\documentclass[letterpaper,12pt,twoside,openright]{stys/story}
\usepackage{stys/story}
\input{../degree/profile_real}
\makeatletter
\ifnum\@ptsize=2\else\errmessage{12pt option did not set \@ptsize=2}\fi
\makeatother
\begin{document}
\hypersetup{pageanchor=false}
\maketitle
\hypersetup{pageanchor=true}
\frontmatter
\mainmatter
\chapter{One}\label{chap:one}
See \citet{web2026} and \citep{pre2026} in \chapref{chap:one}.
\bibliographystyle{stys/story}
\bibliography{bibs/bst_test}
\end{document}
TEX
run_fixture letter_bst manus/letter_bst.tex
check_tex_log letter_bst wkdrs/builds/letter_bst.log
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
check_pdffonts letter_bst wkdrs/builds/letter_bst.pdf
printf 'ok    real build: story.cls letterpaper/12pt/openright/PDF metadata and story.bst @misc URL & arXiv dedup verified\n'

# 1b. story.cls editorial options: 10pt override, \thesiscolor{blue},
#     \shorttitle running header, \thesislogo via \graphicspath{{figs/srcs/}},
#     algorithm + algpseudocode + \algref / \cref, and monochrome \cmark / \xmark.
mkdir -p manus/figs/srcs
write_minimal_pdf manus/figs/srcs/test_logo.pdf
cat > manus/editorial_alg.tex <<'TEX'
\documentclass[oneside,10pt]{stys/story}
\usepackage{stys/story}
\input{../degree/profile_real}
\thesiscolor{blue}
\shorttitle{Short Running Title}
\thesislogo[1.2cm]{test_logo}
\makeatletter
\ifnum\@ptsize=0\else\errmessage{10pt option did not set \@ptsize=0}\fi
\makeatother
\begin{document}
\hypersetup{pageanchor=false}
\maketitle
\hypersetup{pageanchor=true}
\frontmatter
\mainmatter
\chapter{Methods}\label{chap:methods}
\begin{algorithm}[htbp]
\caption{Demo Procedure}\label{alg:demo}
\begin{algorithmic}[1]
  \Require Input parameter $x$
  \Ensure Output value $y$
  \State Compute $y \gets x + 1$.\label{ln:step}
  \State \Return $y$
\end{algorithmic}
\end{algorithm}
\par Direct ref: \algref{alg:demo}.
\par Line ref: \algref{alg:demo}{ln:step}.
\par Clever ref: \cref{alg:demo}.
\par Status marks: \cmark{} and \xmark{}.
\newpage
Continuation page to exercise the oneside running header.
\end{document}
TEX
run_fixture editorial_alg manus/editorial_alg.tex
check_tex_log editorial_alg wkdrs/builds/editorial_alg.log
grep -qF 'figs/srcs/test_logo.pdf' wkdrs/builds/editorial_alg.fls || { cat wkdrs/builds/editorial_alg.fls >&2; printf 'FAIL  build: editorial_alg did not load figs/srcs/test_logo.pdf via \\thesislogo\n' >&2; exit 1; }
pdftotext wkdrs/builds/editorial_alg.pdf editorial_alg.txt
for expected in 'Short Running Title' 'Direct ref: Algorithm 1.1.' 'Line ref: Algorithm 1.1.1.' 'Clever ref: Algorithm 1.1.'; do
    grep -qF "${expected}" editorial_alg.txt || { cat editorial_alg.txt >&2; printf 'FAIL  build: editorial_alg output omitted %s\n' "${expected}" >&2; exit 1; }
done
check_pdffonts editorial_alg wkdrs/builds/editorial_alg.pdf
printf 'ok    real build: story.cls 10pt/\\thesiscolor/\\shorttitle/\\thesislogo/algorithm/\\algref/\\cmark/\\xmark verified\n'

# 1c. story.cls non-overriding oneside default and -usepretex twoside,openright override.
cat > manus/default_oneside.tex <<'TEX'
\documentclass{stys/story}
\usepackage{stys/story}
\makeatletter
\if@twoside\errmessage{stys/story should default to oneside}\fi
\if@openright\errmessage{stys/story should default to openany}\fi
\makeatother
\begin{document}
\chapter{Default Oneside}
Default layout body.
\end{document}
TEX
run_fixture default_oneside manus/default_oneside.tex
check_tex_log default_oneside wkdrs/builds/default_oneside.log

cat > manus/pretex_twoside.tex <<'TEX'
\documentclass{stys/story}
\usepackage{stys/story}
\makeatletter
\if@twoside\else\errmessage{PassOptionsToClass twoside did not activate twoside}\fi
\if@openright\else\errmessage{PassOptionsToClass openright did not activate openright}\fi
\makeatother
\begin{document}
\chapter{Pretex Twoside}
Double-sided override body.
\end{document}
TEX
run_fixture pretex_twoside manus/pretex_twoside.tex \
    --outdir wkdrs/builds/pretex_twoside \
    -usepretex='\PassOptionsToClass{twoside,openright}{stys/story}'
check_tex_log pretex_twoside wkdrs/builds/pretex_twoside/pretex_twoside.log
printf 'ok    real build: story.cls default oneside and -usepretex twoside,openright override verified\n'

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
check_tex_log nobib_opt wkdrs/builds/nobib_opt.log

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
check_tex_log authoryear_opt wkdrs/builds/authoryear_opt.log
pdftotext wkdrs/builds/authoryear_opt.pdf authoryear_opt.txt
grep -qF 'Researcher' authoryear_opt.txt || { cat authoryear_opt.txt >&2; printf 'FAIL  build: authoryear citation did not render author name\n' >&2; exit 1; }
if command -v kpsewhich >/dev/null 2>&1 && kpsewhich biblatex.sty >/dev/null 2>&1; then
    cat > manus/biblatex_opt.tex <<'TEX'
\documentclass[biblatex]{stys/story}
\usepackage{stys/story}
\usepackage[backend=bibtex,style=numeric]{biblatex}
\addbibresource{bibs/bst_test.bib}
\makeatletter
\@ifpackageloaded{natbib}{\errmessage{natbib should not load with biblatex}}{}
\@ifpackageloaded{biblatex}{}{\errmessage{biblatex did not load}}
\makeatother
\begin{document}
\chapter{BibLaTeX}
Clean handoff citing \autocite{web2026}.
\printbibliography
\end{document}
TEX
    run_fixture biblatex_opt manus/biblatex_opt.tex
    check_tex_log biblatex_opt wkdrs/builds/biblatex_opt.log
    pdftotext wkdrs/builds/biblatex_opt.pdf biblatex_opt.txt
    grep -qF 'Online Dataset Notes' biblatex_opt.txt || { cat biblatex_opt.txt >&2; printf 'FAIL  build: biblatex fixture did not render bibliography entry\n' >&2; exit 1; }
    check_pdffonts biblatex_opt wkdrs/builds/biblatex_opt.pdf
fi
printf 'ok    real build: story.cls nobib, authoryear, and biblatex options verified\n'

# 2b. story.cls en+cjk bilingual mode under XeLaTeX: English chapter prose plus
#     English and Chinese storyabstract / \storykeywords with embedded fonts.
cat > manus/en_cjk.tex <<'TEX'
% !TeX program = xelatex
\documentclass[oneside,cjk]{stys/story}
\usepackage{stys/story}
\input{../degree/profile_real}
\shorttitle{Bilingual Short Title}
\begin{document}
\hypersetup{pageanchor=false}
\maketitle
\hypersetup{pageanchor=true}
\frontmatter
\begin{storyabstract}[en]
English abstract summary for bilingual thesis mode.
\storykeywords[en]{Bilingual; Monograph}
\end{storyabstract}
\begin{storyabstract}[zh]
这是英文主文论文中的中文摘要测试内容。
\storykeywords[zh]{双语摘要；学位论文}
\end{storyabstract}
\mainmatter
\chapter{Introduction}\label{chap:en_cjk}
This chapter is typeset in English while supporting Chinese abstracts in \chapref{chap:en_cjk}.
\end{document}
TEX
run_fixture en_cjk manus/en_cjk.tex
grep -qF 'engine: xelatex' en_cjk-build.log || { cat en_cjk-build.log >&2; printf 'FAIL  build: en_cjk did not select xelatex from %% !TeX program\n' >&2; exit 1; }
check_tex_log en_cjk wkdrs/builds/en_cjk.log
pdftotext wkdrs/builds/en_cjk.pdf en_cjk.txt
for expected in 'Abstract' 'English abstract summary' 'Keywords:' '摘要' '这是英文主文论文中的中文摘要' '关键词：' '双语摘要' 'Chapter 1'; do
    grep -qF "${expected}" en_cjk.txt || { cat en_cjk.txt >&2; printf 'FAIL  build: en_cjk output omitted %s\n' "${expected}" >&2; exit 1; }
done
check_pdffonts en_cjk wkdrs/builds/en_cjk.pdf
printf 'ok    real build: story.cls en+cjk XeLaTeX bilingual abstracts and embedded fonts verified\n'

# 3. story.cls zh + default fontset + \thesiscolor/\shorttitle + Chinese cleveref
#    labels & conjunctions + Chinese algorithm & \algref.
cat > manus/zh_cref.tex <<'TEX'
% !TeX program = xelatex
\documentclass[oneside,zh]{stys/story}
\usepackage{stys/story}
\title{中文论文元数据}
\author{测试作者}
\thesiscolor{green}
\shorttitle{中文短标题}
\begin{document}
\chapter{绪论}\label{chap:c1}
\section{背景}\label{sec:s1}
\begin{algorithm}[htbp]
\caption{中文算法示例}\label{alg:zh}
\begin{algorithmic}[1]
  \Require 参数 $x$
  \Ensure 结果 $y$
  \State 计算 $y \gets x + 1$。\label{ln:zh1}
  \State \Return $y$
\end{algorithmic}
\end{algorithm}
\chapter{方法}\label{chap:c2}
\chapter{实验}\label{chap:c3}
参见 \chapref{chap:c1}、\cref{chap:c1,chap:c2} 以及 \crefrange{chap:c1}{chap:c3} 和 \cref{sec:s1}。

算法引用：\algref{alg:zh}；行号引用：\algref{alg:zh}{ln:zh1}；交叉引用：\cref{alg:zh}。
\newpage
分页正文用于验证中文页眉短标题。
\end{document}
TEX
run_fixture zh_cref manus/zh_cref.tex
check_tex_log zh_cref wkdrs/builds/zh_cref.log
pdftotext wkdrs/builds/zh_cref.pdf zh_cref.txt
for expected in '第一章' '第一章和第二章' '第一章至第三章' '第 1.1 节' '算法 1.1' '算法 1.1.1' '中文短标题'; do
    grep -qF "${expected}" zh_cref.txt || { cat zh_cref.txt >&2; printf 'FAIL  build: zh output omitted %s\n' "${expected}" >&2; exit 1; }
done
grep -Eq '算法 1\.1([^.0-9]|$)' zh_cref.txt || { cat zh_cref.txt >&2; printf 'FAIL  build: zh output omitted standalone 算法 1.1 reference\n' >&2; exit 1; }
check_pdffonts zh_cref wkdrs/builds/zh_cref.pdf
# The default is Yinshui where the installed ctex ships it, otherwise Fandol.
if [[ -n "$(kpsewhich ctex-fontset-yinshui.def || true)" ]]; then
    zh_fontset=yinshui zh_font=YinshuiSong
else
    zh_fontset=fandol zh_font=FandolSong
fi
grep -q "${zh_font}" <<< "$(pdffonts wkdrs/builds/zh_cref.pdf)" || { pdffonts wkdrs/builds/zh_cref.pdf >&2; printf 'FAIL  build: zh default fontset is not %s\n' "${zh_fontset}" >&2; exit 1; }
printf 'ok    real build: story.cls zh default fontset=%s, editorial macros, algorithm/\\algref, cleveref and embedded fonts verified\n' "${zh_fontset}"

# 3b. Fontset selection, on any TeX Live: stub fontsets beside the entry point
#     show that Yinshui is chosen when ctex has it and that fontset= still wins.
real_fontset="$(kpsewhich "ctex-fontset-${zh_fontset}.def")"
for name in yinshui storystub; do
    printf '\\typeout{STORY-FONTSET %s}\n\\input{%s}\n' "${name}" "${real_fontset}" > "manus/ctex-fontset-${name}.def"
done
for spec in 'fontset_default::yinshui' 'fontset_explicit:,fontset=storystub:storystub'; do
    IFS=':' read -r name option expected <<< "${spec}"
    printf '%% !TeX program = xelatex\n\\documentclass[oneside,zh%s]{stys/story}\n\\begin{document}\n字体集。\n\\end{document}\n' "${option}" > "manus/${name}.tex"
    run_fixture "${name}" "manus/${name}.tex"
    [[ "$(grep -a -o 'STORY-FONTSET [a-z]*' "wkdrs/builds/${name}.log" | sort -u)" == "STORY-FONTSET ${expected}" ]] || { grep -a 'STORY-FONTSET\|ctex-fontset' "wkdrs/builds/${name}.log" >&2; printf 'FAIL  build: %s did not load the %s fontset\n' "${name}" "${expected}" >&2; exit 1; }
done
rm -f manus/ctex-fontset-yinshui.def manus/ctex-fontset-storystub.def
printf 'ok    real build: story.cls prefers the yinshui fontset when available and keeps an explicit fontset=\n'

# 4. Institutional class swap: \documentclass{book} + \usepackage{stys/story}
#    + \input{../degree/profile} compiles cleanly with all fallback macros.
cat > manus/inst_swap.tex <<'TEX'
\documentclass{book}
\usepackage{stys/story}
\input{../degree/profile_real}
\thesiscolor{blue}
\shorttitle{Swapped Short}
\thesislogo{nonexistent_ok}
\thesislogo[1.2cm]{nonexistent_ok_opt}
\begin{document}
\chapter{Swapped Class}\label{chap:swap}
\section{Fallback Targets}\label{alg:s}
\begin{enumerate}
  \item First fallback step.\label{ln:s1}
\end{enumerate}
\parahead{Finding}
Reference via \chapref{chap:swap}, \algref{alg:s}, and \algref{alg:s}{ln:s1} (\cmark{} / \xmark{}) compiles cleanly with fallback macros.
\end{document}
TEX
run_fixture inst_swap manus/inst_swap.tex
check_tex_log inst_swap wkdrs/builds/inst_swap.log
pdftotext wkdrs/builds/inst_swap.pdf inst_swap.txt
grep -qF 'Chapter 1' inst_swap.txt || { cat inst_swap.txt >&2; printf 'FAIL  build: institutional swap fallback \\chapref did not render Chapter 1\n' >&2; exit 1; }
grep -Eq 'Algorithm 1\.1([^.0-9]|$)' inst_swap.txt || { cat inst_swap.txt >&2; printf 'FAIL  build: institutional swap fallback \\algref did not render Algorithm 1.1\n' >&2; exit 1; }
grep -qF 'Algorithm 1.1.1' inst_swap.txt || { cat inst_swap.txt >&2; printf 'FAIL  build: institutional swap fallback 2-arg \\algref did not render Algorithm 1.1.1\n' >&2; exit 1; }
printf 'ok    real build: institutional class swap (book + stys/story + degree/profile + all fallbacks) verified\n'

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
check_tex_log deck miles/def/materials/.build/deck.log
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
