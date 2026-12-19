#!/usr/bin/env bash
# Regression cases use recorder files and fixed timestamps; no TeX install is
# needed. A real build is covered separately by test_build.sh.
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
WORK_DIR="$(mktemp -d)"
trap 'chmod -R u+rwx "${WORK_DIR}" 2>/dev/null || true; rm -rf "${WORK_DIR}"' EXIT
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
    (cd "${CASE}" && env -u STORY_MAIN bash "${ROOT_DIR}/.agents/skills/story-flow-status/scripts/scan.sh" "$@") > "${WORK_DIR}/scan.log" 2>&1
}
expect() { grep -Fq -- "$2" "${WORK_DIR}/$1.log" || fail "$1 omitted $2"; }

old_sources
lint_case
[[ "${RC}" == 0 ]] || fail 'clean external entry (with system TeX Live .tex input) failed lint'
scan_case
expect scan 'build: current'
expect scan 'todo markers: 0'

# A .failed marker beside an external entry's PDF/log causes lint --no-build
# to hard-fail even when .log has no '^!' line and PDF mtime is fresh.
: > "${CASE}/draft/.build/main.failed"
lint_case
[[ "${RC}" != 0 ]] || fail 'external entry .failed marker passed lint --no-build'
expect lint 'the last build failed'
rm -f "${CASE}/draft/.build/main.failed"
lint_case
[[ "${RC}" == 0 ]] || fail 'removing external entry .failed marker did not restore clean lint'

# Unwired files (such as an unused manus/main-zh.tex or an unwired chapter)
# newer than the PDF must NOT wedge build: stale when .fls is valid.
printf '%% unwired Chinese starter\n' > "${CASE}/manus/main-zh.tex"
printf 'Unwired draft text.\n' > "${CASE}/manus/chaps/01_unwired.tex"
touch -t 202001050000 "${CASE}/manus/main-zh.tex" "${CASE}/manus/chaps/01_unwired.tex"
lint_case
[[ "${RC}" == 0 ]] || fail 'unwired manus/ files newer than PDF failed lint'
scan_case
expect scan 'build: current'
rm -f "${CASE}/manus/main-zh.tex" "${CASE}/manus/chaps/01_unwired.tex"

# Unwired retired chapters (Status == retired in notes/outline.md) are excluded
# from STORY_TEX_PATHS so their stale \todo markers do not block Gate 1.
printf 'Old draft with \\todo{retired gap}.\n' > "${CASE}/manus/chaps/09_old.tex"
cat > "${CASE}/notes/outline.md" <<'MD'
## Chapters
| Chapter | File | Purpose | Contributions | Claims | Status |
| --- | --- | --- | --- | --- | --- |
| 9 | `manus/chaps/09_old.tex` | Retired draft | none | none | retired |
MD
old_sources
lint_case
[[ "${RC}" == 0 ]] || fail 'unwired retired chapter \todo blocked lint'
scan_case
expect scan 'todo markers: 0'
rm -f "${CASE}/manus/chaps/09_old.tex" "${CASE}/notes/outline.md"

# Broken symlink under manus/ is recorded in STORY_BROKEN_SYMLINKS and caught
# by both lint.sh and scan.sh (not silently dropped).
ln -s /nonexistent/broken.tex "${CASE}/manus/chaps/08_broken.tex"
old_sources
lint_case
[[ "${RC}" != 0 ]] || fail 'broken symlink under manus/ passed lint'
expect lint 'manus/chaps/08_broken.tex is a broken symlink'
scan_case
expect scan 'manus/chaps/08_broken.tex'
rm -f "${CASE}/manus/chaps/08_broken.tex"

# Both the entry point and an input outside its directory must be counted once.
printf '\\todo{entry gap}\n' >> "${CASE}/draft/main.tex"
printf '\\todo{dependency gap}\n' > "${CASE}/shared/chapter.tex"
old_sources
lint_case
[[ "${RC}" != 0 ]] || fail 'visible TODOs outside manus/ passed lint'
expect lint '2 visible \todo marker(s)'
scan_case
expect scan 'todo markers: 2'
ln -s chapter.tex "${CASE}/shared/z_alias.tex"
printf 'INPUT ../shared/z_alias.tex\n' >> "${CASE}/draft/.build/main.fls"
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
    expect lint "${changed}"
    scan_case
    expect scan 'build: stale'
done

old_sources
rm "${CASE}/shared/plot.png"
lint_case
expect lint 'missing or unreadable'
expect lint 'shared/plot.png'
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

# scan.sh degree_level reporting (bachelor, unset, invalid), zero-unchecked-row
# requirements/advisory counting under --verbose (no double "0\n0" or arithmetic
# error), and unreadable file handling.
printf '%% degree_level: bachelor\n%% dissertation_language: en\n\\submissionstatement{Test}\n' > "${CASE}/degree/profile.tex"
printf -- '- [x] All requirement rows resolved\n' > "${CASE}/degree/requirements.md"
printf -- '- [x] All advisory prose tasks resolved\n' > "${CASE}/tasks/prose.md"
scan_case --verbose
grep -qxF 'degree-level: bachelor' "${WORK_DIR}/scan.log" || fail 'scan did not report bachelor degree-level'
grep -qxF 'unresolved requirement rows: 0' "${WORK_DIR}/scan.log" || fail 'scan did not report single-line unresolved requirement rows: 0'
grep -qxF 'advisory open tasks (tasks/prose.md): 0' "${WORK_DIR}/scan.log" || fail 'scan did not report single-line advisory open tasks: 0'
if grep -qxF '0' "${WORK_DIR}/scan.log"; then fail 'scan emitted stray bare "0" line from grep -c fallback'; fi
if grep -Fq 'syntax error' "${WORK_DIR}/scan.log"; then fail 'scan emitted arithmetic syntax error on 0 advisory tasks'; fi

