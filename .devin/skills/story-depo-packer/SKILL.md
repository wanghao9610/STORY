---
name: story-depo-packer
description: >-
  Use only for a named deposit milestone of a finished thesis. Preflights every deposit gate against confirmed institutional requirements, packages the final PDF with a checksummed inventory, and writes the freeze record; never uploads, submits, pushes, commits, or changes the manuscript. For a read-only progress report, use story-flow-status.
triggers:
  - user
---

Read `.agents/skills/story-depo-packer/SKILL.md` from the project root in full and follow it as this skill.

This copy exists so that Devin starts `story-depo-packer` only when the user types `/story-depo-packer`: the skill is marked † in the conventions roster, and the shared manifest it shadows carries no field that keeps Devin from starting it on its own. Pass the invocation through unchanged.
