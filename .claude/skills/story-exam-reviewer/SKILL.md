---
name: story-exam-reviewer
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(bash execs/run.sh:*), Bash(execs/run.sh:*), Bash(bash execs/scpts/lint.sh --no-build:*), Bash(execs/scpts/lint.sh --no-build:*), Bash(perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check:*), Bash(perl .claude/skills/story-clms-auditor/scripts/audit_inputs.pl check:*), Bash(perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check:*), Bash(perl .claude/skills/story-cite-auditor/scripts/cite_check.pl check:*), Bash(pdfinfo:*), Bash(pdftotext:*), Bash(pdftoppm:*), Bash(date +%Y-%m-%d), Bash(date +%F), Agent, WebSearch, WebFetch, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*)
description: Use when a built thesis needs a mock examiner or committee review. Simulates a degree-appropriate examination of coherence, contributions, methods, evidence, literature, attribution, limitations, and presentation, and writes a report without editing the manuscript. For claim traceability, use story-clms-auditor; for citations, story-cite-auditor.
argument-hint: "[MILESTONE] [DESCRIPTION] [involve=<level>]"
---

# Run a degree-appropriate mock examination

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §3, §4, §5, §6 Milestone lifecycle, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

1. Resolve `% degree_level` (§1) and the milestone: the one named in the invocation (if `miles/<slug>/` does not exist, report that explicitly before falling back to none), else the active milestone (§6), else none.
2. Build the active entry point with `bash execs/run.sh`, and when it succeeds run `bash execs/scpts/lint.sh --no-build` (§8); also run a non-blocking audit-freshness pre-check (`perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check --has-current-all` and `perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check --has-current-all`), recording the PDF path, page count, lint verdict, and claims/citations `inputs_sha256` state in the examination report.
3. Read all core thesis ledgers and degree records before examining: `notes/story.md`, `notes/contributions.md`, `notes/publications.md`, `notes/outline.md`, `notes/claims.md`, `notes/notation.md`, `notes/style.md` (when present), `degree/committee.md`, and `degree/requirements.md`. Model examiners on `Confirmed: yes` rows in `degree/committee.md`, and take the rubric from the milestone's `requirements_source` and any confirmed grading criteria in `degree/requirements.md`; explicitly label any assumed examiner role or generic rubric.
4. Evaluate whether:
   - the central thesis is clear and sustained;
   - contributions meet the confirmed degree level's scope, significance, evidence, and attribution standard (§1): doctoral originality and cross-study synthesis, master's mastery and bounded contribution, or bachelor's foundational mastery, methodology or capstone/engineering execution, and reproducible evaluation;
   - reused publications form one coherent thesis rather than a bound paper collection (`Inclusion: as-published` chapters are judged by their preface, linking text, and thesis-wide synthesis, §5);
   - methodology is sound, claims match evidence, and the work is reproducible;
   - the thesis commands the literature and positions itself accurately;
   - synthesis, limitations, and generalization boundaries fit the degree level;
   - presentation holds up under the human-writing contract (conventions §5).
5. Write an executive verdict, build/lint summary, major and minor concerns, required clarifications, attacked claim and contribution IDs, and a defense question bank to `miles/<slug>/simulations/SIM_EXAM_<YYYY-MM-DD>.md` (or `wkdrs/reports/SIM_EXAM_<YYYY-MM-DD>.md` with no milestone, noting it is regenerable and can be archived unchanged into a milestone's `simulations/` via `story-revs-resolver`). If a file with today's date already exists there, append `_02`, `_03`, … (`SIM_EXAM_<YYYY-MM-DD>_02.md`) — never overwrite an earlier simulation report.

Never create a milestone, write into `feedback/` (§6), or edit the manuscript or ledgers. When writing into an existing milestone, commit once via explicit path (`miles/<slug>/simulations/SIM_EXAM_<date>*.md`, subject `story-exam-reviewer: <slug> mock exam`) per §7 (Git and outward transfer); when writing only to `wkdrs/reports/`, never commit.

**Delegation.** Run mock examination (and any parallel chapter- or rubric-scoped read-only collection) in fresh, blind context that never reuses drafting or editing discussion chatter; the coordinator compiles the single `SIM_EXAM_<YYYY-MM-DD>.md` report and owns any milestone commit (conventions §8).
