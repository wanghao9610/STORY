# `/story-auto` — pursue a stated thesis goal

Read `.agents/commands/story-auto.md` and follow it with whatever the user typed beside `/story-auto` in this message.

For an unmarked skill, read the Cursor-owned copy under `.cursor/skills/` in full and follow it. For a skill marked †, this `/story-auto` invocation is the author's explicit grant: announce one line first (what matched, which target), then dispatch one subagent (`Task`) that reads `.cursor/skills/<name>/SKILL.md` in full and follows it with the resolved `involve=<level>` token, resolved language, and any per-target Q&A ledger, logging `what matched -> what ran -> what it wrote` in the decisions record, as the shared file says. No text beside the command means no goal: ask for one.
