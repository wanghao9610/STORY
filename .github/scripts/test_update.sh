#!/usr/bin/env bash
# execs/update.sh installs what upstream ships and keeps what the thesis owns.
# A grep cannot tell whether that still happens, so this runs the updater: the
# working tree, as it stands, becomes a scratch upstream, and a fixture thesis
# holding files of its own is previewed, updated, and previewed again. The
# update has to keep the thesis's own files and report what an earlier release
# left in the memory store; the /story and /story-auto entry points of every
# harness arrive byte for byte, and a changed Codex or Kimi Code plugin is
# reported with its reinstall, while an unchanged one is not, even when it
# holds a file only the thesis has.
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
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
# The hooks no longer read the kept indexes, and list the kept twin as a second
# memory; the update says both.
grep -qF '[STORY update] NOTE: the session hooks no longer read .story/memory/MEMORY.md, .story/memory/MEMORY.zh-CN.md, .story/memory/local/MEMORY.md, .story/memory/local/MEMORY.zh-CN.md;' "${WORK_DIR}/update.log" || \
    fail 'the update does not report the memory indexes the hooks no longer read'
grep -qF "[STORY update] NOTE: the session hooks list a memory's Chinese twin as a second memory beside its English file: .story/memory/biber.zh-CN.md." "${WORK_DIR}/update.log" || \
    fail "the update does not report the memory's leftover Chinese twin"

# Codex and Kimi Code run the plugin copy made at install, so an update that
# brings a plugin tree names the install, one that changes it names the
# reinstall, and one that leaves it alone names neither. This thesis had no
# plugin tree, so both arrive; a second pass over one of them, edited, differs.
for tree in .codex/plugins/story .kimi-code/plugins/story; do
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

# A thesis can update just the status skill. Its new shared runtime must arrive
# even if that thesis has never received a full update containing the reader.
rm "${DOWN}/execs/scpts/inputs.sh"
git_quiet -C "${DOWN}" add execs/scpts/inputs.sh
git_quiet -C "${DOWN}" commit -m 'fixture without input reader'
run_update "${WORK_DIR}/status-only.log" --skill story-flow-status --harnesses none || {
    cat "${WORK_DIR}/status-only.log" >&2; fail 'status-only update failed';
}
cmp -s "${UP}/execs/scpts/inputs.sh" "${DOWN}/execs/scpts/inputs.sh" || fail 'status-only update omitted the input reader'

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

printf 'ok    execs/update.sh keeps thesis-owned files, installs commands/input reader/latexmkrc/.gitkeep, checks kept agy/codex configs without python3, enforces dirty-tree refusal and --force, and only requests plugin installation when shipped plugin files change\n'
