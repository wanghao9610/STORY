---
name: story-auto
disable-model-invocation: true
description: Pursue the thesis goal an explicitly invoked /story-auto request states, starting each next STORY skill — including the six marked † — under that invocation's explicit grant. Do not use unless the user typed /story-auto.
---

# Pursue a thesis goal

Read `.agents/commands/story-auto.md` from the current project root and follow it as the authoritative procedure.
Write the user-facing wording in the language the workflow conventions §7 resolve: the author's explicit request first, then a valid `STORY_LANG` in `.env`, then the conversation's language. `.agents/commands/story-auto.md` is the only procedure; its decisions do not change with the language.

Antigravity spells the shared file's invocations as written: `/story-auto <goal> [involve=<level>]` is this command, and `/story-<name> <argument>` starts a project skill from `.agents/skills/`.

For an unmarked skill, load and follow that `story-*` skill from the current project's `.agents/skills/`.
For a skill marked `†`, this `/story-auto` invocation is the author's explicit grant: announce one line first (what matched, which target), then dispatch one subagent (`invoke_subagent`) that reads `.agents/skills/<name>/SKILL.md` in full and follows it with the resolved `involve=<level>` token, resolved language, and any per-target Q&A ledger, logging `what matched -> what ran -> what it wrote` in the decisions record, as the shared file says. Keep every confirmation point, `AGENTS.md` §1 ask-first choice, and safety boundary of the shared file.

Keep `Model: "inherit"` as the strict default for `invoke_subagent` dispatches. Only pass a specific `Model` (a built-in tier or an exact enabled Gemini display name from the active session's `invoke_subagent` `Model` enum on `agy 1.6.2+`) when explicitly requested by the author — falling back strictly to `inherit` with a one-line disclosure if unavailable — and never pass the parent session's model-resolver command so each child resolves its own slug `model_id` via `SessionStart` `--resolve`.

When running inside `/swarm` or `/teamwork`, or when independent disjoint units can advance in parallel (conventions §8 & §11), coordinate workers under §8's boundaries: default to `workspace: "inherit"` on disjoint files, land and verify any `workspace: "share"` or `"branch"` edits with `bash execs/run.sh` and `bash execs/scpts/lint.sh --no-build` before `kill`, and invoke inline `run_workflow` only on demand for large-batch collection or physically isolated blind audits without crossing confirmation points.

If `.agents/commands/story-auto.md` is missing, report that the project does not contain the STORY goal-run procedure instead of guessing from this wrapper.
