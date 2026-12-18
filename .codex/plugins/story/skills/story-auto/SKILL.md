---
name: story-auto
description: Pursue the thesis goal an explicitly invoked $story-auto request states, starting each next STORY skill — including the six marked † — under that invocation's explicit grant. Do not use unless the user typed $story-auto.
---

# Pursue a thesis goal

Read `.agents/commands/story-auto.md` from the current project root and follow it as the authoritative procedure.
Write the user-facing wording in the language the workflow conventions §7 resolve: the author's explicit request first, then a valid `STORY_LANG` in `.env`, then the conversation's language. `.agents/commands/story-auto.md` is the only procedure; its decisions do not change with the language.

Adapt only its invocation spelling for Codex:

- `$story-auto <goal> [involve=<level>]` is this command.
- `$story-<name> <argument>` is the spelling where the shared file writes `/story-<name> <argument>`.

For an unmarked skill, load and follow that `story-*` skill from the current project's available skills.
For a skill marked `†`, this `$story-auto` invocation is the author's explicit grant: announce one line first (what matched, which target), then dispatch one subagent (`spawn_agent`, without passing the parent session's model-resolver command) that reads `.agents/skills/<name>/SKILL.md` in full and follows it with the resolved `involve=<level>` token, resolved language, and any per-target Q&A ledger, logging `what matched -> what ran -> what it wrote` in the decisions record, as the shared file says.

In multi-agent sessions (`spawn_agent` / parallel subagents), coordinate disjoint independent units under conventions §8 & §11, keeping blind audits and mock examinations isolated, shared ledgers and commits single-writer under the coordinator, and each worker resolving its own `model_id` against its own rollout.

If `.agents/commands/story-auto.md` is missing, report that the project does not contain the STORY goal-run procedure instead of guessing from the plugin package.
