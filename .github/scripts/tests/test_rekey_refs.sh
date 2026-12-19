#!/usr/bin/env bash
# Regression tests for .agents/scripts/rekey.sh and .agents/scripts/refs.sh.
# Runs entirely inside a temporary scratch git repo; no TeX install required.
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf -- "${WORK_DIR}"' EXIT

FAILURES=0
fail() {
    printf 'FAIL  rekey/refs: %s\n' "$*" >&2
    FAILURES=$((FAILURES + 1))
}

expect_file() {
    [[ -e "$1" ]] || fail "expected path to exist: $1"
}

refute_file() {
    [[ ! -e "$1" && ! -L "$1" ]] || fail "expected path to be absent: $1"
}

expect_grep() {
    local needle="$1" file="$2" desc="${3:-$2 missing $1}"
    grep -Fq -- "${needle}" "${file}" || {
        fail "${desc}"
        sed -n '1,120p' "${file}" >&2 || true
    }
}

refute_grep() {
    local needle="$1" file="$2" desc="${3:-$2 unexpectedly contains $1}"
    if grep -Fq -- "${needle}" "${file}"; then
        fail "${desc}"
        sed -n '1,120p' "${file}" >&2 || true
    fi
}

git_q() {
    git -c user.name=Test -c user.email=test@example.invalid \
        -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@" >/dev/null
}

# =============================================================================
# PART 1: .agents/scripts/rekey.sh
# =============================================================================
RK="${WORK_DIR}/rekey-repo"
mkdir -p "${RK}/.agents/scripts" "${RK}/execs/scpts" "${RK}/degree" \
    "${RK}/manus/fronts" "${RK}/manus/chaps" "${RK}/manus/backs" \
    "${RK}/manus/figs/srcs/02_arch" "${RK}/manus/tabs" \
    "${RK}/notes/refs" "${RK}/tasks" \
    "${RK}/miles/active-rev/response" "${RK}/miles/done-rev/response"
cp "${ROOT_DIR}/execs/scpts/inputs.sh" "${RK}/execs/scpts/"
cp "${ROOT_DIR}/.agents/scripts/rekey.sh" "${RK}/.agents/scripts/"

printf '%% degree_level: doctoral\n%% dissertation_language: en\n\\thesislogo{figs/srcs/0_emblem.pdf}\n' > "${RK}/degree/profile.tex"
cat > "${RK}/manus/main.tex" <<'TEX'
\documentclass{stys/story}
\graphicspath{{figs/srcs/}}
\thesislogo[1.4cm]{0_logo}
\begin{document}
\input{fronts/abstract}
\input{chaps/01_intro}
\input{chaps/02_method}
\input{chaps/03_eval}
\input{backs/a_proofs}
\end{document}
TEX
printf 'Abstract with \\input{figs/0_hero} and \\includegraphics{0_hero}.\n' > "${RK}/manus/fronts/abstract.tex"
printf '\\chapter{Intro}\n' > "${RK}/manus/chaps/01_intro.tex"
printf '\\chapter{Method}\n\\input{figs/02_arch}\n\\input{tabs/02_params}\n' > "${RK}/manus/chaps/02_method.tex"
printf '\\chapter{Eval}\n\\input{figs/03_curve}\n\\input{tabs/03_scores}\n' > "${RK}/manus/chaps/03_eval.tex"
printf '\\chapter{Proofs}\n\\input{tabs/a_lemmas}\n' > "${RK}/manus/backs/a_proofs.tex"
printf '\\includegraphics{figs/srcs/0_hero.pdf}\n' > "${RK}/manus/figs/0_hero.tex"
printf 'hero pdf' > "${RK}/manus/figs/srcs/0_hero.pdf"
printf 'logo pdf' > "${RK}/manus/figs/srcs/0_logo.pdf"
printf 'emblem pdf' > "${RK}/manus/figs/srcs/0_emblem.pdf"
printf '\\includegraphics{02_arch}\n\\includegraphics{figs/srcs/02_arch/layer.pdf}\n' > "${RK}/manus/figs/02_arch.tex"
printf 'arch pdf' > "${RK}/manus/figs/srcs/02_arch.pdf"
printf 'arch map' > "${RK}/manus/figs/srcs/02_arch.map.md"
printf 'layer pdf' > "${RK}/manus/figs/srcs/02_arch/layer.pdf"
printf '\\includegraphics{figs/srcs/03_curve.pdf}\n' > "${RK}/manus/figs/03_curve.tex"
printf 'curve pdf' > "${RK}/manus/figs/srcs/03_curve.pdf"
printf 'params table\n' > "${RK}/manus/tabs/02_params.tex"
printf 'scores table\n' > "${RK}/manus/tabs/03_scores.tex"
printf 'lemmas table\n' > "${RK}/manus/tabs/a_lemmas.tex"

