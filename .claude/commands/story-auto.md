---
description: Pursue a stated thesis goal, starting each next STORY skill (including † skills) under this invocation's explicit grant
argument-hint: "GOAL [involve=low]"
disable-model-invocation: true
---

Read `.agents/commands/story-auto.md` and follow it with this invocation: [$ARGUMENTS]

Start an unmarked skill with the Skill tool, so the Claude-only frontmatter rendered into its Claude-owned copy applies, such as `effort: medium` on `story-flow-status`. For a skill marked †, this `/story-auto` invocation is the author's explicit grant: announce one line first (what matched, which target), then dispatch one subagent (`Agent`, `subagent_type: general-purpose`, without passing the parent session's `--resolve` provenance command since `SubagentStart` supplies the delegate's own) that reads `.claude/skills/<name>/SKILL.md` in full and follows it with the resolved `involve=<level>` token, resolved language, and any per-target Q&A ledger, logging `what matched -> what ran -> what it wrote` in the decisions record, as the shared file says. In an Agent Teams or parallel `Agent` session, advance disjoint independent units under conventions §8 & §11 (keeping blind audits/mock examinations in fresh `Agent`/`Explore` subagents, shared ledgers and commits single-writer under the coordinator, and all `†` / confirmation boundaries intact). Empty brackets mean no goal: ask for one.
