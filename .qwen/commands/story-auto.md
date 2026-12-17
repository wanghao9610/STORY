---
description: Pursue a stated thesis goal, starting each next STORY skill (including † skills) under this invocation's explicit grant
argument-hint: "GOAL [involve=low]"
---

Read `.agents/commands/story-auto.md` and follow it with this invocation: [{{args}}]

For an unmarked skill, read the Qwen-owned copy under `.qwen/skills/` in full and follow it. For a skill marked †, this `/story-auto` invocation is the author's explicit grant: announce one line first (what matched, which target), then dispatch one subagent (`agent`, without passing the parent session's model-resolver command) that reads `.qwen/skills/<name>/SKILL.md` in full and follows it with the resolved `involve=<level>` token, resolved language, and any per-target Q&A ledger, logging `what matched -> what ran -> what it wrote` in the decisions record, as the shared file says. Empty brackets mean no goal: ask for one.