cat > "${RK}/notes/outline.md" <<'MD'
# Outline

| Chapter | File | Status |
| --- | --- | --- |
| 1 | `manus/chaps/01_intro.tex` | ready |
| 2 | `manus/chaps/02_method.tex` | in-progress |
| 3 | `manus/chaps/03_eval.tex` | planned |
| A | `manus/backs/a_proofs.tex` | planned |

### 02_method
Uses `manus/figs/02_arch.tex` and `manus/tabs/02_params.tex`.

### 03_eval
Uses `manus/figs/03_curve.tex` and `manus/tabs/03_scores.tex`.
MD
cat > "${RK}/notes/claims.md" <<'MD'
| ID | Where | Status |
| --- | --- | --- |
| CLM-1 | `manus/chaps/02_method.tex` | drafted |
| CLM-2 | `manus/chaps/03_eval.tex` | drafted |
MD
printf 'Adopted original file `manus/chaps/02_method.tex`.\n' > "${RK}/notes/adopt.md"
printf '| Bibkey | Used in chapters |\n| --- | --- |\n| k1 | `manus/chaps/02_method.tex` |\n' > "${RK}/notes/refs/refs_index.md"
cat > "${RK}/tasks/rev_promises.md" <<'MD'
- [ ] Update `manus/chaps/02_method.tex` and `manus/figs/02_arch.tex`
- [x] Already closed edit in `manus/chaps/02_method.tex`
MD
printf -- '- [ ] Historical adopt note for `manus/chaps/02_method.tex`\n' > "${RK}/tasks/adopt.md"
printf 'kind: review\nstatus: active\n' > "${RK}/miles/active-rev/milestone.yml"
printf '| ID | Target | Disposition |\n| --- | --- | --- |\n| R1 | `manus/chaps/02_method.tex` | planned |\n' > "${RK}/miles/active-rev/response/ledger.md"
printf 'kind: proposal\nstatus: completed\n' > "${RK}/miles/done-rev/milestone.yml"
printf '| ID | Target | Disposition |\n| --- | --- | --- |\n| P1 | `manus/chaps/02_method.tex` | done |\n' > "${RK}/miles/done-rev/response/ledger.md"

git_q -C "${RK}" init
git_q -C "${RK}" add .agents execs degree manus notes tasks miles
git_q -C "${RK}" commit -m 'rekey fixture'

# 1a. --dry-run makes zero changes and reports planned operations.
(cd "${RK}" && bash .agents/scripts/rekey.sh --dry-run map 02=03 03=02) > "${WORK_DIR}/rk_dry.log" 2>&1 || fail 'rekey --dry-run failed'
expect_grep 'Dry run' "${WORK_DIR}/rk_dry.log" 'rekey --dry-run did not report dry run'
[[ -z "$(git -C "${RK}" status --porcelain)" ]] || fail 'rekey --dry-run mutated working tree'

