---
name: story-defn-builder
disable-model-invocation: true
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(bash execs/run.sh:*), Bash(execs/run.sh:*), Bash(bash execs/scpts/import.sh --diff:*), Bash(execs/scpts/import.sh --diff:*), Bash(bash execs/scpts/import.sh --check:*), Bash(execs/scpts/import.sh --check:*), Bash(pdfinfo:*), Bash(pdftotext:*), Bash(pdftoppm:*), Bash(date +%Y-%m-%d), Bash(date +%F), Agent, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*)
description: Use for an applicable pre-defense or final defense. Plans, builds, and checks the thesis defense narrative, an editable slide deck, and a question bank from verified thesis claims, registered evidence, and confirmed timing and rules. For a mock examination report, use story-exam-reviewer.
argument-hint: "[MILESTONE] [DESCRIPTION] [involve=high]"
---

# Build the degree defense

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §2, §3, §6 excl. Deposit gates, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

Resolve `% degree_level` (§1) and the milestone: named in the invocation, else the active milestone when it is an institutionally applicable `pre-defense` or `defense`; otherwise ask. Create a missing `milestone.yml` or update its status only per §6 (Milestone lifecycle). Read timing, languages, aspect ratio, deck format, and rules strictly from `milestone.yml` (including optional defense keys `language`, `slides_language`, `notes_language`, `talk_minutes`, `qa_minutes`, `aspect_ratio`, `deck_format`, §6) or the author; an official template only from `miles/<slug>/template/`; the rubric from `requirements_source` and `degree/requirements.md`; and the audience from `Confirmed: yes` rows in `degree/committee.md`. Label any assumed audience or rubric.

1. **Defense plan:** write `miles/<slug>/materials/` plan covering audience, central message, timing budget, degree-appropriate contribution sequence, evidence per major slide, transitions, limitations, closing claims, and any confirmed bilingual split (`slides_language` vs `notes_language`, keeping speaker notes synchronized per frame).
2. **Editable deck and build:** keep editable deck source at `miles/<slug>/materials/deck.<ext>`. For a LaTeX/Beamer deck, build with `bash execs/run.sh --main miles/<slug>/materials/deck.tex` (which honors the deck's `% !TeX program`, resolves `manus/stys//`, and writes into a git-ignored `.build/` beside `deck.tex`). Count **logical frames** (`\begin{frame}`), not raw overlay-inflated PDF pages, against `talk_minutes`, and report both logical frame count and PDF page count. Inspect the build `.log` for `Overfull \hbox`/`\vbox` warnings and, when `pdftoppm` is available, render dense/key slides to PNG inside `.build/` to check legibility, margins, contrast, and clipped figures. For non-LaTeX decks, report the build as `not applicable` and name the exported file checked.
3. **Claim and visual traceability:** ground every numeric or comparative slide claim in a `verified` claim and its registered evidence (§2); report any unverified claim as a defense risk rather than putting it on a slide. Reuse thesis figures/tables only if legible at presentation scale; simplified or redrawn visuals must preserve every value, scale, baseline, and comparison.
4. **Question bank and appendix:** explicitly ingest `miles/*/simulations/SIM_EXAM_*.md` (attacked claims, concerns, defense banks) and `miles/*/feedback/` plus `miles/*/response/ledger.md` alongside `notes/claims.md` and `notes/contributions.md` to build the Q&A bank and backup slides covering methods, assumptions, ablations, limitations, attribution, and future work.

Plan, slides, and speaker notes are committee-facing text (§7). Write only under `miles/<slug>/`, report unresolved defense risks explicitly, and report `lint: not applicable (defense deck)` in the completion report (§8).