printf '%% degree_level:\n%% dissertation_language: en\n\\submissionstatement{Test}\n' > "${CASE}/degree/profile.tex"
scan_case
expect scan 'degree-level: unknown (set degree_level to bachelor, master, or doctoral in degree/profile.tex)'

printf '%% degree_level: postdoc\n%% dissertation_language: en\n\\submissionstatement{Test}\n' > "${CASE}/degree/profile.tex"
scan_case
expect scan 'degree-level: invalid (postdoc; expected bachelor, master, or doctoral)'

chmod 000 "${CASE}/degree/requirements.md" "${CASE}/tasks/prose.md"
if [[ ! -r "${CASE}/degree/requirements.md" ]]; then
    scan_case --verbose
    expect scan 'unresolved requirement rows: unknown (degree/requirements.md cannot be read)'
    expect scan 'advisory open tasks (tasks/prose.md): unknown (unreadable)'
    if grep -Fq 'syntax error' "${WORK_DIR}/scan.log"; then fail 'scan emitted arithmetic syntax error on unreadable tasks/prose.md'; fi
fi
chmod 644 "${CASE}/degree/requirements.md" "${CASE}/tasks/prose.md"
rm -f "${CASE}/degree/requirements.md" "${CASE}/tasks/prose.md"
printf '%% degree_level: master\n%% dissertation_language: en\n\\submissionstatement{Test}\n' > "${CASE}/degree/profile.tex"

# Direct unit tests for shared helpers in execs/scpts/inputs.sh.
# shellcheck source=execs/scpts/inputs.sh
source "${ROOT_DIR}/execs/scpts/inputs.sh"

# story_env_value: BOM, non-UTF-8 comment, spaces after =, inline #, matched quotes.
printf '\357\273\277# Th\350se\nexport STORY_MAIN=  "manus/main-zh.tex"  # inline comment\nFOO= bar # baz\nQUOTED="a # b" # tail\nURL=https://example.org/p#sec # note\n' > "${WORK_DIR}/u.env"
[[ "$(story_env_value STORY_MAIN "${WORK_DIR}/u.env")" == "manus/main-zh.tex" ]] || fail 'story_env_value quoted + inline comment'
[[ "$(story_env_value FOO "${WORK_DIR}/u.env")" == "bar" ]] || fail 'story_env_value space after = + comment'
[[ "$(story_env_value QUOTED "${WORK_DIR}/u.env")" == "a # b" ]] || fail 'story_env_value hash inside quotes'
[[ "$(story_env_value URL "${WORK_DIR}/u.env")" == "https://example.org/p#sec" ]] || fail 'story_env_value URL fragment hash'

# story_profile_value: BOM, full-width space U+3000, multi-word/commented invalid vs unset.
printf '\357\273\277%% degree_level: master\343\200\200\n%% dissertation_language: en # comment\n%% thesis_type:\n' > "${WORK_DIR}/u_profile.tex"
[[ "$(story_profile_value degree_level "${WORK_DIR}/u_profile.tex")" == "master" ]] || fail 'story_profile_value UTF-8 BOM + full-width space'
[[ "$(story_profile_value dissertation_language "${WORK_DIR}/u_profile.tex")" == "en # comment" ]] || fail 'story_profile_value preserves commented invalid value'
[[ "$(story_profile_value thesis_type "${WORK_DIR}/u_profile.tex")" == "" ]] || fail 'story_profile_value unset returns empty'

# story_yml_value: stops at closing --- in Markdown frontmatter; reads full pure YAML; BOM & leading ws.
cat > "${WORK_DIR}/u_story.md" <<'MD'
---
status: discovery
updated: 2026-01-01
---

# Story body

Once ready, flip to:
status: finalized
MD
[[ "$(story_yml_value "${WORK_DIR}/u_story.md" status C)" == "discovery" ]] || fail 'story_yml_value let Markdown prose hijack frontmatter'
printf '\357\273\277  kind: defense # active\n  requirements_source: "https://uni.edu/rules#p2" # note\n' > "${WORK_DIR}/u_mile.yml"
[[ "$(story_yml_value "${WORK_DIR}/u_mile.yml" kind C)" == "defense" ]] || fail 'story_yml_value BOM + leading whitespace'
[[ "$(story_yml_value "${WORK_DIR}/u_mile.yml" requirements_source C)" == "https://uni.edu/rules#p2" ]] || fail 'story_yml_value quoted URL hash'

# STORY_TODO_AWK: optional args, \\todo{} non-match, verbatim/lstlisting/minted skip, \url{%20} preservation.
cat > "${WORK_DIR}/u_todos.tex" <<'TEX'
Line break \\todo{not a todo}
Real \todo{one} and \todo[inline]{two} and \todo[opt={a [b] c}]{three}
See \url{https://example.com/a%20b} and \todo{four}
\begin{verbatim}
\todo{in verbatim}
\end{verbatim}
\begin{lstlisting}
\todo{in lstlisting}
\end{lstlisting}
\begin{minted}{python}
\todo{in minted}
\end{minted}
\todo[inline]%
{five}
TEX
[[ "$(LC_ALL=C awk "${STORY_TEX_AWK}${STORY_TODO_AWK}" "${WORK_DIR}/u_todos.tex")" == "5" ]] || fail 'STORY_TODO_AWK optional args / verbatim / \\todo / \\url edge cases'

(( FAILURES == 0 )) || exit 1
printf 'ok    external entry, unwired non-staleness, retired exclusion, broken symlinks, recorder freshness, shared env/profile/yml helpers, and TODO_AWK edge cases all verified\n'
