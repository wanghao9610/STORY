# STORY skill roots (Pi)

Pi can discover the same sixteen `story-*` skills from `.pi/skills/` and `.agents/skills/`. `.pi/settings.json` excludes the shared root so only the Pi-native copy is loaded and no name collision is reported.

If that exclusion is removed, follow `.pi/skills/`. The shared `.agents/skills/` root is deliberately tool-neutral; the Pi copy names Pi's own tools and the extensions below.

Skills are invoked as `/story-<name>` through `.pi/prompts/`, beside `/story` to route a request and `/story-auto <goal>` to pursue a goal across all sixteen skills under an explicit goal-run grant. `enableSkillCommands` is false, so there is no duplicate `/skill:story-<name>` command. This keeps the six explicit-only skills reachable directly only through their prompt templates (or inside a user-typed `/story-auto` run).

## What `.pi/extensions/` adds

- `story-hooks`: injects model-id provenance and the `.story/memory/` index before the first agent run (and after a model switch), and blocks git commands forbidden by STORY's git safety rules.
- `story_subagent`: delegates to `.pi/agents/` as `story-collector`, `story-implementer`, or `story-auditor`.
- `story_questionnaire`: asks one structured question with the recommended option marked.
- A confirmation gate for `rm -rf` (and flag variants such as `rm -fr` / `--recursive`), `sudo`, and `chmod 777`.

Pi's core has no plan mode, and this repository ships none. One the user installed is their switch; a skill cannot turn it on for them. While `edit` and `write` are both disabled, as such a mode leaves them, `story_subagent` refuses any agent that has `edit`, `write`, or `bash`; of the roster above only `story-auditor` still runs.

These extensions load only after the project is trusted. If one is unavailable, follow the skill's stated fallback without weakening any confirmation or evidence rule.
