---
trigger: always_on
---

# Skill Roots for Devin

Guidelines for loading STORY skills from the several roots Devin scans without mixing incompatible instructions.

## 1. Follow the Tool-Neutral Copy

**When duplicate skills exist, Devin must use the copy under `.agents/skills/`.**

- Devin has no adapted skill tree in this repo: `.agents/skills/` is the copy its own skill loader reads natively, and the wording there names no tool — "your plan tool", "a read-only sub-agent" / "a writing sub-agent", "your question tool" — which maps to Devin's plan mode, `subagent_explore` / `subagent_general` profiles of `run_subagent`, and `ask_user_question`.
- Ignore sibling copies under `.claude/skills/`, `.codex/skills/` and any other imported root: they are written for those hosts' tool names and are not for Devin to act on. `.devin/config.json` turns off the documented import keys; whatever a loader still surfaces is cosmetic only.
- `.devin/skills/` holds two kinds of wrapper. `story` and `story-auto` delegate to the shared procedures under `.agents/commands/`. The 6 skills marked † in the conventions roster — `story-proj-adopt`, `story-syns-coach`, `story-outl-planner`, `story-revs-resolver`, `story-defn-builder`, `story-depo-packer` — each have a user-only wrapper of the same name, which shadows the shared manifest and reads it in full, so Devin starts them only when the user types them (or when a user-typed `/story-auto <goal>` run dispatches one via a subagent). Every other `story-*` skill is loaded from `.agents/skills/` directly.
