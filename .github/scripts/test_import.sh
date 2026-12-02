#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
WORK_DIR="$(mktemp -d)"
trap 'chmod -R u+rwx "${WORK_DIR}" 2>/dev/null || true; rm -rf "${WORK_DIR}"' EXIT

mkdir -p "${WORK_DIR}/thesis/execs/scpts" "${WORK_DIR}/research/results/.hidden"
cp "${ROOT_DIR}/execs/scpts/import.sh" "${WORK_DIR}/thesis/execs/scpts/"
printf '# Result\nFixture.\n' > "${WORK_DIR}/research/results/result.md"
printf 'hidden artifact\n' > "${WORK_DIR}/research/results/.hidden/skip.md"
git -C "${WORK_DIR}/research" init -q

# 1. Unborn source repository records source-commit: n/a and skips hidden subdirs.
bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research > "${WORK_DIR}/import.log"
if ! grep -qxF -- '- source-commit: n/a' "${WORK_DIR}/thesis/mates/MANIFEST.md" || \
    grep -qE '^(HEAD|n/a-dirty)$' "${WORK_DIR}/thesis/mates/MANIFEST.md"; then
    printf 'FAIL  import: a repository without a commit must record one source-commit: n/a line\n' >&2
    cat "${WORK_DIR}/thesis/mates/MANIFEST.md" >&2
    exit 1
fi
if [[ -e "${WORK_DIR}/thesis/mates/research/results/.hidden/skip.md" ]]; then
    printf 'FAIL  import: files inside hidden subdirectories must not be imported\n' >&2
    exit 1
fi

# 2. Chinese filenames under a UTF-8 locale stay distinct in MANIFEST.md and keep
#    their own curated covers: lines across re-imports (macOS BSD awk strcoll regression).
UTF8_LOCALE="$(locale -a 2>/dev/null | grep -Eix 'c\.utf-?8|en_us\.utf-?8' | head -n 1 || true)"
printf '# Fig 1\nData one.\n' > "${WORK_DIR}/research/results/图一.md"
printf '# Fig 2\nData two.\n' > "${WORK_DIR}/research/results/图二.md"
git -C "${WORK_DIR}/research" -c user.name=STORY -c user.email=story@example.invalid add -A
git -C "${WORK_DIR}/research" -c user.name=STORY -c user.email=story@example.invalid commit -qm 'add fixtures'

# Also exercise .env with a non-UTF-8 comment and `export RESEARCH_HOME=...`.
printf '# Th\350se\nexport RESEARCH_HOME="%s/research"  \n' "${WORK_DIR}" > "${WORK_DIR}/thesis/.env"
LC_ALL="${UTF8_LOCALE}" env -u RESEARCH_HOME bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --slug research > "${WORK_DIR}/cjk.log"

for heading in '## research/results/result.md' '## research/results/图一.md' '## research/results/图二.md'; do
    count="$(LC_ALL=C grep -Fxc -- "${heading}" "${WORK_DIR}/thesis/mates/MANIFEST.md")"
    if [[ "${count}" != 1 ]]; then
        printf 'FAIL  import: expected exactly 1 manifest entry for %s, got %s\n' "${heading}" "${count}" >&2
        cat "${WORK_DIR}/thesis/mates/MANIFEST.md" >&2
        exit 1
    fi
done

# Curate covers: for 图一.md and make its snapshot read-only before re-importing.
LC_ALL=C awk '
    $0 == "## research/results/图一.md" { in_one = 1 }
    /^## / && $0 != "## research/results/图一.md" { in_one = 0 }
    in_one && /^- covers: / { print "- covers: curated figure one"; next }
    { print }
' "${WORK_DIR}/thesis/mates/MANIFEST.md" > "${WORK_DIR}/manifest.tmp"
mv "${WORK_DIR}/manifest.tmp" "${WORK_DIR}/thesis/mates/MANIFEST.md"
chmod 0444 "${WORK_DIR}/thesis/mates/research/results/图一.md"

# 3. --diff: clean (0), stale (2), new upstream (2), removed upstream (0 when no drift).
rc=0
LC_ALL="${UTF8_LOCALE}" bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research --diff > "${WORK_DIR}/diff-clean.log" 2>&1 || rc=$?
[[ "${rc}" -eq 0 ]] || { printf 'FAIL  import --diff clean exited %s\n' "${rc}" >&2; cat "${WORK_DIR}/diff-clean.log" >&2; exit 1; }

printf 'Updated one.\n' >> "${WORK_DIR}/research/results/图一.md"
printf 'New upstream.\n' > "${WORK_DIR}/research/results/extra.md"
rc=0
LC_ALL="${UTF8_LOCALE}" bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research --diff > "${WORK_DIR}/diff-drift.log" 2>&1 || rc=$?
if [[ "${rc}" -ne 2 ]] || ! grep -qF 'stale             results/图一.md' "${WORK_DIR}/diff-drift.log" || \
    ! grep -qF 'new upstream      results/extra.md' "${WORK_DIR}/diff-drift.log"; then
    printf 'FAIL  import --diff did not report stale + new upstream with exit 2 (exit %s)\n' "${rc}" >&2
    cat "${WORK_DIR}/diff-drift.log" >&2
    exit 1
fi

# 4. Re-import overwrites read-only snapshot, preserves curated covers:, and marks -dirty.
LC_ALL="${UTF8_LOCALE}" bash "${WORK_DIR}/thesis/execs/scpts/import.sh" --source "${WORK_DIR}/research" --slug research > "${WORK_DIR}/reimport.log"
grep -qF -- '-dirty' "${WORK_DIR}/thesis/mates/MANIFEST.md" || {
    printf 'FAIL  import: uncommitted source changes did not record -dirty source-commit\n' >&2
    exit 1
}
covers_one="$(LC_ALL=C awk '$0 == "## research/results/图一.md" { f=1; next } /^## / { f=0 } f && /^- covers: / { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
covers_two="$(LC_ALL=C awk '$0 == "## research/results/图二.md" { f=1; next } /^## / { f=0 } f && /^- covers: / { print; exit }' "${WORK_DIR}/thesis/mates/MANIFEST.md")"
if [[ "${covers_one}" != '- covers: curated figure one' || "${covers_two}" != '- covers: imported graduate-research evidence' ]]; then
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

printf 'ok    import records unborn/dirty provenance, skips hidden subdirs, keeps CJK manifest entries and curated covers distinct under UTF-8, re-imports over read-only snapshots, parses export/non-UTF-8 .env, and reports --diff drift cleanly\n'
