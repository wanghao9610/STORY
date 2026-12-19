---
name: story
description: Route an explicitly invoked /story request to exactly one bachelor's, master's, or doctoral STORY thesis workflow skill. With no request, show the current thesis status. Do not use after a specific story-* skill has already been selected.
disableModelInvocation: true
---

# Route a STORY request

Read `.agents/commands/story.md` from the current project root and follow it as the authoritative routing roster.
Write the user-facing wording in the language the workflow conventions §7 resolve: the author's explicit request first, then a valid `STORY_LANG` in `.env`, then the conversation's language. `.agents/commands/story.md` is the only router; its decisions do not change with the language.

Adapt only its invocation spelling for Kimi Code:

- `/story` (shorthand for `/skill:story`) is this generic router.
- `/skill:story-<name> <argument>` invokes the selected project skill where the roster writes `/story-<name> <argument>`.
- `/story-auto <goal>` (shorthand for `/skill:story-auto`) stays as the roster writes it: this plugin's goal-run entry, which the author types.

Do not reproduce a selected skill's workflow from this router.
For an unmarked skill, start it with the Skill tool and follow the Kimi-owned copy from the current project's available skills.
For a skill marked `†`, never start it on your own: ask for explicit confirmation, show the exact `/skill:story-<name> <argument>` invocation (with `involve=<level>` where the roster says to spell it out), and wait.

If `.agents/commands/story.md` is missing, report that the project does not contain the STORY routing roster instead of guessing from the plugin package.
