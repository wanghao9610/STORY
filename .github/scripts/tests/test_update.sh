#!/usr/bin/env bash
# execs/update.sh installs what upstream ships and keeps what the thesis owns.
# A grep cannot tell whether that still happens, so this runs the updater: the
# working tree, as it stands, becomes a scratch upstream, and a fixture thesis
# holding files of its own is previewed, updated, and previewed again. The
# update has to keep the thesis's own files, report extra/obsolete files under
# managed paths, install every tracked harness and .agents/ file, preserve
# matching symlinks without churn, support whitespace-trimmed --harnesses,
# --ref <sha>, and single-run self-update re-exec, and report plugin installs
# only when shipped plugin files arrive or change.
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT
UP="${WORK_DIR}/upstream"
DOWN="${WORK_DIR}/thesis"
mkdir -p "${UP}" "${DOWN}"

fail() {
    printf 'FAIL  update: %s\n' "$*" >&2
    exit 1
}

git_quiet() {
    git -c user.name=STORY -c user.email=story@example.invalid \
        -c init.defaultBranch=main -c core.hooksPath=/dev/null "$@" >/dev/null
}

# The upstream is the working tree as it stands: every tracked or new file git
# would commit, less what is deleted but not yet staged. It is copied, links
# kept as links, so nothing is written to this repository's index, objects, or
# refs.
(cd "${ROOT_DIR}" && git ls-files -z --cached --others --exclude-standard) |
    while IFS= read -r -d '' rel; do
        if [[ -e "${ROOT_DIR}/${rel}" || -L "${ROOT_DIR}/${rel}" ]]; then
            printf '%s\0' "${rel}"
        fi
    done |
    (cd "${ROOT_DIR}" && tar -cf - --null -T -) | tar -C "${UP}" -xf -
git_quiet -C "${UP}" init
git_quiet -C "${UP}" symbolic-ref HEAD refs/heads/main
git_quiet -C "${UP}" add -A
git_quiet -C "${UP}" commit -m upstream

# The thesis's own files, which an update keeps: one it wrote under a synced
# path, a Chinese note, and, in the memory store the update never touches, what
# an earlier release left there: the hand-written indexes, versioned and under
# local/, and a memory with the Chinese twin the old pairing rule required.
KEPT_EXPECTED=(
    "docs/mds/story-workflow/thesis-local.md"
    "notes/story.zh-CN.md"
    ".story/memory/MEMORY.md"
    ".story/memory/MEMORY.zh-CN.md"
    ".story/memory/local/MEMORY.md"
    ".story/memory/local/MEMORY.zh-CN.md"
    ".story/memory/biber.md"
    ".story/memory/biber.zh-CN.md"
)

# A thesis on an older release: the two entrypoints the updater looks for, and
# no other STORY file, so every upstream file arrives as new.
mkdir -p "${DOWN}/execs"
cp "${UP}/execs/run.sh" "${UP}/execs/update.sh" "${DOWN}/execs/"
for rel in "${KEPT_EXPECTED[@]}"; do
    [[ ! -e "${UP}/${rel}" ]] || fail "fixture path ${rel} is shipped upstream"
    mkdir -p "$(dirname -- "${DOWN}/${rel}")"
    printf 'fixture: %s\n' "${rel}" > "${DOWN}/${rel}"
done
git_quiet -C "${DOWN}" init
git_quiet -C "${DOWN}" add -A
git_quiet -C "${DOWN}" commit -m thesis

run_update() {
    local log="$1"
    shift
    (cd "${DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP}" \
        bash execs/update.sh "$@") > "${log}" 2>&1
}

status=0
run_update "${WORK_DIR}/preview.log" --diff || status=$?
[[ "${status}" -eq 2 ]] || { sed 's/^/      /' "${WORK_DIR}/preview.log" >&2; fail "--diff exited ${status}, expected 2"; }

run_update "${WORK_DIR}/update.log" || { sed 's/^/      /' "${WORK_DIR}/update.log" >&2; fail 'the update failed'; }
for rel in "${KEPT_EXPECTED[@]}"; do
    [[ -f "${DOWN}/${rel}" ]] || fail "the update deleted the thesis's ${rel}"
