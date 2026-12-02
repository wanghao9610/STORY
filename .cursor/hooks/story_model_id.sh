#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# STORY sessionStart hook (Cursor) — inject the runtime-reported model id into
# session context so skills record a real model_id instead of "unrecorded".
#
# Cursor puts `model_id` (structured id) and `model` on the sessionStart payload,
# and injects the returned `additional_context` string into the conversation.
# When neither is present, the injected line has the writer copy an id the
# session's own context states outright, else write "unrecorded"
# (writing-workflow-conventions section 7). Registered under
# hooks.sessionStart in .cursor/hooks.json.

input=$(cat)

model=$(printf '%s' "$input" | story_json_eval 'x=get(r,"model_id"); if(!x || type(x)=="null") x=get(r,"model"); if(type(x)=="string") raw(x)' 2>/dev/null)

if [ -n "${model:-}" ]; then
  ctx="STORY provenance: this session's runtime-reported model id is ${model}. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
else
  ctx="STORY provenance: the sessionStart payload carried no model id for this session. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
fi

# ctx carries the payload's model text, so it is encoded rather than assumed
# quote-free.
story_json_context cursor SessionStart "$ctx"
