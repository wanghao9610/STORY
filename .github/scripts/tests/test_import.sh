#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
WORK_DIR="$(mktemp -d)"
trap 'chmod -R u+rwx "${WORK_DIR}" 2>/dev/null || true; rm -rf "${WORK_DIR}"' EXIT

mkdir -p "${WORK_DIR}/thesis/execs/scpts" "${WORK_DIR}/research/results/.hidden"
cp "${ROOT_DIR}/execs/scpts/import.sh" "${ROOT_DIR}/execs/scpts/inputs.sh" "${WORK_DIR}/thesis/execs/scpts/"
printf '# Result\nupdated: 2026-04-10\r\nFixture.\n' > "${WORK_DIR}/research/results/result.md"
printf 'hidden artifact\n' > "${WORK_DIR}/research/results/.hidden/skip.md"
printf 'k\tv\n1\t2\n' > "${WORK_DIR}/research/results/table.tsv"
printf 'plain note\n' > "${WORK_DIR}/research/results/summary.txt"
git -C "${WORK_DIR}/research" init -q

# 1. Unborn source repository records source-commit: n/a, skips hidden subdirs,
#    imports expanded generic formats (.tsv/.txt), and prints per-file added lines.
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research > "${WORK_DIR}/import.log"
if ! grep -qxF -- '- source-commit: n/a' "${WORK_DIR}/thesis/mates/MANIFEST.md" || \
    ! grep -qxF -- '- source-stamp: 2026-04-10' "${WORK_DIR}/thesis/mates/MANIFEST.md" || \
    ! grep -qxF -- '- source-stamp: n/a' "${WORK_DIR}/thesis/mates/MANIFEST.md" || \
    grep -qE '^(HEAD|n/a-dirty)$' "${WORK_DIR}/thesis/mates/MANIFEST.md"; then
    printf 'FAIL  import: expected source-commit: n/a and source-stamp: 2026-04-10 / n/a in MANIFEST.md\n' >&2
    cat "${WORK_DIR}/thesis/mates/MANIFEST.md" >&2
    exit 1
fi
if [[ -e "${WORK_DIR}/thesis/mates/research/results/.hidden/skip.md" ]]; then
    printf 'FAIL  import: files inside hidden subdirectories must not be imported\n' >&2
    exit 1
fi
for expected in 'added     results/result.md' 'added     results/table.tsv' 'added     results/summary.txt'; do
    grep -qF -- "${expected}" "${WORK_DIR}/import.log" || {
        printf 'FAIL  import: missing per-file output %s\n' "${expected}" >&2
        cat "${WORK_DIR}/import.log" >&2
        exit 1
    }
done

# 2. Chinese filenames under a UTF-8 locale stay distinct in MANIFEST.md and keep
#    their own curated covers: lines across re-imports; RESEARCH_HOME stores portable paths.
UTF8_LOCALE="$(locale -a 2>/dev/null | grep -Eix 'c\.utf-?8|en_us\.utf-?8' | head -n 1 || true)"
printf '# Fig 1\nData one.\n' > "${WORK_DIR}/research/results/图一.md"
printf '# Fig 2\nData two.\n' > "${WORK_DIR}/research/results/图二.md"
git -C "${WORK_DIR}/research" -c user.name=STORY -c user.email=story@example.invalid add results/result.md results/table.tsv results/summary.txt results/图一.md results/图二.md
git -C "${WORK_DIR}/research" -c user.name=STORY -c user.email=story@example.invalid commit -qm 'add fixtures'

# Also exercise .env with a non-UTF-8 comment and `export RESEARCH_HOME=...`.
printf '# Th\350se\nexport RESEARCH_HOME="%s/research"  \n' "${WORK_DIR}" > "${WORK_DIR}/thesis/.env"
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --slug research > "${WORK_DIR}/cjk.log"

grep -qF -- '- source: $RESEARCH_HOME/results/图一.md' "${WORK_DIR}/thesis/mates/MANIFEST.md" || {
    printf 'FAIL  import: expected portable $RESEARCH_HOME/ source path in MANIFEST.md\n' >&2
    cat "${WORK_DIR}/thesis/mates/MANIFEST.md" >&2
    exit 1
}
grep -qF -- 'unchanged results/result.md' "${WORK_DIR}/cjk.log" || {
    printf 'FAIL  import: expected unchanged line on re-import\n' >&2
    exit 1
}

