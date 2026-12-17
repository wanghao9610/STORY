---
name: story-clms-auditor
description: Use before reviews, defense, or deposit, or after evidence changes, to audit a thesis's numbers, comparisons, and degree-contribution claims against source anchors, the claim ledger, and fingerprinted evidence. Read-only on the manuscript and evidence. For citation keys and literature assertions, use story-cite-auditor.
argument-hint: "[CHAPTER | CLAIM_ID[,CLAIM_ID...] | full] [DESCRIPTION] [involve=<level>]"
---

# Audit claims and numbers

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §2, §3, §6 Feedback & promises, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

Read-only on `manus/` and `mates/`. Audit a named chapter, a wired front- or back-matter file (`manus/fronts/...`, `manus/backs/...`), one claim ID or a comma-separated list (`C003,C007`), or the whole thesis (`full` or no target).

1. Follow each quantitative or comparative statement's `% src:` anchor (in prose, table rows, and figure evidence maps `manus/figs/srcs/<owner>_<slug>.map.md` or `<owner>_<slug>/`) and its `notes/claims.md` row (§2), confirm the cited file is registered evidence, and re-read the value and its context in this run.
2. Run `bash execs/scpts/import.sh --check` (or per-slug `--diff` for cited non-`manual` slugs) to verify local SHA-256 fingerprints and upstream freshness (§3). Treat an author-confirmed `- pinned: <commit>` entry (`pinned` / `pinned (upstream diverged)`) whose local SHA-256 matches as valid registered evidence while noting upstream divergence in the report. Report unreachable imported sources as staleness-unchecked, and route any `tampered`, `missing`, `unregistered`, or unpinned `stale` file to `story-evid-curator`.
3. Set claim status by verdict (§3, Who sets each status): `matched` → `verified` (appending `verified YYYY-MM-DD @<first 12 hex digits of cited file's SHA-256>` to `Notes`); `mismatched` with an author-confirmed narrower scope → `weakened` (noting narrowing and audit date; keeps an open `## Claims` failure line until a rerun finds narrowed prose `matched`); `unsourced` or any other `mismatched` → `unsourced` until prose or evidence is fixed. At `low`, an unconfirmed narrower scope stays `unsourced`, with proposed wording in the report.
4. Resolve `% degree_level` from `degree/profile.tex`; if unknown, stop before level-specific evaluation and route to the author action of confirming `degree/profile.tex` (§1) without promoting contributions. Otherwise verify each degree contribution is supported across mapped chapters, accurately attributes individual vs collaborative work, and matches the confirmed degree level (§1). Move contribution `Status` between `confirmed` and `evidenced` per §3, promoting only in a thesis-wide run when every non-retired mapped claim is `verified` (a `weakened` claim blocks promotion).

In the ledgers, modify only `Status` and `Notes` in `notes/claims.md` and `Status` in `notes/contributions.md`, routing all other fixes to their owners (§7, Ownership). Write detailed findings to `wkdrs/reports/`, and reconcile `## Claims` in `tasks/audits.md` (created on first use, §6 — only this skill ticks `## Claims` on passing reruns, except claim retirement): a thesis-wide run sets `Last full run: YYYY-MM-DD @<git-sha>` using `git rev-parse --short HEAD`; a chapter-scoped or targeted run with zero failures appends a dated pass note (e.g., `Chapter pass: <target> YYYY-MM-DD @<git-sha> (0 failures)`) without altering `Last full run:`.