# 1b. Overlapping swap map 02=03 03=02 without double-rewriting.
(cd "${RK}" && bash .agents/scripts/rekey.sh map 02=03 03=02) > "${WORK_DIR}/rk_swap.log" 2>&1 || {
    cat "${WORK_DIR}/rk_swap.log" >&2; fail 'rekey swap 02=03 03=02 failed'
}
expect_file "${RK}/manus/chaps/03_method.tex"
expect_file "${RK}/manus/chaps/02_eval.tex"
expect_file "${RK}/manus/figs/03_arch.tex"
expect_file "${RK}/manus/figs/srcs/03_arch.pdf"
expect_file "${RK}/manus/figs/srcs/03_arch.map.md"
expect_file "${RK}/manus/figs/srcs/03_arch/layer.pdf"
expect_file "${RK}/manus/figs/02_curve.tex"
expect_file "${RK}/manus/figs/srcs/02_curve.pdf"
expect_file "${RK}/manus/tabs/03_params.tex"
expect_file "${RK}/manus/tabs/02_scores.tex"
refute_file "${RK}/manus/chaps/02_method.tex"
refute_file "${RK}/manus/chaps/03_eval.tex"
refute_file "${RK}/manus/figs/srcs/02_arch"
expect_grep '\input{chaps/03_method}' "${RK}/manus/main.tex"
expect_grep '\input{chaps/02_eval}' "${RK}/manus/main.tex"
expect_grep '\input{figs/03_arch}' "${RK}/manus/chaps/03_method.tex"
expect_grep '\input{tabs/03_params}' "${RK}/manus/chaps/03_method.tex"
expect_grep '\includegraphics{03_arch}' "${RK}/manus/figs/03_arch.tex" 'bare graphicspath rewrite failed'
expect_grep '\includegraphics{figs/srcs/03_arch/layer.pdf}' "${RK}/manus/figs/03_arch.tex" 'figs/srcs subdir rewrite failed'
expect_grep '\input{figs/02_curve}' "${RK}/manus/chaps/02_eval.tex"
expect_grep '### 03_method' "${RK}/notes/outline.md"
expect_grep '### 02_eval' "${RK}/notes/outline.md"
expect_grep '`manus/chaps/03_method.tex`' "${RK}/notes/claims.md"
expect_grep '`manus/chaps/02_eval.tex`' "${RK}/notes/claims.md"
# Untouched historical files & ticked task lines & completed milestone ledger:
expect_grep '`manus/chaps/02_method.tex`' "${RK}/notes/adopt.md" 'rekey mutated notes/adopt.md'
expect_grep '`manus/chaps/02_method.tex`' "${RK}/tasks/adopt.md" 'rekey mutated tasks/adopt.md'
expect_grep '`manus/chaps/02_method.tex`' "${RK}/notes/refs/refs_index.md" 'rekey mutated refs_index.md directly'
expect_grep 'refs.sh --sync-index' "${WORK_DIR}/rk_swap.log" 'rekey omitted refs.sh --sync-index reminder'
expect_grep '- [ ] Update `manus/chaps/03_method.tex` and `manus/figs/03_arch.tex`' "${RK}/tasks/rev_promises.md"
expect_grep '- [x] Already closed edit in `manus/chaps/02_method.tex`' "${RK}/tasks/rev_promises.md" 'rekey rewrote ticked task line'
expect_grep '| R1 | `manus/chaps/03_method.tex` | planned |' "${RK}/miles/active-rev/response/ledger.md"
expect_grep '| P1 | `manus/chaps/02_method.tex` | done |' "${RK}/miles/done-rev/response/ledger.md" 'rekey mutated completed milestone ledger'