for heading in '## research/results/result.md' '## research/results/图一.md' '## research/results/图二.md'; do
    count="$(LC_ALL=C grep -Fxc -- "${heading}" "${WORK_DIR}/thesis/mates/MANIFEST.md")"
    if [[ "${count}" != 1 ]]; then
        printf 'FAIL  import: expected exactly 1 manifest entry for %s, got %s\n' "${heading}" "${count}" >&2
        cat "${WORK_DIR}/thesis/mates/MANIFEST.md" >&2
        exit 1
    fi
done

# Curate covers: for 图一.md, add trailing whitespace on its heading (regression
# for trailing-space duplicate heading), and make its snapshot read-only.
LC_ALL=C awk '
    $0 == "## research/results/图一.md" { print $0 "   "; in_one = 1; next }
    /^## / && $0 != "## research/results/图一.md" { in_one = 0 }
    in_one && /^- covers: / { print "- covers: curated figure one"; next }
    { print }
' "${WORK_DIR}/thesis/mates/MANIFEST.md" > "${WORK_DIR}/manifest.tmp"
mv "${WORK_DIR}/manifest.tmp" "${WORK_DIR}/thesis/mates/MANIFEST.md"
chmod 0444 "${WORK_DIR}/thesis/mates/research/results/图一.md"

# 3. --diff: clean (0), stale (2), new upstream (2), removed upstream (0 when no drift).
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --slug research --diff > "${WORK_DIR}/diff-clean.log" 2>&1 || rc=$?
[[ "${rc}" -eq 0 ]] || { printf 'FAIL  import --diff clean exited %s\n' "${rc}" >&2; cat "${WORK_DIR}/diff-clean.log" >&2; exit 1; }

printf 'Updated one.\n' >> "${WORK_DIR}/research/results/图一.md"
printf 'New upstream.\n' > "${WORK_DIR}/research/results/extra.md"
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --slug research --diff > "${WORK_DIR}/diff-drift.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 2 ]] || ! grep -qF 'stale             results/图一.md' "${WORK_DIR}/diff-drift.log" || \
    ! grep -qF 'new upstream      results/extra.md' "${WORK_DIR}/diff-drift.log"; then
    printf 'FAIL  import --diff did not report stale + new upstream with exit 2 (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/diff-drift.log" >&2
    exit 1
fi

# 4. --check on UNPINNED drifted entry (regression for empty pinned column IFS collapse):
#    must report stale + new upstream with exit 2.
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --check > "${WORK_DIR}/check-stale.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 2 ]] || ! grep -qF 'stale              mates/research/results/图一.md' "${WORK_DIR}/check-stale.log" || \
    ! grep -qF 'new upstream       mates/research/results/extra.md' "${WORK_DIR}/check-stale.log" || \
    ! grep -qF 'stale=1' "${WORK_DIR}/check-stale.log"; then
    printf 'FAIL  import --check missed unpinned stale/new upstream (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/check-stale.log" >&2
    exit 1
fi

# 5. Re-import overwrites read-only snapshot atomically, prints updated <old12> -> <new12>,
#    preserves curated covers:, deduplicates trailing-space heading, and marks -dirty.
LC_ALL="${UTF8_LOCALE}" bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research > "${WORK_DIR}/reimport.log"
grep -qE 'updated   results/图一\.md  [0-9a-f]{12} -> [0-9a-f]{12}' "${WORK_DIR}/reimport.log" || {
    printf 'FAIL  import: re-import did not print updated <old12> -> <new12>\n' >&2
    cat "${WORK_DIR}/reimport.log" >&2
    exit 1
}
[[ "$(LC_ALL=C grep -Ec '^## research/results/图一\.md[[:space:]]*$' "${WORK_DIR}/thesis/mates/MANIFEST.md")" == 1 ]] || {
    printf 'FAIL  import: trailing-space heading produced a duplicate manifest block\n' >&2
    exit 1
}
grep -qF -- '-dirty' "${WORK_DIR}/thesis/mates/MANIFEST.md" || {
    printf 'FAIL  import: uncommitted source changes did not record -dirty source-commit\n' >&2
    exit 1
}
covers_one="$(LC_ALL=C awk '$0 == "## research/results/图一.md" { f=1; next } /^## / { f=0 } f && /^- covers: / { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
covers_two="$(LC_ALL=C awk '$0 == "## research/results/图二.md" { f=1; next } /^## / { f=0 } f && /^- covers: / { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
if [[ "${covers_one}" != '- covers: curated figure one' || "${covers_two}" != '- covers: imported thesis evidence' ]]; then
    printf 'FAIL  import: curated covers leaked or reset (one=%s, two=%s)\n' "${covers_one}" "${covers_two}" >&2
    exit 1
