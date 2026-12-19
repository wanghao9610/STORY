---
name: story
description: Route an explicitly invoked /story request to exactly one bachelor's, master's, or doctoral STORY thesis workflow skill. With no request, show the current thesis status. Do not use unless the user typed /story, and not after a specific story-* skill has already been selected.
argument-hint: "[what you want to do]"
triggers:
  - user
---

# Route a STORY request

Read `.agents/commands/story.md` from the current project root and follow it as the authoritative routing roster.
Write the user-facing wording in the language the workflow conventions §7 resolve: the author's explicit request first, then a valid `STORY_LANG` in `.env`, then the conversation's language. `.agents/commands/story.md` is the only roster; its skill names and routing decisions do not change with the language.

Devin spells the roster's invocations as written: `/story` is this generic router, `/story-<name> <argument>` invokes the selected project skill from `.agents/skills/`, and `/story-auto <goal>` is the goal-run entry, which the user types.

Do not reproduce a selected skill's workflow from this router.
For an unmarked skill, load and follow that `story-*` skill from the current project's `.agents/skills/`.
For a skill marked `†`, never start it on your own: ask for explicit confirmation, show the exact `/story-<name> <argument>` invocation (with `involve=<level>` where the roster says to spell it out), and wait.

If `.agents/commands/story.md` is missing, report that the project does not contain the STORY routing roster instead of guessing from this wrapper.