# 1c. Cascade map (02=03 03=04) + 1-digit to 2-digit front-matter widening (0=00).
git_q -C "${RK}" add -u
git_q -C "${RK}" add manus notes tasks miles
git_q -C "${RK}" commit -m 'after swap'
(cd "${RK}" && bash .agents/scripts/rekey.sh map 0=00 02=03 03=04) > "${WORK_DIR}/rk_cascade.log" 2>&1 || {
    cat "${WORK_DIR}/rk_cascade.log" >&2; fail 'rekey cascade + 0=00 widening failed'
}
expect_file "${RK}/manus/figs/00_hero.tex"
expect_file "${RK}/manus/figs/srcs/00_hero.pdf"
expect_file "${RK}/manus/figs/srcs/00_logo.pdf"
refute_file "${RK}/manus/figs/srcs/0_logo.pdf"
expect_file "${RK}/manus/figs/srcs/00_emblem.pdf"
refute_file "${RK}/manus/figs/srcs/0_emblem.pdf"
expect_file "${RK}/manus/chaps/03_eval.tex"
expect_file "${RK}/manus/chaps/04_method.tex"
expect_file "${RK}/manus/figs/srcs/04_arch/layer.pdf"
expect_grep '\input{figs/00_hero}' "${RK}/manus/fronts/abstract.tex"
expect_grep '\includegraphics{00_hero}' "${RK}/manus/fronts/abstract.tex"
expect_grep '\includegraphics{figs/srcs/00_hero.pdf}' "${RK}/manus/figs/00_hero.tex"
expect_grep '\thesislogo[1.4cm]{00_logo}' "${RK}/manus/main.tex" 'rekey did not rewrite \thesislogo target in manus/main.tex'
expect_grep '\thesislogo{figs/srcs/00_emblem.pdf}' "${RK}/degree/profile.tex" 'rekey did not rewrite \thesislogo target in degree/profile.tex'
expect_grep '\input{chaps/04_method}' "${RK}/manus/main.tex"
expect_grep '\input{chaps/03_eval}' "${RK}/manus/main.tex"

# 1d. Single-asset move (manus/figs/04_arch.tex -> manus/figs/04_pipeline.tex) & appendix key move (a -> b).
git_q -C "${RK}" add -u
git_q -C "${RK}" add manus notes tasks miles
git_q -C "${RK}" commit -m 'after cascade'
(cd "${RK}" && bash .agents/scripts/rekey.sh move manus/figs/04_arch.tex manus/figs/04_pipeline.tex) > "${WORK_DIR}/rk_asset.log" 2>&1 || {
    cat "${WORK_DIR}/rk_asset.log" >&2; fail 'rekey single figure move failed'
}
expect_file "${RK}/manus/figs/04_pipeline.tex"
expect_file "${RK}/manus/figs/srcs/04_pipeline.pdf"
expect_file "${RK}/manus/figs/srcs/04_pipeline.map.md"
expect_file "${RK}/manus/figs/srcs/04_pipeline/layer.pdf"
expect_grep '\input{figs/04_pipeline}' "${RK}/manus/chaps/04_method.tex"
expect_grep '\includegraphics{04_pipeline}' "${RK}/manus/figs/04_pipeline.tex"
expect_grep '\includegraphics{figs/srcs/04_pipeline/layer.pdf}' "${RK}/manus/figs/04_pipeline.tex"

(cd "${RK}" && bash .agents/scripts/rekey.sh move a b) > "${WORK_DIR}/rk_app.log" 2>&1 || {
    cat "${WORK_DIR}/rk_app.log" >&2; fail 'rekey appendix a->b failed'
}
expect_file "${RK}/manus/backs/b_proofs.tex"
expect_file "${RK}/manus/tabs/b_lemmas.tex"
expect_grep '\input{backs/b_proofs}' "${RK}/manus/main.tex"
expect_grep '\input{tabs/b_lemmas}' "${RK}/manus/backs/b_proofs.tex"

# =============================================================================
# PART 2: .agents/scripts/refs.sh
# =============================================================================
RF="${WORK_DIR}/refs-repo"
mkdir -p "${RF}/.agents/scripts" "${RF}/execs/scpts" "${RF}/degree" \
    "${RF}/manus/chaps" "${RF}/manus/bibs" "${RF}/notes/refs" "${RF}/tasks" \
    "${RF}/wkdrs/builds"
cp "${ROOT_DIR}/execs/scpts/inputs.sh" "${RF}/execs/scpts/"
cp "${ROOT_DIR}/.agents/scripts/refs.sh" "${RF}/.agents/scripts/"