fi

rm "${WORK_DIR}/research/results/extra.md"
rc=0
LC_ALL="${UTF8_LOCALE}" bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research --diff > "${WORK_DIR}/diff-removed.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 0 ]] || ! grep -qF 'removed upstream  results/extra.md' "${WORK_DIR}/diff-removed.log"; then
    printf 'FAIL  import --diff removed-only case failed (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/diff-removed.log" >&2
    exit 1
fi

# 6. --check distinguishes local tampered from upstream stale, recognizes - pinned:,
#    and resets sdir cleanly for unreachable offline sources.
printf 'local edit\n' >> "${WORK_DIR}/thesis/mates/research/results/result.md"
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --check > "${WORK_DIR}/check-tamper.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 2 ]] || ! grep -qF 'tampered           mates/research/results/result.md' "${WORK_DIR}/check-tamper.log" || \
    ! grep -qF 'tampered=1' "${WORK_DIR}/check-tamper.log" || ! grep -qF 'stale=0' "${WORK_DIR}/check-tamper.log"; then
    printf 'FAIL  import --check did not separate local tampered from stale (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/check-tamper.log" >&2
    exit 1
fi
cp "${WORK_DIR}/research/results/result.md" "${WORK_DIR}/thesis/mates/research/results/result.md"

# Pin result.md and change upstream -> pinned (upstream diverged), exit 0.
printf 'upstream v2\n' >> "${WORK_DIR}/research/results/result.md"
LC_ALL=C awk '
    $0 == "## research/results/result.md" { p = 1 }
    p && /^- imported:/ { print; print "- pinned: abc1234 (frozen for thesis)"; p = 0; next }
    { print }
' "${WORK_DIR}/thesis/mates/MANIFEST.md" > "${WORK_DIR}/mf.tmp"
mv "${WORK_DIR}/mf.tmp" "${WORK_DIR}/thesis/mates/MANIFEST.md"
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --check > "${WORK_DIR}/check-pin.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 0 ]] || ! grep -qF 'pinned (upstream diverged)  mates/research/results/result.md' "${WORK_DIR}/check-pin.log"; then
    printf 'FAIL  import --check pinned upstream diverged failed (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/check-pin.log" >&2
    exit 1
fi

# 7. Self-import guard (both thesis root and mates/ subdir).
for bad_src in "${WORK_DIR}/thesis" "${WORK_DIR}/thesis/mates"; do
    rc=0
    bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${bad_src}" --slug self > "${WORK_DIR}/self.log" 2>&1 || rc=$?
    [[ "${rc}" -eq 1 ]] || { printf 'FAIL  import did not refuse self-import from %s\n' "${bad_src}" >&2; exit 1; }
done

# 8. Expanded STAR (results/digests .csv/.json/.pdf/.png/.svg + symlink) and STORY formats.
STAR="${WORK_DIR}/star_exp"
mkdir -p "${STAR}/metds" "${STAR}/wkdrs/results" "${STAR}/wkdrs/digests" "${WORK_DIR}/ext_assets"
printf '# Overview\n' > "${STAR}/metds/overview.md"
printf 'a,b\n1,2\n' > "${STAR}/wkdrs/results/m.csv"
printf '{"ok":true}\n' > "${STAR}/wkdrs/digests/d.json"
printf 'svg\n' > "${WORK_DIR}/ext_assets/plot.svg"
ln -s "${WORK_DIR}/ext_assets/plot.svg" "${STAR}/wkdrs/results/plot.svg"
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${STAR}" --slug starexp > "${WORK_DIR}/star.log"
for f in mates/starexp/wkdrs/results/m.csv mates/starexp/wkdrs/digests/d.json mates/starexp/wkdrs/results/plot.svg; do
    [[ -f "${WORK_DIR}/thesis/${f}" ]] || { printf 'FAIL  star import omitted %s\n' "${f}" >&2; exit 1; }
done

