#!/usr/bin/env bash
set -uo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# STORY SessionStart hook (Devin) — inject the runtime-reported model id into
# session context so skills record a real model_id instead of "unrecorded".
#
# Devin's SessionStart payload carries `source`, `session_id` and `prompt_id`
# only: no model field, and no transcript path a --resolve command could read
# later. The injected line has the writer copy an id the session's own context
# states outright, else write "unrecorded" (writing-workflow-conventions
# section 7). Registered under SessionStart in .devin/hooks.v1.json.

input=$(cat)

model=$(printf '%s' "$input" | story_json_field model 2>/dev/null || true)

if [ -n "${model:-}" ]; then
  ctx="STORY provenance: this session's runtime-reported model id is ${model}. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy this exact string verbatim; do not write 'unrecorded'."
else
  ctx="STORY provenance: the SessionStart payload carried no model id for this session. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
fi

# ctx carries the payload's model text, so it is encoded rather than assumed
# quote-free.
story_json_context devin SessionStart "$ctx"