done
# The command trees and router packages sync whole, so a command added upstream
# reaches a thesis with no list change in the updater; these prove it for the
# shared procedures and each harness's /story and /story-auto entry points.
ARRIVED_EXPECTED=(
    "execs/scpts/inputs.sh"
    ".agents/scripts/rekey.sh"
    ".agents/scripts/refs.sh"
    ".agents/commands/story.md"
    ".agents/commands/story-auto.md"
    ".claude/commands/story.md"
    ".claude/commands/story-auto.md"
    ".cursor/commands/story.md"
    ".cursor/commands/story-auto.md"
    ".qwen/commands/story.md"
    ".qwen/commands/story-auto.md"
    ".pi/prompts/story.md"
    ".pi/prompts/story-auto.md"
    ".codex/plugins/story/skills/story/SKILL.md"
    ".codex/plugins/story/skills/story-auto/SKILL.md"
    ".codex/plugins/story/skills/story-auto/agents/openai.yaml"
    ".kimi-code/plugins/story/skills/story/SKILL.md"
    ".kimi-code/plugins/story/skills/story-auto/SKILL.md"
    ".dsh/commands/story/lib/index.js"
    ".agy/skills/story/SKILL.md"
    ".agy/skills/story-auto/SKILL.md"
    ".devin/skills/story/SKILL.md"
    ".devin/skills/story-auto/SKILL.md"
)
for rel in "${ARRIVED_EXPECTED[@]}"; do
    [[ -f "${UP}/${rel}" ]] || fail "upstream does not ship ${rel}"
    cmp -s "${UP}/${rel}" "${DOWN}/${rel}" || fail "the update did not install ${rel} as upstream ships it"
done

# Coverage check: every tracked file under the 9 harness trees and .agents/ in
# upstream must be installed by a full update.
while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    [[ -f "${DOWN}/${rel}" ]] || fail "full update omitted upstream harness/.agents file: ${rel}"
    cmp -s "${UP}/${rel}" "${DOWN}/${rel}" || fail "full update bytes mismatch for ${rel}"
done < <(git -C "${UP}" ls-files .agy .claude .codex .cursor .devin .dsh .kimi-code .pi .qwen .agents)

# Extra/obsolete local files under STORY-managed trees are kept and reported.
grep -qF 'extra/obsolete file(s) under STORY-managed paths' "${WORK_DIR}/update.log" || \
    fail 'the update did not report extra/obsolete files under managed trees'
grep -qF 'docs/mds/story-workflow/thesis-local.md' "${WORK_DIR}/update.log" || \
    fail 'the update did not name docs/mds/story-workflow/thesis-local.md in extra/obsolete files'

# Codex, Kimi Code, and DSH plugins/commands report first-time arrival; Codex
# and Kimi Code report reinstall only when shipped plugin files change.
for tree in .codex/plugins/story .kimi-code/plugins/story .dsh/commands/story; do
    grep -qF "[STORY update] NOTE: ${tree} arrived." "${WORK_DIR}/update.log" || \
        fail "the update installed ${tree} without saying the harness must install it"
done

status=0
run_update "${WORK_DIR}/after.log" --diff || status=$?
[[ "${status}" -eq 0 ]] || { sed 's/^/      /' "${WORK_DIR}/after.log" >&2; fail "--diff after the update exited ${status}, expected 0"; }

# An update deletes nothing, so a thesis updated from an earlier release keeps
# the Chinese twin that release shipped beside each plugin's story skill. The
# extract never touches a file only the thesis has, so such a file is no change
# to the plugin: counting it would ask for a reinstall on every update, and no
# reinstall could clear it.
LEFTOVER_EXPECTED=(
    ".codex/plugins/story/skills/story/SKILL_zh.md"
    ".kimi-code/plugins/story/skills/story/SKILL_zh.md"
)
for rel in "${LEFTOVER_EXPECTED[@]}"; do
    [[ ! -e "${UP}/${rel}" ]] || fail "fixture path ${rel} is shipped upstream"
    printf 'fixture: %s\n' "${rel}" > "${DOWN}/${rel}"
done
printf 'thesis edit\n' >> "${DOWN}/.codex/plugins/story/skills/story-auto/SKILL.md"
git_quiet -C "${DOWN}" add -A
git_quiet -C "${DOWN}" commit -m 'story update'
run_update "${WORK_DIR}/again.log" || { sed 's/^/      /' "${WORK_DIR}/again.log" >&2; fail 'the second update failed'; }
grep -qF '[STORY update] NOTE: .codex/plugins/story changed.' "${WORK_DIR}/again.log" || \
    fail 'an update that changed the installed Codex plugin does not ask for its reinstall'
! grep -qF '.kimi-code/plugins/story changed.' "${WORK_DIR}/again.log" && \
    ! grep -qF 'plugins/story arrived.' "${WORK_DIR}/again.log" || \
    fail 'an update that left a plugin tree alone still asks for its install'

git_quiet -C "${DOWN}" add -A
git_quiet -C "${DOWN}" commit --allow-empty -m 'story update again'
run_update "${WORK_DIR}/third.log" || { sed 's/^/      /' "${WORK_DIR}/third.log" >&2; fail 'the third update failed'; }
! grep -qF 'plugins/story changed.' "${WORK_DIR}/third.log" && \
    ! grep -qF 'plugins/story arrived.' "${WORK_DIR}/third.log" || \
    fail 'an update asks for a plugin reinstall over a file only the thesis has'
