---
description: Pursue a stated thesis goal, starting each next STORY skill (including † skills) under this invocation's explicit grant
argument-hint: "GOAL [involve=low]"
---

Read `.agents/commands/story-auto.md` and follow it with this invocation: [$@]

For an unmarked skill, read the Pi-owned copy under `.pi/skills/` in full and follow it. For a skill marked †, this `/story-auto` invocation is the author's explicit grant: announce one line first (what matched, which target), then dispatch one subagent (`story_subagent` with `story-implementer`, or follow locally when extensions are untrusted) that reads `.pi/skills/<name>/SKILL.md` in full and follows it with the resolved `involve=<level>` token, resolved language, and any per-target Q&A ledger, logging `what matched -> what ran -> what it wrote` in the decisions record, as the shared file says. For independent disjoint units, `story_subagent` parallel (`tasks[]`) or staged (`chain[]`) modes may coordinate `.pi/agents/` (`story-auditor` read-only and context-isolated for blind audits/exams, `story-collector`, `story-implementer`) under conventions §8 & §11, falling back to sequential local runs when extensions are untrusted. Empty brackets mean no goal: ask for one.