STORY_SRC="${WORK_DIR}/story_prev"
mkdir -p "${STORY_SRC}/.story" "${STORY_SRC}/manus/fronts" "${STORY_SRC}/manus/backs" "${STORY_SRC}/manus/bibs" "${STORY_SRC}/notes"
printf 'Front.\n' > "${STORY_SRC}/manus/fronts/abstract.tex"
printf 'Back.\n' > "${STORY_SRC}/manus/backs/a_app.tex"
printf '| Sym | Meaning |\n' > "${STORY_SRC}/notes/notation.md"
printf '@misc{x, title={X}}\n' > "${STORY_SRC}/manus/bibs/extra.bib"
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${STORY_SRC}" --slug prevstory > "${WORK_DIR}/story.log"
for f in mates/prevstory/manus/fronts/abstract.tex mates/prevstory/manus/backs/a_app.tex mates/prevstory/notes/notation.md mates/prevstory/manus/bibs/extra.bib; do
    [[ -f "${WORK_DIR}/thesis/${f}" ]] || { printf 'FAIL  story import omitted %s\n' "${f}" >&2; exit 1; }
done

# 9. --register: external copy, --owner/--created/- imported:, in-place unregistered,
#    refusal on existing registered file, and git check-ignore warning.
git -C "${WORK_DIR}/thesis" init -q
printf '*.log\n' > "${WORK_DIR}/thesis/.gitignore"
printf 'raw measurement\n' > "${WORK_DIR}/exp_run.log"
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --register --path "${WORK_DIR}/exp_run.log" \
    --owner "Dr. Ada" --created 2025-10-15 --note "calibration log" > "${WORK_DIR}/reg.log"
grep -qF 'added     manual/exp_run.log' "${WORK_DIR}/reg.log" || { printf 'FAIL  --register missing added line\n' >&2; exit 1; }
grep -qF '.gitignore ignores 1 registered file(s)' "${WORK_DIR}/reg.log" || { printf 'FAIL  --register missed git check-ignore warning\n' >&2; exit 1; }
grep -qF -- '- owner: Dr. Ada' "${WORK_DIR}/thesis/mates/MANIFEST.md" || { printf 'FAIL  --register missing owner\n' >&2; exit 1; }
grep -qF -- '- created: 2025-10-15' "${WORK_DIR}/thesis/mates/MANIFEST.md" || { printf 'FAIL  --register missing created\n' >&2; exit 1; }
grep -qF -- "- imported: $(date +%Y-%m-%d)" "${WORK_DIR}/thesis/mates/MANIFEST.md" || { printf 'FAIL  --register missing imported\n' >&2; exit 1; }

# In-place registration of an unregistered file already inside mates/manual/,
# omitting --note to verify DEFAULT_COVERS='manual thesis evidence'.
printf 'in-place\n' > "${WORK_DIR}/thesis/mates/manual/survey.csv"
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --register --path "${WORK_DIR}/thesis/mates/manual/survey.csv" > "${WORK_DIR}/reg2.log"
grep -qF 'added     manual/survey.csv' "${WORK_DIR}/reg2.log" || { printf 'FAIL  --register in-place failed\n' >&2; exit 1; }
covers_manual="$(LC_ALL=C awk '$0 == "## manual/survey.csv" { f=1; next } /^## / { f=0 } f && /^- covers: / { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
[[ "${covers_manual}" == '- covers: manual thesis evidence' ]] || {
    printf 'FAIL  --register default covers mismatch (got: %s)\n' "${covers_manual}" >&2
    exit 1
}

# Refuses overwriting an already-registered manual artifact.
rc=0
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --register --path "${WORK_DIR}/exp_run.log" > "${WORK_DIR}/reg-dup.log" 2>&1 || rc=$?
[[ "${rc}" -eq 1 ]] || { printf 'FAIL  --register allowed overwriting an already-registered manual entry\n' >&2; exit 1; }

# 10. --impact: reports citing claims and manus/ % src: lines.
mkdir -p "${WORK_DIR}/thesis/notes" "${WORK_DIR}/thesis/manus/chaps"
cat > "${WORK_DIR}/thesis/notes/claims.md" <<'MD'
| ID | Claim | Contribution | Stated in | Evidence | Status | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| C001 | Metric is 2 | D001 | manus/chaps/01_intro.tex | mates/starexp/wkdrs/results/m.csv#row1 | verified | verified 2026-01-01 @000000000000 |
MD
printf '%% src: mates/starexp/wkdrs/results/m.csv#row1\nMetric reaches 2.\n' > "${WORK_DIR}/thesis/manus/chaps/01_intro.tex"
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --impact mates/starexp/wkdrs/results/m.csv > "${WORK_DIR}/impact.log"
grep -qF 'C001 (verified)' "${WORK_DIR}/impact.log" || { printf 'FAIL  --impact missed claim C001\n' >&2; cat "${WORK_DIR}/impact.log" >&2; exit 1; }
grep -qF 'manus/chaps/01_intro.tex:1:' "${WORK_DIR}/impact.log" || { printf 'FAIL  --impact missed %% src: line\n' >&2; cat "${WORK_DIR}/impact.log" >&2; exit 1; }