for rel in "${LEFTOVER_EXPECTED[@]}"; do
    [[ -f "${DOWN}/${rel}" ]] || fail "the update deleted the thesis's ${rel}"
done
status=0
run_update "${WORK_DIR}/final.log" --diff || status=$?
[[ "${status}" -eq 0 ]] || { sed 's/^/      /' "${WORK_DIR}/final.log" >&2; fail "--diff over the thesis's own plugin files exited ${status}, expected 0"; }

# A thesis can update a single skill and receive its required runtime helpers
# (execs/scpts/inputs.sh and .agents/scripts/{rekey,refs}.sh).
rm "${DOWN}/execs/scpts/inputs.sh" "${DOWN}/.agents/scripts/rekey.sh" "${DOWN}/.agents/scripts/refs.sh"
git_quiet -C "${DOWN}" add execs/scpts/inputs.sh .agents/scripts/rekey.sh .agents/scripts/refs.sh
git_quiet -C "${DOWN}" commit -m 'fixture without shared helpers'
run_update "${WORK_DIR}/status-only.log" --skill story-flow-status --harnesses none || {
    cat "${WORK_DIR}/status-only.log" >&2; fail 'status-only update failed';
}
cmp -s "${UP}/execs/scpts/inputs.sh" "${DOWN}/execs/scpts/inputs.sh" || fail 'status-only update omitted the input reader'
cmp -s "${UP}/.agents/scripts/refs.sh" "${DOWN}/.agents/scripts/refs.sh" || fail 'status-only update omitted refs.sh'
rm -f "${DOWN}/execs/scpts/inputs.sh" "${DOWN}/.agents/scripts/rekey.sh" "${DOWN}/.agents/scripts/refs.sh"
run_update "${WORK_DIR}/outl-only.log" --skill story-outl-planner --harnesses none || {
    cat "${WORK_DIR}/outl-only.log" >&2; fail 'story-outl-planner-only update failed';
}
cmp -s "${UP}/execs/scpts/inputs.sh" "${DOWN}/execs/scpts/inputs.sh" || fail 'story-outl-planner update omitted inputs.sh'
cmp -s "${UP}/.agents/scripts/rekey.sh" "${DOWN}/.agents/scripts/rekey.sh" || fail 'story-outl-planner update omitted rekey.sh'

# Antigravity --adopt installs .agy only (plus latexmkrc and layout .gitkeep
# files), a partial .agents/hooks.json migration or missing CLI matcher draws
# notes on both update and --diff, and dirty-tree refusal / --force behave as
# documented.
AGY_DOWN="${WORK_DIR}/agy-thesis"
mkdir -p "${AGY_DOWN}"
git_quiet -C "${AGY_DOWN}" init
printf '# Th\350se\nSTORY_REPOSITORY='"'"'file://%s'"'"'\nexport STORY_HARNESSES=agy\n' "${UP}" > "${AGY_DOWN}/.env"
(cd "${AGY_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP}" \
    bash "${UP}/execs/update.sh" --adopt --harnesses agy) > "${WORK_DIR}/agy-adopt.log" 2>&1 || {
    cat "${WORK_DIR}/agy-adopt.log" >&2; fail 'agy adopt failed'
}
[[ -f "${AGY_DOWN}/.agy/skills/story/SKILL.md" && -f "${AGY_DOWN}/.agy/skills/story-auto/SKILL.md" ]] || \
    fail 'agy adopt omitted wrapper skills'
for keep_file in latexmkrc tasks/.gitkeep wkdrs/.gitkeep manus/.gitkeep manus/figs/.gitkeep manus/figs/srcs/.gitkeep manus/tabs/.gitkeep manus/bibs/.gitkeep manus/stys/.gitkeep mates/manual/.gitkeep; do
    [[ -f "${AGY_DOWN}/${keep_file}" ]] || fail "agy adopt omitted ${keep_file}"
done
for tree in .claude .codex .cursor .devin .dsh .kimi-code .pi .qwen; do
    [[ ! -e "${AGY_DOWN}/${tree}" ]] || fail "agy adopt installed sibling tree ${tree}"
done
git_quiet -C "${AGY_DOWN}" add -A
git_quiet -C "${AGY_DOWN}" commit -m 'agy adopt'

# Partially migrated .agents/hooks.json (one hook still pointing at the old
# .gemini/antigravity-cli/ path, and CLI tools dropped from matcher) plus
# drifted .agents/skills.json must warn on BOTH --diff and update.
sed 's#\.\./\.agy/hooks/story_model_id\.sh#../.gemini/antigravity-cli/hooks/story_model_id.sh#g; s#write_file|edit_file|##g' \
    "${AGY_DOWN}/.agents/hooks.json" > "${AGY_DOWN}/.agents/hooks.json.old"
