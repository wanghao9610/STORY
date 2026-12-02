#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# STORY SessionStart hook (Qwen Code) — inject the runtime-reported model id into
# session context so skills record a real model_id instead of "unrecorded".
#
# Qwen Code puts a `model` field on the SessionStart payload for every start
# reason it reports — startup, resume, clear and compact alike — so unlike Claude
# Code's copy of this hook there is no start shape that arrives without one. What
# it cannot cover is the same hole everywhere: /model switches the model without
# firing any hook, so a session that starts on one model and writes with another
# would record the one it started on.
#
# The floor under that is the session transcript. Qwen Code appends one record
# per model response to <project dir>/chats/<session_id>.jsonl, each carrying
# `type: "assistant"` and the `model` that wrote it, and the payload always names
# the file in `transcript_path`. The transcript is empty at SessionStart, so the
# read cannot happen here; instead the injected line hands the skill the command
# to run at the moment it needs the value, which is also the moment the answer is
# true. The SessionStart field is passed along to that command as the fallback
# for a transcript that has no assistant turn yet.
#
# Registered under hooks.SessionStart in .qwen/settings.json. Prints one JSON
# object whose additionalContext is added to context before the first prompt.

# --resolve <transcript_path> [session_model]: print the model id of the last
# assistant turn in a transcript, or nothing at all. Run on demand by skills, per
# the line injected below. Prints nothing rather than failing, so "unrecorded"
# stays the fallback.
#
# No sidechain filter is needed here, unlike Claude Code's copy: a Qwen subagent
# writes to its own transcript, named separately in the hook payload as
# `agent_transcript_path`, so this file holds main-loop turns only — which is the
# question this answers, namely which model is writing the artifact.
#
# session_model is what SessionStart reported. It stands in when the transcript
# names nothing yet, and never wins over an id the transcript does name — that
# difference is a mid-session switch, and the transcript is the one that saw it.
if [ "${1:-}" = "--resolve" ]; then
    transcript="${2:-}"
    session_model="${3:-}"
    resolved=""
    if [ -n "${transcript}" ] && [ -r "${transcript}" ]; then
        resolved=$(story_json_models qwen < "${transcript}" 2>/dev/null)
    fi

    if [ -n "${resolved}" ]; then
        printf '%s\n' "${resolved}"
    elif [ -n "${session_model}" ]; then
        printf '%s\n' "${session_model}"
    fi
    exit 0
fi

input=$(cat)

# Read one top-level string field from the payload.
payload_field() { printf '%s' "$input" | story_json_field "$1" 2>/dev/null; }

model=$(payload_field model)
transcript=$(payload_field transcript_path)
# The path the injected command carries is relative to the project root, not
# QWEN_PROJECT_DIR: every STORY skill runs its commands from the project root
# (`bash execs/...`), and a project directory with a space in it would split an
# absolute path into two words. The arguments go through the shell the agent
# runs the command in, which is often zsh: a transcript path with a space would
# split the same way, and a bare `[...]` suffix on a model id is a glob there,
# whose failed match aborts the whole command. So each is quoted for the shell.
self=".qwen/hooks/story_model_id.sh"
printf -v transcript_arg '%q' "${transcript:-}"
printf -v model_arg '%q' "${model:-}"

if [ -n "${transcript:-}" ]; then
    ctx="STORY provenance: read this session's model id when you record it, not from memory — the runtime states it at session start only, and /model changes it afterwards without saying so. Before you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), run: bash ${self} --resolve ${transcript_arg}${model:+ ${model_arg}} — then copy what it prints verbatim. If it prints nothing, copy the model id this session's own context states outright; write 'unrecorded' only when none is stated, and do not guess."
elif [ -n "${model:-}" ]; then
    ctx="STORY provenance: this session's runtime-reported model id is ${model}, and the runtime named no transcript to check it against later. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy this exact string verbatim; do not write 'unrecorded'. If you switch models mid-session, this string is the one you started with, not the one writing."
else
    ctx="STORY provenance: the SessionStart payload carried no model id for this session and named no transcript to recover it from. When you write a \`model_id\` (in STORY, a \`.story/memory/\` file's frontmatter; writing-workflow-conventions section 7), copy the model id this session's own context states outright, if it states one; otherwise write 'unrecorded'. Do not guess."
fi

# Encode context without losing quotes, backslashes or line breaks.
story_json_context hook SessionStart "${ctx}"