# 11. Missing SHA-256 tool fails non-zero (never records n/a).
NO_HASH_BIN="${WORK_DIR}/no-hash-bin"
mkdir -p "${NO_HASH_BIN}"
for tool in bash awk sed grep find sort cp mv rm mkdir mktemp dirname basename tr wc git date chmod cmp; do
    if type -P "${tool}" >/dev/null 2>&1; then
        ln -s "$(type -P "${tool}")" "${NO_HASH_BIN}/${tool}"
    fi
done
rc=0
PATH="${NO_HASH_BIN}" bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${STAR}" --slug nohash > "${WORK_DIR}/nohash.log" 2>&1 || rc=$?
[[ "${rc}" -ne 0 ]] || { printf 'FAIL  import succeeded without shasum or sha256sum\n' >&2; exit 1; }
if [[ -f "${WORK_DIR}/thesis/mates/MANIFEST.md" ]] && grep -qF -- '- sha256: n/a' "${WORK_DIR}/thesis/mates/MANIFEST.md"; then
    printf 'FAIL  import wrote - sha256: n/a when hasher was missing\n' >&2
    exit 1
fi

# 12. Idempotent imported: date on unchanged bytes, tamper refusal without --force
#     and restoration with --force, stamp display on stale --diff, and bare --diff
#     across all recorded non-manual slugs (including unreachable slug -> exit 1).
# Backdate imported: on table.tsv and clear-dirty check: re-import must preserve
# 2025-01-15 when bytes are unchanged.
LC_ALL=C awk '
    $0 == "## research/results/table.tsv" { in_t = 1 }
    /^## / && $0 != "## research/results/table.tsv" { in_t = 0 }
    in_t && /^- imported:/ { print "- imported: 2025-01-15"; next }
    { print }
' "${WORK_DIR}/thesis/mates/MANIFEST.md" > "${WORK_DIR}/mf_backdate.tmp"
mv "${WORK_DIR}/mf_backdate.tmp" "${WORK_DIR}/thesis/mates/MANIFEST.md"

# First commit pending changes in research so source-commit clears -dirty on re-import,
# while result.md stays at v2 (unchanged vs upstream once re-imported below).
git -C "${WORK_DIR}/research" -c user.name=STORY -c user.email=story@example.invalid add -A
git -C "${WORK_DIR}/research" -c user.name=STORY -c user.email=story@example.invalid commit -qm 'sync research'

# Tamper local copy of result.md AND modify upstream summary.txt so we verify
# tamper refusal happens BEFORE any file is overwritten.
printf 'hand edit\n' >> "${WORK_DIR}/thesis/mates/research/results/result.md"
printf 'upstream summary edit\n' >> "${WORK_DIR}/research/results/summary.txt"
cp "${WORK_DIR}/thesis/mates/MANIFEST.md" "${WORK_DIR}/manifest.before-tamper"
cp "${WORK_DIR}/thesis/mates/research/results/summary.txt" "${WORK_DIR}/summary.before-tamper"

rc=0
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research > "${WORK_DIR}/tamper-refuse.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 1 ]] || ! grep -qF 'refusing to overwrite tampered local copy(ies)' "${WORK_DIR}/tamper-refuse.log"; then
    printf 'FAIL  import did not refuse overwriting tampered local copy without --force (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/tamper-refuse.log" >&2
    exit 1
fi
cmp -s "${WORK_DIR}/manifest.before-tamper" "${WORK_DIR}/thesis/mates/MANIFEST.md" || {
    printf 'FAIL  import modified MANIFEST.md despite tamper refusal\n' >&2; exit 1
}
cmp -s "${WORK_DIR}/summary.before-tamper" "${WORK_DIR}/thesis/mates/research/results/summary.txt" || {
    printf 'FAIL  import partially overwrote sibling file despite tamper refusal\n' >&2; exit 1
}

# --force is refused in non-import modes.
for bad_mode in --diff --check; do
    rc=0
    bash "${WORK_DIR}/thesis/execs/scpts/import.sh" "${bad_mode}" --force > "${WORK_DIR}/bad-force.log" 2>&1 || rc=$?
    [[ "${rc}" -eq 1 ]] || { printf 'FAIL  import allowed --force with %s\n' "${bad_mode}" >&2; exit 1; }