mv "${AGY_DOWN}/.agents/hooks.json.old" "${AGY_DOWN}/.agents/hooks.json"
printf '{ "entries": [] }\n' > "${AGY_DOWN}/.agents/skills.json"
status=0
(cd "${AGY_DOWN}" && env -u STORY_HARNESSES bash execs/update.sh --diff) > "${WORK_DIR}/agy-diff.log" 2>&1 || status=$?
grep -qF 'does not point at ../.agy/hooks/' "${WORK_DIR}/agy-diff.log" || \
    fail 'partial .agents/hooks.json migration drew no note in --diff'
grep -qF 'does not match Antigravity CLI file tools' "${WORK_DIR}/agy-diff.log" || \
    fail 'missing CLI matcher in .agents/hooks.json drew no note in --diff'
grep -qF 'does not list .agy/skills' "${WORK_DIR}/agy-diff.log" || \
    fail 'drifted .agents/skills.json drew no note in --diff'
(cd "${AGY_DOWN}" && env -u STORY_HARNESSES bash execs/update.sh) > "${WORK_DIR}/agy-stale.log" 2>&1 || {
    cat "${WORK_DIR}/agy-stale.log" >&2; fail 'agy stale-path update failed'
}
grep -qF 'does not point at ../.agy/hooks/' "${WORK_DIR}/agy-stale.log" || \
    fail 'partial .agents/hooks.json migration drew no migration note'
grep -qF 'does not match Antigravity CLI file tools' "${WORK_DIR}/agy-stale.log" || \
    fail 'missing CLI matcher drew no note on update'

# Dirty tracked synced file refuses update without --force, succeeds with --force
# and also overwrites drifted harness config under --force.
printf '\nlocal dirty edit\n' >> "${AGY_DOWN}/AGENTS.md"
status=0
(cd "${AGY_DOWN}" && env -u STORY_HARNESSES bash execs/update.sh) > "${WORK_DIR}/agy-dirty.log" 2>&1 || status=$?
if [[ "${status}" -eq 0 ]] || ! grep -qF 'uncommitted changes' "${WORK_DIR}/agy-dirty.log"; then
    cat "${WORK_DIR}/agy-dirty.log" >&2
    fail 'update did not refuse uncommitted changes on a synced file'
fi
(cd "${AGY_DOWN}" && env -u STORY_HARNESSES bash execs/update.sh --force) > "${WORK_DIR}/agy-force.log" 2>&1 || {
    cat "${WORK_DIR}/agy-force.log" >&2; fail 'update --force failed'
}
cmp -s "${UP}/AGENTS.md" "${AGY_DOWN}/AGENTS.md" || fail 'update --force did not restore AGENTS.md'
cmp -s "${UP}/.agents/hooks.json" "${AGY_DOWN}/.agents/hooks.json" || fail 'update --force did not overwrite .agents/hooks.json'
cmp -s "${UP}/.agents/skills.json" "${AGY_DOWN}/.agents/skills.json" || fail 'update --force did not overwrite .agents/skills.json'

# Verify .codex/hooks.json SessionStart matcher detection uses json.sh (no python3).
printf '%s\n' '{"hooks":{"SessionStart":[{"matcher":"startup|resume","hooks":[{"type":"command","command":".codex/hooks/story_memory.sh"},{"type":"command","command":".codex/hooks/story_model_id.sh"}]}],"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":".codex/hooks/story_commit_guard.sh"}]}],"PermissionRequest":[{"matcher":"apply_patch","hooks":[{"type":"command","command":".codex/hooks/story_involve_gate.sh"}]}]}}' \
    > "${DOWN}/.codex/hooks.json"
NO_PY_BIN="${WORK_DIR}/no-py"
mkdir -p "${NO_PY_BIN}"
printf '#!/bin/sh\nexit 97\n' > "${NO_PY_BIN}/python3"
chmod +x "${NO_PY_BIN}/python3"
git_quiet -C "${DOWN}" add .codex/hooks.json
git_quiet -C "${DOWN}" commit -m 'legacy codex matcher'
(cd "${DOWN}" && PATH="${NO_PY_BIN}:${PATH}" env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP}" \
    bash execs/update.sh --harnesses codex) > "${WORK_DIR}/codex-matcher.log" 2>&1 || {
    cat "${WORK_DIR}/codex-matcher.log" >&2; fail 'codex update without python3 failed'
}
grep -qF 'loads project memory only on the SessionStart sources its matcher names' "${WORK_DIR}/codex-matcher.log" || {
    cat "${WORK_DIR}/codex-matcher.log" >&2
    fail 'codex SessionStart matcher note failed without python3'
}

# Symlink preservation (zero symlink-to-copy churn), whitespace-trimmed
# --harnesses / STORY_HARNESSES, --ref <sha> commit pinning, and single-run
# auto self-update re-exec.
UP2="${WORK_DIR}/upstream2"
SYM_DOWN="${WORK_DIR}/sym-thesis"
mkdir -p "${UP2}" "${SYM_DOWN}"
(cd "${UP}" && tar -cf - .) | tar -C "${UP2}" -xf -
(cd "${UP}" && tar -cf - .) | tar -C "${SYM_DOWN}" -xf -
UP2_SHA1="$(git -C "${UP2}" rev-parse HEAD)"

