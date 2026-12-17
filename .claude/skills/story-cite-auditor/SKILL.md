---
name: story-cite-auditor
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(bash .agents/scripts/refs.sh:*), Bash(.agents/scripts/refs.sh:*), Bash(perl .agents/skills/story-cite-auditor/scripts/cite_check.pl:*), Bash(perl .claude/skills/story-cite-auditor/scripts/cite_check.pl:*), Bash(perl ${CLAUDE_SKILL_DIR}/scripts/cite_check.pl:*), Bash(date +%Y-%m-%d), Bash(date +%F), Agent, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git rev-parse:*), Bash(git add:*), Bash(git commit:*)
description: Use to audit what a thesis already cites — citation keys, bibliography hygiene, literature assertions, missing citations, and cross-chapter consistency, checked against verified records and reading notes. Reports failures and never repairs prose. For adding or verifying a source record, use story-refs-curator.
argument-hint: "[CHAPTER | full] [DESCRIPTION] [involve=<level>]"
---

# Audit citations and literature assertions

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §2, §3, §6 Feedback & promises, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

Read-only on `manus/`, the bibliography, and reading notes. Audit a named chapter, a wired front- or back-matter file (`manus/fronts/...`, `manus/backs/...`), one citekey or a comma-separated list of citekeys, or the whole thesis (`full` or no target).

1. Run `bash .agents/scripts/refs.sh [--main PATH] --scan` to collect active `\cite*` keys, missing bibliography entries, unindexed entries, missing reading notes, duplicate DOIs, never-cited entries, and `Used in chapters` drift. If `manus/bibs/reference.bib` holds entries while `notes/refs/refs_index.md` is absent, report all entries as `unverified` and route to `story-refs-curator reconcile` (§1).
2. Verify that every citation key resolves, every cited-work assertion has the support §2 requires, and claim-bearing background statements carry appropriate citations. A claim-bearing assertion fails when its key is `stale` in `notes/refs/refs_index.md` or has neither a `content-verified` row nor an imported source checked in this run.
3. Detect duplicate records, incomplete identity fields, inconsistent citekeys, and secondary-source substitution. Never judge a work from its title or abstract alone when the manuscript makes a detailed claim.
4. In a thesis-wide run, also report cross-chapter citation drift, never-cited bibliography entries, and `Used in chapters` mismatches from `refs.sh --scan`.

Write a regenerable report under `wkdrs/reports/`, and reconcile `## Citations` in `tasks/audits.md` (created on first use, §6 — only this skill ticks `## Citations` on passing reruns): a thesis-wide run sets `Last full run: YYYY-MM-DD @<git-sha>` using `git rev-parse --short HEAD`; a chapter-scoped or targeted run with zero failures appends a dated pass note (e.g., `Chapter pass: <target> YYYY-MM-DD @<git-sha> (0 failures)`) without altering `Last full run:`. Route record, index, and reading-note failures to `story-refs-curator`, and prose or `\cite` placement to `story-chap-drafter`. Never add citations merely to increase the count.
