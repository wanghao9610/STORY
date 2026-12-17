#!/usr/bin/env bash
# STORY UserPromptSubmit hook (Kimi Code) — inject the configured default model
# id into context once per session so skills record a real model_id instead of
# "unrecorded" (writing-workflow-conventions section 7).
# Dedup markers are isolated by UID and project-path hash under TMPDIR.
set -uo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || exit 0
root="$(cd -- "${here}/../.." 2>/dev/null && pwd -P)" || exit 0
source "${root}/.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }

input="$(cat)"

sid="$(printf '%s' "${input}" | story_json_field session_id 2>/dev/null || true)"

# Dedup only when we actually have a session id, isolated per UID and project.
if [ -n "${sid}" ]; then
    sid="${sid//[^A-Za-z0-9._-]/_}"
    uid="${UID:-$(id -u 2>/dev/null || printf 0)}"
    proj_hash="$(printf '%s' "${root}" | cksum 2>/dev/null | awk '{print $1}' || true)"
    [ -n "${proj_hash}" ] || proj_hash="0"
    marker_dir="${TMPDIR:-/tmp}/story_kimi_${uid}"
    mkdir -p -m 700 "${marker_dir}" 2>/dev/null || true
    if [ -d "${marker_dir}" ] && [ ! -L "${marker_dir}" ] && [ -O "${marker_dir}" ]; then
        marker="${marker_dir}/model_id_${proj_hash}_${sid}"
        [ -e "${marker}" ] && exit 0
        : > "${marker}" 2>/dev/null || true
    fi
fi

# Configured default model from config.toml (global; Kimi has no per-project config).
model=""
cfg="${KIMI_CODE_HOME:-$HOME/.kimi-code}/config.toml"
if [ -f "${cfg}" ]; then
    model="$(LC_ALL=C awk '
        /^[[:space:]]*default_model[[:space:]]*=/ {
            sub(/^[^=]*=[[:space:]]*/, "")
            sub(/\r$/, "")
            sub(/[[:space:]]*#.*$/, "")
            sub(/[[:space:]]+$/, "")
            if ($0 ~ /^".*"$/ || $0 ~ /^\047.*\047$/) $0 = substr($0, 2, length($0) - 2)
            print
            exit
        }
    ' "${cfg}" 2>/dev/null || true)"
fi

if [ -n "${model:-}" ]; then
    ctx="STORY provenance: this Kimi session's configured default model id is ${model}, read from config.toml. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy this exact string verbatim; do not write 'unrecorded'. If the model was overridden with kimi -m or /model, this string is the configured default, not the one writing."
else
    ctx="STORY provenance: no Kimi default model could be read from config.toml. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
fi

printf '%s\n' "${ctx}"
exit 0