# 1. Symlink preservation on clean repo: --diff exits 0 and update leaves
#    .cursor/skills/story-flow-status/SKILL.md as a symlink with zero git diff.
[[ -L "${SYM_DOWN}/.cursor/skills/story-flow-status/SKILL.md" ]] || fail 'fixture lost .cursor symlink'
status=0
(cd "${SYM_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --diff) > "${WORK_DIR}/sym-diff.log" 2>&1 || status=$?
[[ "${status}" -eq 0 ]] || { cat "${WORK_DIR}/sym-diff.log" >&2; fail "symlink repo --diff exited ${status}, expected 0"; }
(cd "${SYM_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh) > "${WORK_DIR}/sym-upd.log" 2>&1 || {
    cat "${WORK_DIR}/sym-upd.log" >&2; fail 'symlink repo update failed'
}
[[ -L "${SYM_DOWN}/.cursor/skills/story-flow-status/SKILL.md" ]] || fail 'update replaced matching .cursor symlink with a regular file'
[[ -z "$(git -C "${SYM_DOWN}" status --porcelain)" ]] || {
    git -C "${SYM_DOWN}" status --porcelain >&2
    fail 'update caused git status churn on an already-synced symlink repo'
}

# 2. Whitespace-trimmed --harnesses and STORY_HARNESSES.
for spec in " all " " none "; do
    status=0
    (cd "${SYM_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --diff --harnesses "${spec}") > "${WORK_DIR}/ws.log" 2>&1 || status=$?
    [[ "${status}" -eq 0 ]] || { cat "${WORK_DIR}/ws.log" >&2; fail "whitespace --harnesses '${spec}' exited ${status}"; }
done
status=0
(cd "${SYM_DOWN}" && STORY_HARNESSES=" agy " STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --diff) > "${WORK_DIR}/ws-env.log" 2>&1 || status=$?
[[ "${status}" -eq 0 ]] || { cat "${WORK_DIR}/ws-env.log" >&2; fail "whitespace STORY_HARNESSES=' agy ' exited ${status}"; }

# 3. Upstream commit modifying AGENTS.md & .agents/skills/story-flow-status/SKILL.md:
#    --ref <sha> pins exact commits, and updating .agents/ first keeps the
#    .cursor symlink intact with no symlink-to-copy churn.
printf '\n<!-- upstream v2 marker -->\n' >> "${UP2}/AGENTS.md"
printf '\n<!-- skill v2 marker -->\n' >> "${UP2}/.agents/skills/story-flow-status/SKILL.md"
git_quiet -C "${UP2}" add AGENTS.md .agents/skills/story-flow-status/SKILL.md
git_quiet -C "${UP2}" commit -m 'upstream v2'
UP2_SHA2="$(git -C "${UP2}" rev-parse HEAD)"

(cd "${SYM_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --ref "${UP2_SHA2}") > "${WORK_DIR}/ref-sha2.log" 2>&1 || {
    cat "${WORK_DIR}/ref-sha2.log" >&2; fail '--ref <sha2> update failed'
}
grep -qF '<!-- upstream v2 marker -->' "${SYM_DOWN}/AGENTS.md" || fail '--ref <sha2> did not pull v2 AGENTS.md'
[[ -L "${SYM_DOWN}/.cursor/skills/story-flow-status/SKILL.md" ]] || fail 'update broke .cursor symlink when upstream target skill changed'
git_quiet -C "${SYM_DOWN}" add AGENTS.md .agents/skills/story-flow-status/SKILL.md
git_quiet -C "${SYM_DOWN}" commit -m 'sync v2'

(cd "${SYM_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --ref "${UP2_SHA1}") > "${WORK_DIR}/ref-sha1.log" 2>&1 || {
    cat "${WORK_DIR}/ref-sha1.log" >&2; fail '--ref <sha1> rollback update failed'
}
! grep -qF '<!-- upstream v2 marker -->' "${SYM_DOWN}/AGENTS.md" || fail '--ref <sha1> did not pin commit 1 AGENTS.md'

# 4. Single-run auto self-update re-exec when execs/update.sh itself changed upstream.
SELF_DOWN="${WORK_DIR}/self-thesis"
mkdir -p "${SELF_DOWN}"
(cd "${UP}" && tar -cf - .) | tar -C "${SELF_DOWN}" -xf -
printf '\n# older thesis copy of update.sh\n' >> "${SELF_DOWN}/execs/update.sh"
git_quiet -C "${SELF_DOWN}" add execs/update.sh
git_quiet -C "${SELF_DOWN}" commit -m 'older updater'
(cd "${SELF_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --harnesses none) > "${WORK_DIR}/self-upd.log" 2>&1 || {
    cat "${WORK_DIR}/self-upd.log" >&2; fail 'single-run self-update re-exec failed'
}
grep -qF 'Updated execs/update.sh from upstream; re-executing with the new updater to finish syncing in one pass.' "${WORK_DIR}/self-upd.log" || {
    cat "${WORK_DIR}/self-upd.log" >&2; fail 'self-update did not re-execute in one pass'
}
cmp -s "${UP2}/execs/update.sh" "${SELF_DOWN}/execs/update.sh" || fail 'self-update did not update execs/update.sh'
cmp -s "${UP2}/AGENTS.md" "${SELF_DOWN}/AGENTS.md" || fail 'self-update re-exec did not finish syncing AGENTS.md in the same run'

# 5. Phase 4 unified contract: --dry-run, Q7 writing-root configs (latexmkrc,
#    .latexindent.yaml, .editorconfig, .vscode/settings.json), Q7 .dsh/hooks.json
#    kept + AST story_hook_drift + --force, --prune-retired (no EXTRA_LOCAL dup),
#    3-stage openai.yaml symlink preservation, strict BOM/CRLF .env literal parser,
#    and --adopt real git check-ignore probing (incl. .pi/* & !mates/manual/probe.log).

# 5a. --dry-run alias + Q7 writing-root configs installed if absent on ordinary update,
#     kept when locally customized, overwritten only under --force.
for wcfg in latexmkrc .latexindent.yaml .editorconfig .vscode/settings.json; do
    [[ -f "${DOWN}/${wcfg}" ]] || fail "full ordinary update omitted Q7 writing config ${wcfg}"
    cmp -s "${UP}/${wcfg}" "${DOWN}/${wcfg}" || fail "Q7 writing config ${wcfg} mismatch after install"
done
printf '# custom thesis latexmkrc\n' >> "${DOWN}/latexmkrc"
printf '\n// custom vscode comment\n' >> "${DOWN}/.vscode/settings.json"
git_quiet -C "${DOWN}" add latexmkrc .vscode/settings.json
git_quiet -C "${DOWN}" commit -m 'custom writing configs'
status=0
run_update "${WORK_DIR}/wcfg-dry.log" --dry-run --harnesses none || status=$?
[[ "${status}" -eq 0 ]] || { cat "${WORK_DIR}/wcfg-dry.log" >&2; fail "drifted kept writing configs --dry-run exited ${status}, expected 0"; }
grep -qF '  config   latexmkrc' "${WORK_DIR}/wcfg-dry.log" || fail "--dry-run did not classify latexmkrc as kept config"
grep -qF '  config   .vscode/settings.json' "${WORK_DIR}/wcfg-dry.log" || fail "--dry-run did not classify .vscode/settings.json as kept config"
run_update "${WORK_DIR}/wcfg-upd.log" --harnesses none || { cat "${WORK_DIR}/wcfg-upd.log" >&2; fail "ordinary update with custom writing configs failed"; }
grep -qF 'custom thesis latexmkrc' "${DOWN}/latexmkrc" || fail "ordinary update overwrote kept latexmkrc"
grep -qF 'custom vscode comment' "${DOWN}/.vscode/settings.json" || fail "ordinary update overwrote kept .vscode/settings.json"
run_update "${WORK_DIR}/wcfg-force.log" --force --harnesses none || { cat "${WORK_DIR}/wcfg-force.log" >&2; fail "--force writing configs update failed"; }
cmp -s "${UP}/latexmkrc" "${DOWN}/latexmkrc" || fail "--force did not overwrite latexmkrc"
cmp -s "${UP}/.vscode/settings.json" "${DOWN}/.vscode/settings.json" || fail "--force did not overwrite .vscode/settings.json"
git_quiet -C "${DOWN}" add latexmkrc .vscode/settings.json
git_quiet -C "${DOWN}" commit -m 'restore writing configs'

# 5b. Q7 .dsh/hooks.json kept with AST story_hook_drift (custom hook preserved),
#     overwritten only with --force, and reinstalled when missing.
(cd "${DOWN}" && source .agents/scripts/json.sh && story_json_eval '
    pre = at(r, "hooks.PreToolUse[0].hooks[0]"); put(pre, "timeout", number(10))
    ss = at(r, "hooks.SessionStart[0].hooks")
    custom = object(); put(custom, "type", string("command")); put(custom, "command", string(".dsh/hooks/my_custom.sh"))
    add(ss, custom); print json(r)' < "${UP}/.dsh/hooks.json" > "${DOWN}/.dsh/hooks.json") || \
    fail "failed to build drifted .dsh/hooks.json"
git_quiet -C "${DOWN}" add .dsh/hooks.json
git_quiet -C "${DOWN}" commit -m 'drifted dsh hooks'
status=0
run_update "${WORK_DIR}/dsh-diff.log" --dry-run --harnesses dsh || status=$?
[[ "${status}" -eq 0 ]] || { cat "${WORK_DIR}/dsh-diff.log" >&2; fail "drifted kept .dsh/hooks.json --dry-run exited ${status}, expected 0"; }
grep -qF '  config   .dsh/hooks.json' "${WORK_DIR}/dsh-diff.log" || fail "--dry-run did not classify .dsh/hooks.json as kept config"
grep -qF 'story_commit_guard.sh (outdated registration)' "${WORK_DIR}/dsh-diff.log" || \
    { cat "${WORK_DIR}/dsh-diff.log" >&2; fail "AST story_hook_drift did not detect drifted .dsh/hooks.json"; }
! grep -qF 'my_custom.sh' "${WORK_DIR}/dsh-diff.log" || fail "AST story_hook_drift flagged custom hook in .dsh/hooks.json"
run_update "${WORK_DIR}/dsh-upd.log" --harnesses dsh || { cat "${WORK_DIR}/dsh-upd.log" >&2; fail "dsh ordinary update failed"; }
grep -qF 'my_custom.sh' "${DOWN}/.dsh/hooks.json" || fail "ordinary update overwrote kept .dsh/hooks.json"
grep -qF 'story_commit_guard.sh (outdated registration)' "${WORK_DIR}/dsh-upd.log" || \
    fail "ordinary update omitted .dsh/hooks.json AST drift warning"
! grep -qF 'bash .dsh/hooks/install.sh' "${WORK_DIR}/dsh-upd.log" || \
    fail "kept drifted .dsh/hooks.json spuriously triggered DSH hooks reinstall notice"
run_update "${WORK_DIR}/dsh-force.log" --force --harnesses dsh || { cat "${WORK_DIR}/dsh-force.log" >&2; fail "dsh --force update failed"; }
cmp -s "${UP}/.dsh/hooks.json" "${DOWN}/.dsh/hooks.json" || fail "--force did not overwrite .dsh/hooks.json"
grep -qF 'bash .dsh/hooks/install.sh' "${WORK_DIR}/dsh-force.log" || fail "--force overwrite of .dsh/hooks.json omitted DSH hooks notice"
git_quiet -C "${DOWN}" add .dsh/hooks.json
git_quiet -C "${DOWN}" commit -m 'restore dsh hooks'

# 5c. --prune-retired for retired Phase 1 scripts (excluded from EXTRA_LOCAL).
rm -f "${DOWN}/docs/mds/story-workflow/thesis-local.md"
printf '# retired helper\n' > "${DOWN}/.agents/scripts/involve_common.sh"
printf '# retired helper\n' > "${DOWN}/.agents/scripts/memory_index.sh"
git_quiet -C "${DOWN}" add -A
git_quiet -C "${DOWN}" commit -m 'retired scripts'
run_update "${WORK_DIR}/ret-upd.log" --harnesses none || { cat "${WORK_DIR}/ret-upd.log" >&2; fail "update with retired scripts failed"; }
grep -qF 'involve_common.sh' "${WORK_DIR}/ret-upd.log" || fail "retired involve_common.sh not reported"
! grep -qF 'extra/obsolete file(s)' "${WORK_DIR}/ret-upd.log" || \
    { cat "${WORK_DIR}/ret-upd.log" >&2; fail "retired scripts were double-reported in EXTRA_LOCAL"; }
[[ -f "${DOWN}/.agents/scripts/involve_common.sh" ]] || fail "ordinary update deleted retired script without --prune-retired"
status=0
run_update "${WORK_DIR}/ret-dry.log" --dry-run --prune-retired --harnesses none || status=$?
[[ "${status}" -eq 2 ]] || fail "--dry-run --prune-retired exited ${status}, expected 2"
run_update "${WORK_DIR}/ret-prune.log" --prune-retired --harnesses none || { cat "${WORK_DIR}/ret-prune.log" >&2; fail "--prune-retired failed"; }
[[ ! -e "${DOWN}/.agents/scripts/involve_common.sh" && ! -e "${DOWN}/.agents/scripts/memory_index.sh" ]] || \
    fail "--prune-retired did not delete retired Phase 1 scripts"
git_quiet -C "${DOWN}" add -A
git_quiet -C "${DOWN}" commit -m 'pruned retired scripts'

# 5d. 3-stage extraction preserves .agents/skills/*/agents/openai.yaml symlink when .codex changes.
[[ -L "${SYM_DOWN}/.agents/skills/story-flow-status/agents/openai.yaml" ]] || fail 'fixture lost openai.yaml symlink'
printf '# upstream v3 yaml\n' >> "${UP2}/.codex/skills/story-flow-status/agents/openai.yaml"
git_quiet -C "${UP2}" add .codex/skills/story-flow-status/agents/openai.yaml
git_quiet -C "${UP2}" commit -m 'upstream v3 yaml'
UP2_SHA3="$(git -C "${UP2}" rev-parse HEAD)"
git_quiet -C "${SYM_DOWN}" add -A
git_quiet -C "${SYM_DOWN}" commit --allow-empty -m 'pre-v3'
(cd "${SYM_DOWN}" && env -u STORY_HARNESSES STORY_REPOSITORY="file://${UP2}" bash execs/update.sh --ref "${UP2_SHA3}") > "${WORK_DIR}/ref-sha3.log" 2>&1 || {
    cat "${WORK_DIR}/ref-sha3.log" >&2; fail '--ref <sha3> yaml update failed'
}
grep -qF '# upstream v3 yaml' "${SYM_DOWN}/.codex/skills/story-flow-status/agents/openai.yaml" || fail 'v3 openai.yaml not synced'
[[ -L "${SYM_DOWN}/.agents/skills/story-flow-status/agents/openai.yaml" ]] || fail '3-stage update broke openai.yaml symlink'

# 5e. --adopt real git check-ignore probe (incl. .pi/* and mates/manual/probe.log),
#     UTF-8 BOM/CRLF .env parsing, .vscode/settings.json install, and strict shell-injection refusal.
ADOPT_PI="${WORK_DIR}/adopt-pi"
mkdir -p "${ADOPT_PI}"
git_quiet -C "${ADOPT_PI}" init
printf '# Custom Thesis Rules\n' > "${ADOPT_PI}/AGENTS.md"
# Negation !wkdrs/* fools regex greps; *.log without !/mates/** wrongly ignores mates/manual/probe.log!
printf 'wkdrs/*\n!wkdrs/*\n*.log\n' > "${ADOPT_PI}/.gitignore"
printf '\357\273\277STORY_REPOSITORY=\x27file://%s\x27\r\nSTORY_HARNESSES=pi\r\n' "${UP}" > "${ADOPT_PI}/.env"
(cd "${ADOPT_PI}" && env -u STORY_HARNESSES -u STORY_REPOSITORY bash "${UP}/execs/update.sh" --adopt) > "${WORK_DIR}/adopt-pi.log" 2>&1 || {
    cat "${WORK_DIR}/adopt-pi.log" >&2; fail '--adopt with BOM/CRLF .env and pi failed'
}
[[ -f "${ADOPT_PI}/.vscode/settings.json" ]] || fail '--adopt omitted .vscode/settings.json'
[[ ! -d "${ADOPT_PI}/.claude" ]] || fail '--adopt ignored BOM/CRLF STORY_HARNESSES=pi'
grep -qF "Adopt keeps it, but a later 'bash execs/update.sh' overwrites it." "${WORK_DIR}/adopt-pi.log" || \
    fail '--adopt omitted Q7 AGENTS.md future-overwrite note'
for miss in '.env' 'wkdrs/' '.story/memory/local/' '.pi/npm/' '.pi/git/' '.pi/sessions/'; do
    grep -qF "${miss}" "${WORK_DIR}/adopt-pi.log" || \
        { cat "${WORK_DIR}/adopt-pi.log" >&2; fail "--adopt git check-ignore missed unignored ${miss}"; }
done
grep -qF 'ignores evidence under mates/ (mates/manual/probe.log matches)' "${WORK_DIR}/adopt-pi.log" || \
    { cat "${WORK_DIR}/adopt-pi.log" >&2; fail '--adopt git check-ignore missed ignored mates/manual/probe.log'; }

BAD_ENV="${WORK_DIR}/bad-env"
mkdir -p "${BAD_ENV}/execs"
cp -p "${UP}/execs/run.sh" "${UP}/execs/update.sh" "${BAD_ENV}/execs/"
printf 'STORY_REPOSITORY=$(touch "%s/pwned")\n' "${WORK_DIR}" > "${BAD_ENV}/.env"
if (cd "${BAD_ENV}" && env -u STORY_REPOSITORY bash execs/update.sh --dry-run) > "${WORK_DIR}/badenv.log" 2>&1; then
    fail 'update.sh accepted shell expansion in .env'
fi
[[ ! -e "${WORK_DIR}/pwned" ]] || fail 'update.sh executed shell code from .env'
grep -qF 'shell expansion is unsupported' "${WORK_DIR}/badenv.log" || fail 'bad .env missing expected diagnostic'

printf 'ok    execs/update.sh keeps thesis-owned files, installs every harness/.agents file & Q7 writing configs & skill runtime helpers, preserves matching symlinks in 3 stages, trims --harnesses, pins --ref <sha>, self-updates in one pass, supports --dry-run & --prune-retired, checks AST hook drift across all 7 hook configs without python3, probes .gitignore in --adopt, rejects .env shell injection, and enforces dirty-tree refusal and --force\n'