done

# With --force, tampered local copy is overwritten from upstream AND backdated
# imported: 2025-01-15 on unchanged table.tsv is preserved!
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research --force > "${WORK_DIR}/force-import.log" 2>&1
grep -qF 'WARN: --force overwriting tampered local copy(ies)' "${WORK_DIR}/force-import.log" || {
    printf 'FAIL  import --force missing tamper warning\n' >&2
    cat "${WORK_DIR}/force-import.log" >&2
    exit 1
}
imp_table="$(LC_ALL=C awk '$0 == "## research/results/table.tsv" { f=1; next } /^## / { f=0 } f && /^- imported:/ { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
[[ "${imp_table}" == '- imported: 2025-01-15' ]] || {
    printf 'FAIL  import bumped imported: date on unchanged table.tsv (got: %s)\n' "${imp_table}" >&2
    exit 1
}

# Re-import with --force when local file was tampered back to different bytes
# while upstream matches MANIFEST sha256 -> prints restored and keeps imported:.
printf 'tampered again\n' >> "${WORK_DIR}/thesis/mates/research/results/table.tsv"
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research --force > "${WORK_DIR}/force-restore.log" 2>&1
grep -qF 'restored  results/table.tsv' "${WORK_DIR}/force-restore.log" || {
    printf 'FAIL  import --force did not print restored for tampered copy matching upstream\n' >&2
    cat "${WORK_DIR}/force-restore.log" >&2
    exit 1
}
imp_table2="$(LC_ALL=C awk '$0 == "## research/results/table.tsv" { f=1; next } /^## / { f=0 } f && /^- imported:/ { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
[[ "${imp_table2}" == '- imported: 2025-01-15' ]] || {
    printf 'FAIL  import --force restore bumped imported: date (got: %s)\n' "${imp_table2}" >&2
    exit 1
}

# Sync all slugs cleanly, then verify bare --diff across ALL recorded non-manual slugs:
# 1) clean across research + starexp + prevstory (manual entries ignored) -> exit 0.
# Clear the removed-upstream entry extra.md by restoring upstream file? No, removed
# upstream returns 0 in diff_one_slug.
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --diff > "${WORK_DIR}/bare-diff-clean.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 0 ]] || ! grep -qF 'mates/research/' "${WORK_DIR}/bare-diff-clean.log" || \
    ! grep -qF 'mates/starexp/' "${WORK_DIR}/bare-diff-clean.log" || \
    ! grep -qF 'mates/prevstory/' "${WORK_DIR}/bare-diff-clean.log"; then
    printf 'FAIL  bare --diff did not check all recorded slugs cleanly (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/bare-diff-clean.log" >&2
    exit 1
fi

# 2) Drift in a non-RESEARCH_HOME slug (starexp) with updated source-stamp -> bare --diff exits 2 and shows stamps.
printf '# Overview\nupdated: 2026-06-15\nChanged.\n' > "${STAR}/metds/overview.md"
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --diff > "${WORK_DIR}/bare-diff-drift.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 2 ]] || ! grep -qF 'stale             metds/overview.md  (upstream stamp: 2026-06-15; imported stamp: n/a)' "${WORK_DIR}/bare-diff-drift.log"; then
    printf 'FAIL  bare --diff missed starexp drift or source-stamp display (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/bare-diff-drift.log" >&2
    exit 1
fi
printf '# Overview\n' > "${STAR}/metds/overview.md"

# 3) Unreachable source ($RESEARCH_HOME unset and .env removed) -> bare --diff reports unknown and exits 1.
rm -f "${WORK_DIR}/thesis/.env"
rc=0
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --diff > "${WORK_DIR}/bare-diff-unknown.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 1 ]] || ! grep -qF 'unknown           mates/research/' "${WORK_DIR}/bare-diff-unknown.log"; then
    printf 'FAIL  bare --diff did not report unreachable slug with exit 1 (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/bare-diff-unknown.log" >&2
    exit 1
fi

printf 'ok    import: unborn/dirty provenance, source-stamp, idempotent imported:, tamper refusal & --force, bare multi-slug --diff, portable $RESEARCH_HOME, CJK/trailing-space dedup, refresh delta, --check (tampered vs stale vs pinned), --register (immutability + gitignore), --impact, self-import guard, expanded star/generic/story formats, and missing-hasher failure verified\n'
