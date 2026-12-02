#!/usr/bin/env bash
# Regression cases use recorder files and fixed timestamps; no TeX install is
# needed. A real build is covered separately by test_build.sh.
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
WORK_DIR="$(mktemp -d)"
trap 'chmod -R u+rwx "${WORK_DIR}"; rm -rf "${WORK_DIR}"' EXIT
CASE="${WORK_DIR}/thesis with spaces"
mkdir -p "${CASE}/execs/scpts" "${CASE}/manus/chaps" "${CASE}/degree" \
    "${CASE}/notes" "${CASE}/mates" "${CASE}/miles" "${CASE}/tasks" \
    "${CASE}/draft/.build" "${CASE}/shared"
cp "${ROOT_DIR}/execs/scpts/lint.sh" "${CASE}/execs/scpts/"
cp "${ROOT_DIR}/execs/scpts/inputs.sh" "${CASE}/execs/scpts/"
printf '#!/usr/bin/env bash\nexit 0\n' > "${CASE}/execs/scpts/fmt.sh"
printf '%% degree_level: master\n%% dissertation_language: en\n\\submissionstatement{Test}\n' > "${CASE}/degree/profile.tex"
printf 'STORY_MAIN="draft/main.tex"\n' > "${CASE}/.env"
printf '\\documentclass{article}\n\\begin{document}\nTest\n\\end{document}\n' > "${CASE}/draft/main.tex"
printf 'Included text.\n' > "${CASE}/shared/chapter.tex"
printf 'image fixture\n' > "${CASE}/shared/plot.png"
printf '@book{fixture, title={Fixture}}\n' > "${CASE}/shared/refs.bib"
printf '  "../shared/refs.bib" 0 1 hash ""\n' > "${CASE}/draft/.build/main.fdb_latexmk"
touch "${CASE}/draft/.build/main.log" "${CASE}/draft/.build/main.pdf"
mkdir -p "${WORK_DIR}/texmf-dist/pgf"
printf '\\def\\pgfexample{\\todo{system package macro}}\n' > "${WORK_DIR}/texmf-dist/pgf/pgfcore.code.tex"
touch -t 202001010000 "${WORK_DIR}/texmf-dist/pgf/pgfcore.code.tex"
printf 'PWD %s/draft\nINPUT main.tex\nINPUT ./main.tex\nINPUT ../shared/chapter.tex\nINPUT ../shared/plot.png\nINPUT %s/texmf-dist/pgf/pgfcore.code.tex\nINPUT .build/main.aux\nOUTPUT .build/main.aux\n' \
    "${CASE}" "${WORK_DIR}" > "${CASE}/draft/.build/main.fls"
FAILURES=0
fail() { printf 'FAIL  inputs: %s\n' "$*" >&2; FAILURES=$((FAILURES + 1)); }
old_sources() {
    touch -t 202001010000 "${CASE}/degree/profile.tex" "${CASE}/draft/main.tex" \
        "${CASE}/shared/chapter.tex" "${CASE}/shared/plot.png" "${CASE}/shared/refs.bib"
    touch -t 202001020000 "${CASE}/draft/.build/main.pdf"
}
lint_case() {
    RC=0
    (cd "${CASE}" && env -u STORY_MAIN bash execs/scpts/lint.sh --no-build) > "${WORK_DIR}/lint.log" 2>&1 || RC=$?
}
scan_case() {
    (cd "${CASE}" && env -u STORY_MAIN bash "${ROOT_DIR}/.agents/skills/story-flow-status/scripts/scan.sh") > "${WORK_DIR}/scan.log" 2>&1
}
expect() { grep -Fq -- "$2" "${WORK_DIR}/$1.log" || fail "$1 omitted $2"; }

old_sources
lint_case
[[ "${RC}" == 0 ]] || fail 'clean external entry (with system TeX Live .tex input) failed lint'
scan_case
expect scan 'build: current'
expect scan 'todo markers: 0'

# Both the entry point and an input outside its directory must be counted once.
printf '\\todo{entry gap}\n' >> "${CASE}/draft/main.tex"
printf '\\todo{dependency gap}\n' > "${CASE}/shared/chapter.tex"
old_sources
lint_case
[[ "${RC}" != 0 ]] || fail 'visible TODOs outside manus/ passed lint'
expect lint '2 visible \todo marker(s)'
scan_case
expect scan 'todo markers: 2'
ln -s chapter.tex "${CASE}/shared/alias.tex"
printf 'INPUT ../shared/alias.tex\n' >> "${CASE}/draft/.build/main.fls"
lint_case
expect lint '2 visible \todo marker(s)'
scan_case
expect scan 'todo markers: 2'
mkdir -p "${CASE}/shared/subdir"
ln -s ../shared/subdir "${CASE}/draft/linked"
printf 'INPUT linked/../chapter.tex\n' >> "${CASE}/draft/.build/main.fls"
lint_case
if grep -qF 'is missing' "${WORK_DIR}/lint.log"; then fail 'a symlink directory followed by .. resolved to the wrong parent'; fi
scan_case
grep -qxF 'todo markers: 2' "${WORK_DIR}/scan.log" || fail 'symlink/.. changed the source inventory'
# The CLI still overrides STORY_MAIN; aliases must not change the TODO count.
RC=0
(cd "${CASE}" && STORY_MAIN=nonexistent.tex bash execs/scpts/lint.sh --no-build --main draft/../draft/main.tex) > "${WORK_DIR}/override.log" 2>&1 || RC=$?
[[ "${RC}" == 1 ]] || fail '--main did not override STORY_MAIN'
expect override '2 visible \todo marker(s)'

for changed in draft/main.tex shared/chapter.tex shared/plot.png shared/refs.bib; do
    old_sources
    touch -t 202001030000 "${CASE}/${changed}"
    lint_case
    expect lint 'newer than the PDF'
    scan_case
    expect scan 'build: stale'
done

old_sources
rm "${CASE}/shared/plot.png"
lint_case
expect lint 'missing or unreadable'
scan_case
expect scan 'build: stale'
printf 'image fixture\n' > "${CASE}/shared/plot.png"
rm "${CASE}/shared/chapter.tex"
lint_case
expect lint 'is missing, so its \todo markers could not be checked'
scan_case
expect scan 'build: stale'
printf 'Included text.\n' > "${CASE}/shared/chapter.tex"
printf '\\documentclass{article}\n\\begin{document}\nTest\n\\end{document}\n' > "${CASE}/draft/main.tex"

# Without a recorder, the entry itself is still checked, but no complete check
# or current build may be claimed. A truncated recorder is equally unusable.
for record in absent truncated; do
    old_sources
    if [[ "${record}" == absent ]]; then
        rm "${CASE}/draft/.build/main.fls"
    else
        printf 'PWD %s/draft\n' "${CASE}" > "${CASE}/draft/.build/main.fls"
    fi
    lint_case
    [[ "${RC}" != 0 ]] || fail "${record} recorder passed lint"
    expect lint 'build input list'
    scan_case
    expect scan 'build: unknown'
done

(( FAILURES == 0 )) || exit 1
printf 'ok    external entry and recorded TeX inputs share TODO checks; entry, input, image and bibliography changes invalidate builds; aliases, missing inputs and recorders cannot look current\n'