printf '%% degree_level: doctoral\n%% dissertation_language: en\n' > "${RF}/degree/profile.tex"
cat > "${RF}/manus/main.tex" <<'TEX'
\documentclass{stys/story}
\begin{document}
\input{chaps/01_intro}
\input{chaps/02_method}
\end{document}
TEX
cat > "${RF}/manus/chaps/01_intro.tex" <<'TEX'
\chapter{Introduction}
See \cite{wang2024}, \citep[see][p.~2]{wang2024b,missing2026}, and \url{https://example.org/a%20b} with \cite{dup2024a}.
% \cite{commented2026}
Ignore \verb|\cite{verb2026}|.
\begin{verbatim}
\cite{inverbatim2026}
\end{verbatim}
TEX
cat > "${RF}/manus/chaps/02_method.tex" <<'TEX'
\chapter{Method}
We build on \citet{wang2024} and \cite{dup2024b}.
TEX
cat > "${RF}/manus/bibs/reference.bib" <<'BIB'
@article{wang2024,
  author = {Wang, A.},
  title  = {Primary Work},
  year   = {2024},
  doi    = {10.1000/primary}
}
@article{wang2024b,
  author = {Wang, A.},
  title  = {Follow-up Work},
  year   = {2024},
  doi    = {10.1000/followup}
}
@article{dup2024a, author={Doe, J.}, title={Dup A}, year={2024}, doi={https://doi.org/10.1000/SHARED}}
@article{dup2024b, author={Doe, J.}, title={Dup B}, year={2024}, doi={10.1000/shared}}
@article{unused2023,
  author = {Unused, U.},
  title  = {Never Cited},
  year   = {2023}
}
BIB
# Canonical Bibkey header with empty middle columns (tests IFS=\037 non-collapse)
# and intentionally drifted Used in chapters.
cat > "${RF}/notes/refs/refs_index.md" <<'MD'
# References Index

| Bibkey | Year | Venue | Verification status | Used in chapters | Notes |
| --- | --- | --- | --- | --- | --- |
| wang2024 | 2024 | | content-verified | 01 | Primary |
| wang2024b | 2024 | | metadata-verified | | Follow-up |
| dup2024a | 2024 | | metadata-verified | 01 | Dup A |
| dup2024b | 2024 | | metadata-verified | 02 | Dup B |
MD
printf '# Reading Note\n- Bibkey: wang2024\n- Summary: Primary paper.\n' > "${RF}/notes/refs/wang2024.md"
printf '# Reading Note\n- Bibkey: wang2024b\n- Summary: Follow-up paper.\n' > "${RF}/notes/refs/wang2024b.md"
cat > "${RF}/tasks/audits.md" <<'MD'
## Citations
- [ ] Re-verify wang2024 citation page number (also wang2024b)
- [x] Already verified wang2024 old note
MD
cat > "${RF}/tasks/rev_promises.md" <<'MD'
- [ ] Expand discussion of wang2024 vs wang2024b
- [x] Closed wang2024 formatting note
MD
printf 'PWD %s/manus\nINPUT main.tex\nINPUT chaps/01_intro.tex\nINPUT chaps/02_method.tex\n' "${RF}" > "${RF}/wkdrs/builds/main.fls"

# 2a. --scan checks comments/\verb/verbatim skip, missing/unused/missing-notes/dup-DOI/drift.
(cd "${RF}" && bash .agents/scripts/refs.sh --scan) > "${WORK_DIR}/rf_scan.log" 2>&1 || fail 'refs --scan failed'
expect_grep 'cited_keys: 5' "${WORK_DIR}/rf_scan.log"
expect_grep 'missing_from_bib: missing2026' "${WORK_DIR}/rf_scan.log"
expect_grep 'unused_in_manus: unused2023' "${WORK_DIR}/rf_scan.log"
expect_grep 'duplicate_dois: 10.1000/shared (dup2024a, dup2024b)' "${WORK_DIR}/rf_scan.log"
expect_grep 'missing_reading_notes: dup2024a, dup2024b, missing2026' "${WORK_DIR}/rf_scan.log"
expect_grep 'drift wang2024: recorded=01 actual=manus/chaps/01_intro.tex, manus/chaps/02_method.tex' "${WORK_DIR}/rf_scan.log"
expect_grep 'drift wang2024b: recorded=none actual=manus/chaps/01_intro.tex' "${WORK_DIR}/rf_scan.log"
refute_grep 'commented2026' "${WORK_DIR}/rf_scan.log"
refute_grep 'verb2026' "${WORK_DIR}/rf_scan.log"
refute_grep 'inverbatim2026' "${WORK_DIR}/rf_scan.log"

# 2b. --sync-index updates Used in chapters deterministically while preserving empty middle columns.
(cd "${RF}" && bash .agents/scripts/refs.sh --sync-index) > "${WORK_DIR}/rf_sync.log" 2>&1 || fail 'refs --sync-index failed'
expect_grep '| wang2024 | 2024 | | content-verified | manus/chaps/01_intro.tex, manus/chaps/02_method.tex | Primary |' "${RF}/notes/refs/refs_index.md"
expect_grep '| wang2024b | 2024 | | metadata-verified | manus/chaps/01_intro.tex | Follow-up |' "${RF}/notes/refs/refs_index.md"
(cd "${RF}" && bash .agents/scripts/refs.sh --scan) > "${WORK_DIR}/rf_scan2.log" 2>&1 || fail 'refs --scan after sync failed'
expect_grep 'used_in_chapters_drift: 0' "${WORK_DIR}/rf_scan2.log"

# 2c. --rename refuses collision with an existing key.
rc=0
(cd "${RF}" && bash .agents/scripts/refs.sh --rename wang2024 wang2024b) > "${WORK_DIR}/rf_collide.log" 2>&1 || rc=$?
[[ "${rc}" -ne 0 ]] || fail 'refs --rename allowed colliding target key'
expect_grep 'already exists' "${WORK_DIR}/rf_collide.log"

# 2d. --rename wang2024 -> smith2024 respects whole-key boundaries (preserves wang2024b,
#     comments, \verb, and ticked - [x] task lines) and moves notes/refs/wang2024.md.
(cd "${RF}" && bash .agents/scripts/refs.sh --rename wang2024 smith2024) > "${WORK_DIR}/rf_rename.log" 2>&1 || {
    cat "${WORK_DIR}/rf_rename.log" >&2; fail 'refs --rename wang2024 smith2024 failed'
}
expect_grep '\cite{smith2024}' "${RF}/manus/chaps/01_intro.tex"
expect_grep 'wang2024b' "${RF}/manus/chaps/01_intro.tex" 'refs --rename corrupted wang2024b'
expect_grep '\citet{smith2024}' "${RF}/manus/chaps/02_method.tex"
expect_grep '@article{smith2024,' "${RF}/manus/bibs/reference.bib"
expect_grep '@article{wang2024b,' "${RF}/manus/bibs/reference.bib"
expect_grep '| smith2024 | 2024 | | content-verified | manus/chaps/01_intro.tex, manus/chaps/02_method.tex | Primary |' "${RF}/notes/refs/refs_index.md"
expect_grep '| wang2024b | 2024 | | metadata-verified | manus/chaps/01_intro.tex | Follow-up |' "${RF}/notes/refs/refs_index.md"
expect_file "${RF}/notes/refs/smith2024.md"
refute_file "${RF}/notes/refs/wang2024.md"
expect_grep '- Bibkey: smith2024' "${RF}/notes/refs/smith2024.md"
expect_grep '- [ ] Re-verify smith2024 citation page number (also wang2024b)' "${RF}/tasks/audits.md"
expect_grep '- [x] Already verified wang2024 old note' "${RF}/tasks/audits.md" 'refs --rename modified ticked audit line'
expect_grep '- [ ] Expand discussion of smith2024 vs wang2024b' "${RF}/tasks/rev_promises.md"
expect_grep '- [x] Closed wang2024 formatting note' "${RF}/tasks/rev_promises.md" 'refs --rename modified ticked promise line'

(( FAILURES == 0 )) || exit 1
printf 'ok    rekey.sh (dry-run, swap, cascade, 0=00 widening, figs/srcs dir & bare graphicspath, single-asset/appendix moves, untouched adopt/ticked/completed files) and refs.sh (--scan, single-line DOI dedup, --sync-index, boundary-safe --rename & collision guard) all verified\n'
