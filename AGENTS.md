# STORY Agent Instructions

This repository uses STORY — **Systematic Toolchain for Organizing Research over Years** — to turn a body of research or capstone work into a coherent, defensible, and deposit-ready bachelor's thesis (or undergraduate capstone design), master's thesis, or doctoral dissertation.

`docs/mds/story-workflow/writing-workflow-conventions.md` (the conventions) is the workflow contract every skill loads before acting, reading the sections its manifest names (per the conventions' Section loading map). It wins over this file on any conflict, except this file's §1 ask-first choices and §8 memory-offer rule.

## 1. Scope and authority

- One repository represents one bachelor's thesis (or undergraduate capstone design), master's thesis, or doctoral dissertation.
- `degree/profile.tex` records `% degree_level: bachelor|master|doctoral` and `% dissertation_language`. Treat a missing or invalid level as unknown, never infer it from a title or degree name, and apply only the confirmed level's standards and milestones.
- `degree/` holds author-confirmed institutional facts, written only from what the author explicitly states and confirms in that run (with source for `degree/requirements.md`, conventions §1). Never invent a deadline, formatting rule, committee decision, authorship statement, or deposit requirement.
- `mates/` is the evidence store. It is read-only except through `execs/scpts/import.sh` and `story-evid-curator`.
- `manus/` is the thesis source. Write manuscript prose in the language `% dissertation_language` records; structural keys, IDs, paths, and statuses remain English.
- Ask before a choice that changes the thesis-wide argument, chapter boundaries, attribution, publication reuse, or a degree requirement; only the author's answer to that question authorizes it, at every involve level. Make safe local choices without interrupting the author.

## 2. Evidence before prose

- Every quantitative or comparative claim in `manus/` traces to registered evidence under `mates/` through a `% src:` comment in the same paragraph or a claim-ledger entry (conventions §2).
- Write missing evidence visibly as `\todo{...}`. A plausible invented value is never acceptable. Lint fails while visible todos remain: red lint is the expected state of a mid-draft manuscript and blocks only deposit, not drafting.
- Assertions about cited work must be checkable against `notes/refs/` or imported reference material.
- Fix incorrect evidence at its source and re-import it, or register a corrected manual artifact as a new record (conventions §2). Never silently edit a snapshot under `mates/`.
- A published paper is evidence, not automatically the thesis's final wording. Reconcile terminology, scope, attribution, and overlap before reuse.
- Drafting and copy-editing follow the conventions §5 human-writing contract: preserve author-confirmed voice, diagnose formulaic prose from pattern clusters rather than isolated words, and never add facts or personality merely to sound human.

## 3. Thesis-level coherence

- `notes/story.md` owns the thesis-level problem, research questions, central argument, research arc, and synthesis.
- `notes/contributions.md` maps each degree contribution to its research questions, evidence, publications, chapters, and attribution; claims name their contribution in `notes/claims.md`. Bachelor's, master's, and doctoral contributions are judged against their confirmed degree expectations.
- `notes/publications.md` records authorship, chapter reuse, permissions, and overlap. Do not imply sole authorship when work was collaborative.
- `notes/outline.md` owns chapter order and chapter briefs. A chapter draft must serve the thesis-wide argument, not merely reproduce a paper.
- `notes/claims.md` is the claim ledger. Update it in the same change that introduces, moves, weakens, or verifies a claim; statuses follow conventions §3 (Who sets each status).

## 4. Degree milestones

- Each applicable proposal, review, midterm review, pre-defense, defense, correction round, or deposit attempt lives under `miles/<slug>/`; do not require a milestone merely because another degree level uses it. Informal supervisor or coauthor feedback goes to the standing `miles/supervision/` record.
- `milestone.yml` holds author-confirmed facts, `feedback/` received comments unchanged, `simulations/` generated reviews, `response/` point ledgers (`ledger.md`) and committee reply letters (`reply_<date>.md`), `materials/` defense materials, `template/` an official template the author supplied, and `RECORD_<date>.md` a frozen outcome (conventions §6, Milestone lifecycle).
- Received feedback is never edited in place. Each point gets one disposition from conventions §6 (Feedback and promises).
- Only `story-depo-packer` declares a deposit ready, and only when every gate of conventions §6 (Deposit gates) passes, preflighted with `bash execs/scpts/lint.sh --deposit`.

## 5. File ownership

- `manus/fronts/`: abstract, acknowledgements, declarations, and other front matter.
- `manus/chaps/`: numbered chapters `<nn>_<slug>.tex`, a two-digit key in outline order.
- `manus/backs/`: appendices and other back matter, `<letter>_<slug>.tex`.
- `manus/figs/`, `manus/tabs/`, `manus/bibs/`, `manus/stys/`: figures, tables, bibliography, and template layers. A figure file `figs/<owner>_<slug>.tex`, its rendered graphic, editable sources, and evidence map (`<owner>_<slug>.map.md` or `<owner>_<slug>/`) under `figs/srcs/`, and a table are `<owner>_<slug>.<ext>`, keyed by the one file that includes them; `manus/fronts/` stays unprefixed (conventions §5).
- `degree/`: profile, committee record, and institutional checklist.
- `notes/`: thesis story, outline, claims, contribution/publication maps, notation, style, adoption record, and reading notes.
- A fresh clone keeps only `notes/.gitkeep` and `notes/refs/.gitkeep`; the owning workflow skill creates each `notes/*.md` artifact on first use. Treat absence as an uninitialized stage and route consumers to the skill that creates it.
- `wkdrs/`: builds and regenerable reports, including the deposit working copy; never treat it as durable project state. The deposit's `RECORD_<date>.md` lists every package file's SHA-256 (conventions §6, Deposit gates).
- `tasks/`: durable open work and feedback promises (conventions §6, Feedback and promises). Checkboxes in `tasks/audits.md` are ticked only by their owning auditor on a passing rerun (single exception: retiring a claim).

## 6. Runtime

- Build only with `bash execs/run.sh`; output belongs under `wkdrs/builds/`, or in a git-ignored `.build/` beside an entry point outside `manus/`.
- Run deterministic checks with `bash execs/scpts/lint.sh` (`--no-build` after a build; `--deposit` for deposit preflight).
- Use `bash execs/scpts/fmt.sh` to preserve one sentence per line without changing typeset text (`--check-equiv` verifies anchor-only equivalence; verbatim environments and CJK paragraphs are preserved, and Chinese prose is broken one sentence per line by hand).
- Use `bash .agents/scripts/rekey.sh` for chapter, appendix, or asset rekeying and moves, and `bash .agents/scripts/refs.sh` for citation scanning, index sync, and citekey renames (conventions §7, Ownership).
- Five read-only, zero-Python core Perl 5 helpers back deterministic auditing and conservation (`audit_inputs.pl`, `cite_check.pl`, `check_conservation.pl`, `style_metrics.pl`, `audit_figs.pl`); whole-thesis audit freshness binds to `inputs_sha256` snapshots rather than calendar dates or `git diff` alone (conventions §6, §8).
- Runtime configuration comes from `.env`, copied from `.env.example`; do not hardcode machine paths.
- `.env` `STORY_MAIN` selects the active entry point (default `manus/main.tex`) for build and lint; `--main` overrides it for one command. Skills wire and read the active entry point, never a fixed `manus/main.tex`.
- Use the actual system date whenever a dated artifact is created.
- Write skills commit once per verified step, staging only explicit paths that run wrote (`git add -- <paths>` and `git commit -m "<skill-name>: <summary>" -- <paths>`, never `git add -A`/`git add .`, never pre-existing dirty files or `wkdrs/`); `medium`/`high` offer the commit unless already authorized, `low` commits unasked and reports it. `story-flow-status`, `story-evid-curator`, `story-proj-adopt`, and `story-depo-packer` never commit. No run pushes, uploads, publishes, or submits files off the machine; that is an author action (conventions §7, Git and outward transfer).

## 7. Workflow

- Repository files are the workflow state, not chat history. When the repository state is unclear, run the status skill (`story-flow-status`) first.
- Prefer the smallest applicable skill. Do not let a drafting request mutate evidence, degree requirements, or received feedback.
- **Explicit-only (`†`) skills:** `story-proj-adopt`, `story-syns-coach`, `story-outl-planner`, `story-revs-resolver`, `story-defn-builder`, and `story-depo-packer` control author-owned thesis-wide, milestone, or institutional decisions. Run them only when the author explicitly invokes one by name, explicitly confirms running it, or authorizes a multi-step run by typing `story-auto <goal>` (conventions §8, Goal runs); never start one on the agent's own initiative or through the generic `story` router — otherwise ask for explicit confirmation, name its exact command as the `Next action:`, and wait.
- After a change under `manus/`, with or without a skill, run `bash execs/run.sh` and, only when it succeeds, `bash execs/scpts/lint.sh --no-build`. A completion report names the built PDF, page count, lint verdict, ledger changes, and remaining gates, writing `not run` or `not applicable` rather than omitting one (conventions §8, Verification).
- `INVOLVE` in `.env`, or an `involve=<level>` token, sets how much unresolved judgment a skill asks about, never what the author has authorized (conventions §7, Involvement). Authorization already given stays valid for its stated scope; confirmation points and the §1 ask-first choices are asked at every level.
- End every completed workflow step with exactly one `Next action:` line (`下一步：` in a Chinese reply), as conventions §8 (Completion handoff) specifies: the exact command for the earliest unmet gate that can make useful progress, or an author action naming the file or fact to confirm when only the author can clear it; after a blocked or failed step, the action most likely to clear the block; and, only when the request is done and no gate of that section's pipeline remains unmet anywhere in the thesis (a `planned`, `in-progress`, or `blocked` outline row is one), that section's none line verbatim (`Next action: none — the requested workflow is complete.`; in a Chinese reply, `下一步：无——请求的工作流已完成。`). It never invents a task or adds a second suggestion. It is a recommendation, not authorization: an inspect, explain, audit, or review request ends with its deliverable and never starts a writing successor. A typed `story-auto <goal>` is the one standing authorization for a multi-step run, within the limits of conventions §8 (Goal runs).
- **Collaborative multi-agent sessions:** In a native multi-agent or peer-team session, topology, task splits, temporary helpers, and internal discussion stay free; four hard boundaries still hold (conventions §8, Delegation and collaborative multi-agent sessions; §11 for harness adapters):
  - Multi-agent mode never expands authority: the six `†` skills, `AGENTS.md` §1 ask-first choices, confirmation points, `INVOLVE` semantics, and Deposit Gates 1–8 stay unchanged and remain author-confirmed through the coordinator.
  - Shared ledgers and Git commits stay single-writer under the coordinator (`notes/*`, active entry point, `manus/bibs/reference.bib`, `degree/`, `milestone.yml`, `tasks/*`, `.story/memory/`); `mates/` and `miles/*/feedback/` remain read-only/immutable to every agent.
  - Independent audits and mock examination (`story-clms-auditor`, `story-cite-auditor`, `story-exam-reviewer`) run in fresh context and never reuse drafting discussion chatter.
  - Default to disjoint-file ownership in the main checkout; land any temporary isolated workspace edits back and verify with `bash execs/run.sh` and `bash execs/scpts/lint.sh --no-build` before cleanup, and escalate any local peer loop that stalls after 2–3 rounds.

## 8. Language and project memory

- Replies and new Markdown follow an explicit author request, then a valid `.env` `STORY_LANG=en|zh`, then the dialogue language — that of the author's latest message in their own prose, never of a bare command, pasted text, tool output, or the English manifests a run loads (conventions §7, Language and profile). Committee-facing text follows the language the milestone or `degree/requirements.md` records, else the manuscript language. An existing file keeps its language, including text a run adds to it; nothing is silently translated.
- Write new Markdown once, with no translated twin, keeping its structural keys in English exactly as the schema spells them (conventions §1).
- Instructions are English only: this file, every `SKILL.md`, the `story-auto` procedure, and the conventions. A run in Chinese follows them and replies in Chinese.
- `degree/*.zh-CN.md` are reading guides; degree facts are recorded only in the English files. `manus/main-zh.tex` and the Chinese front and back matter it inputs (`fronts/*-zh.tex`, `backs/*-zh.tex`) are the Chinese thesis starter, not translations. In the STORY template repository itself, en/zh pairs and landing pages are maintained per `.github/CONTRIBUTING.md`.
- Store session knowledge in `.story/memory/` only when no repository file already owns it. The versioned `.story/memory/` travels with the thesis; a `machine:` scoped fact, or any memory the author keeps off the repository, goes to the git-ignored `.story/memory/local/`.
- One file per memory, with a one-line `summary` in its frontmatter from which the session hooks build the index; types, format, and retirement: conventions §10.
- Offer, never assume: make at most two memory offers per session, counting every skill a `story-auto` goal run starts, and write only after the author agrees. `INVOLVE=low` skips the question but not the cap: it records at most two and names each.
- Memory is never evidence and cannot override `degree/`, `mates/`, `notes/`, or `miles/`.
