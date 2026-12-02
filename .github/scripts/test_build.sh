#!/usr/bin/env bash
# Real engine coverage, separate from the fast fixtures. All build products
# stay in a temporary clone of the starter; the working manuscript is untouched.
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
for tool in latexmk pdflatex xelatex pdfinfo pdftotext; do
    command -v "${tool}" >/dev/null 2>&1 || { printf 'FAIL  build: install %s before this test\n' "${tool}" >&2; exit 1; }
done
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT
cp -R "${ROOT_DIR}/manus" "${ROOT_DIR}/degree" "${ROOT_DIR}/execs" "${WORK_DIR}/"
cp "${ROOT_DIR}/.latexindent.yaml" "${WORK_DIR}/"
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
