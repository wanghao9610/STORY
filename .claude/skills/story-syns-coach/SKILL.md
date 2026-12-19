---
name: story-syns-coach
disable-model-invocation: true
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(date +%Y-%m-%d), Bash(date +%F), Agent, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*)
description: Use before outlining, when the thesis lacks a coherent argument, or to record an author-supplied publication reuse or permission fact. Shapes the thesis problem, central argument, research questions, arc, synthesis, and degree contributions from the author's intent and registered evidence, with the contribution, publication, and claim maps. For chapter architecture, use story-outl-planner.
argument-hint: "[DESCRIPTION] [involve=high]"
---

# Shape the degree-level synthesis

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §2, §3, §4, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

**Inputs.** Resolve `% degree_level` from `degree/profile.tex` before framing the problem or contributions; if unknown, ask the author to confirm `bachelor`, `master`, or `doctoral` (recording author-stated and confirmed `degree/` facts with source per conventions §1) rather than inferring it. Apply the §1 level contract and any confirmed rubric in `degree/requirements.md` or a milestone's `requirements_source`; in `bachelor` mode, support both academic research bachelor's theses and engineering/capstone design theses (contributions `D001`+ may be scoped research findings, replications/analyses, or validated system designs/implementations). Load relevant registered evidence and existing synthesis records. When `notes/adopt.md` exists or `manus/chaps/` holds drafts, read `notes/adopt.md` and the draft's abstract, introduction, and conclusion as stated intent (not evidence) and propose their problem, research questions, and contributions for confirmation or correction. Interview the author only for what the repository cannot supply: thesis claim, contribution boundaries, attribution, exclusions, research arc, and each in-scope publication's permission or policy status with source.

**Record-only path.** A request that only records an author-supplied publication reuse or permission fact (with source) creates `notes/publications.md` if absent or updates only that row's cells per conventions §3, then stops without rerunning synthesis or changing `notes/story.md`.

**Records.** Never overwrite an existing file with a scaffold (conventions §1). Spell keys, headings, and column headers exactly as below, with IDs and formats from conventions §3:

- `notes/story.md`: frontmatter `status: discovery | finalized` and `updated: <system date>`; headings `One-sentence thesis`, `Research problem`, `Central argument`, `Research questions` (`RQ1`, `RQ2`, …), `Research arc`, `Thesis-level synthesis`, `Scope and limitations` (accept legacy `Doctoral problem` and `Cross-chapter synthesis` in an existing file, renaming only on confirmation);
- `notes/contributions.md`: `ID | Contribution | Research question | Evidence | Publications | Chapters | Attribution | Status`;
- `notes/publications.md`: `ID | Citation / artifact | Authors | Candidate chapters | Reused material | Permission / policy | Author contribution | Status`;
- `notes/claims.md`: conventions §3 columns.

Set statuses strictly per conventions §3 (Who sets each status):

- Match existing claim rows (including adopted rows) before adding one; once contribution IDs are confirmed, populate `Contribution` on existing rows.
- Retire directly **only** a `proposed` claim the author drops; if the author wants to drop an already-stated claim (e.g., an adopted `drafted` or `unsourced` row with `Stated in` populated), keep the row and route removing its manuscript text and retiring the claim to `story-chap-drafter`.
- Once `notes/outline.md` exists, leave `Chapters` and `Candidate chapters` to `story-outl-planner` (conventions §7, Ownership).
- For `notes/publications.md`: if no publications are in scope (the typical `bachelor` case), confirm absence once, write the dated confirmed-absence line cleanly (conventions §1), and set `none` in each contribution's `Publications` cell; when a publication later enters scope, replace the absence line with the standard table and update each affected contribution's `Publications` cell in `notes/contributions.md` (and set it back to `none` if every publication becomes `excluded`).

**Produce, confirm finalization, and commit.** Produce the one-sentence thesis, degree-appropriate problem and research questions, ordered research arc, proportionate synthesis, limitations/scope, publication map, and contribution/claim rows. Then explicitly present the central argument, contribution scope, and attribution to the author for confirmation: once confirmed in the same run, update `notes/story.md` from `status: discovery` to `status: finalized` and confirmed contributions to `confirmed` (never leaving `status: discovery` behind after the author has confirmed them). In `bachelor` mode, never inflate a scoped undergraduate study or capstone design into a master's or doctoral originality claim; in `master` mode, never inflate a bounded contribution into a doctoral originality claim; in `doctoral` mode, never waive confirmed originality or synthesis requirements. Choose no institutional rules or chapter files here. Commit once per run via explicit paths (`notes/{story,contributions,publications,claims}.md`, plus any author-confirmed `degree/` edits made in this run) with subject `story-syns-coach: <summary>` per §7 (Git and outward transfer).
