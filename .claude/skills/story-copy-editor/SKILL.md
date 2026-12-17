---
name: story-copy-editor
description: Use when thesis prose sounds formulaic or AI-generated or needs clearer voice, terminology, transitions, or notation consistency — polish one chapter, one front- or back-matter file, or the whole thesis without changing facts, numbers, citations, claims, or attribution. The style target creates or updates the author's style profile in notes/style.md without editing prose. To change what the thesis claims or cites, use story-chap-drafter.
argument-hint: "[CHAPTER | FILE | full | style] [DESCRIPTION] [involve=low]"
---

# Copy-edit the thesis

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §3, §5, §6 Feedback & promises, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

**Target.** Resolve one: a chapter, a front- or back-matter file wired into the active entry point (paired bilingual abstracts required by `degree/requirements.md`, such as `abstract.tex` + `abstract-zh.tex`, are edited together as one linked target kept consistent in voice, terminology, and scope, conventions §5), `full`, or `style`; with none, ask. Typing `full` confirms the whole-thesis pass (§7, Authorization) over all wired chapters and front/back matter (§5).

**Prose editing.** The human-writing contract (conventions §5) governs every prose pass: read `notes/style.md` (when present; absence does not block) and the author-confirmed samples it names, and never change a fact, number, citation, attribution, claim, or ledger row (§3). For prose targets, route an absent `notes/story.md`, `notes/outline.md`, or `notes/notation.md` to its first creator (§1) — **`style` mode is exempt** from those prerequisites and runs anytime.

A whole-thesis pass also checks duplicated related work, conflicting notation, and missing transitions. For a notation conflict, ask the author which form is canonical, then apply it to prose and `notes/notation.md`; at `low` (or if undecided), change neither and log a `tasks/prose.md` checkbox keyed by the term (routing to `story-chap-drafter` only when resolving it alters a technical claim or definition). Route anything beyond prose to its owner (§7, Ownership).

**Formatting, verification, and `tasks/prose.md`.** After editing English `.tex` files, run `bash execs/scpts/fmt.sh <files>` to keep one sentence per source line (break Chinese prose one sentence per line by hand), then build and lint (§8). In `style` mode, report build and lint as `not applicable`. Log durable prose follow-ups as checkboxes in advisory `tasks/prose.md`, ticking any line this run resolves — and when a chapter rewrite has superseded an earlier `tasks/prose.md` item so it no longer applies, tick it with `— done YYYY-MM-DD: superseded by chapter revision` (§6).

**`style`** updates `notes/style.md` without editing prose and never overwrites an existing profile with a scaffold. When absent, create it with fields for manuscript language (`en | zh`, mirroring `% dissertation_language` in `degree/profile.tex`, which wins on conflict), authorial voice, author-confirmed sample paths, sentence and paragraph rhythm, terminology preferences (canonical terms live in `notes/notation.md`), acronym policy, chapter-opening pattern, transition preferences, first-person policy, qualification and claim-strength practice, punctuation practice, preserved quirks, cross-chapter signposting, citation style, and project-specific watch patterns (`none` marks only a confirmed absence of a rule). Profiling a named sample confirms only its path: record the path, propose suggested field wording in the report, and write a field only after the author confirms that wording (at `low`, write no field from the sample, preserve existing text, and report it).
