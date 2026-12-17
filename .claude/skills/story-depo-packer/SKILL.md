---
name: story-depo-packer
disable-model-invocation: true
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(bash execs/run.sh:*), Bash(execs/run.sh:*), Bash(bash execs/scpts/lint.sh:*), Bash(execs/scpts/lint.sh:*), Bash(bash execs/scpts/import.sh --diff:*), Bash(execs/scpts/import.sh --diff:*), Bash(bash execs/scpts/import.sh --check:*), Bash(execs/scpts/import.sh --check:*), Bash(perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check:*), Bash(perl .claude/skills/story-clms-auditor/scripts/audit_inputs.pl check:*), Bash(perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check:*), Bash(perl .claude/skills/story-cite-auditor/scripts/cite_check.pl check:*), Bash(perl .agents/skills/story-figs-designer/scripts/audit_figs.pl:*), Bash(perl .claude/skills/story-figs-designer/scripts/audit_figs.pl:*), Bash(latexmk:*), Bash(pdffonts:*), Bash(pdfinfo:*), Bash(pdftotext:*), Bash(shasum -a 256:*), Bash(sha256sum:*), Bash(date +%Y-%m-%d), Bash(date +%F), Agent, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git rev-parse:*), Bash(git tag:*)
description: Use only for a named deposit milestone of a finished thesis. Preflights every deposit gate against confirmed institutional requirements, packages the final PDF with a checksummed inventory, and writes the freeze record; never uploads, submits, pushes, commits, or changes the manuscript. For a read-only progress report, use story-flow-status.
argument-hint: "MILESTONE [DESCRIPTION] [involve=high]"
---

# Package the thesis deposit

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §3, §6, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

Resolve `% degree_level` (§1) and the **named**, institutionally applicable `deposit` milestone; if none is named, stop and ask for the milestone slug (never default to the active milestone or invent one). If `miles/<slug>/milestone.yml` does not yet exist, create it from author-confirmed facts (§6, Milestone lifecycle) and **stop before preflight/packaging** so the author can review and commit `miles/<slug>/milestone.yml` first (avoiding a Gate 8 clean-tree conflict on the first run).

**Preflight (Gates 1–8 of conventions §6).** Check Gate 8 first — `git status --porcelain -- manus degree notes mates tasks miles latexmkrc` plus the active `STORY_MAIN` if outside `manus/` — and record `git rev-parse HEAD` as the source commit. Then run `bash execs/run.sh` followed by `bash execs/scpts/lint.sh --deposit`, reporting every gate as pass or fail with its concrete evidence:

- **Deterministic checks (`lint.sh --deposit`):** validates build/lint/placeholders/UTF-8/labels/BibTeX, `notes/story.md` `status: finalized`, `notes/contributions.md` all non-retired `evidenced`, `notes/outline.md` all non-retired `ready`, `notes/claims.md` zero `drafted`/`unsourced`, `mates/` integrity (`ok`/`pinned`), `notes/publications.md` all non-`excluded` `cleared`, `degree/committee.md` all `Confirmed: yes`, `degree/requirements.md` zero unchecked boxes, non-`tasks/prose.md` zero unchecked boxes, Gate 5 project-wide `inputs_sha256` freshness via `perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check --has-current-all` (`wkdrs/reports/CLAIMS_*.md`) and `perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check --has-current-all` (`wkdrs/reports/CITES_*.md`), `miles/*/response/ledger.md` zero unsynced `planned`/`needs-author`, Gate 7 starter strings + `\copyrightyear{NNNN}` + `final` mode, and baseline `pdffonts`/`pdfinfo` checks.
- **Additional verification this skill performs:**
  - **Gate 1:** if lint did not check this milestone's `max_pages` directly, compare PDF page count against `milestone.yml` `max_pages` (never mutating milestone status during preflight); run `perl .agents/skills/story-figs-designer/scripts/audit_figs.pl` when figures exist to verify figure inventory, evidence maps, and render/source hashes; inspect `pdffonts` (all fonts embedded) and `pdfinfo` (`Title`, `Author`, page geometry) against confirmed institutional rules.
  - **Gate 2:** read every checked row in `degree/requirements.md` to confirm applicability, source, page/word counting rules, official template (`% official_template`), file naming, accessibility, size limit, embargo, and license.
  - **Gate 3 & Gate 7:** confirm every required approval and milestone fact is recorded, and inspect wired front/back matter to verify no residual starter prose remains.

This skill fixes nothing: if any gate fails, report every gate, route the earliest failure to its owner or name the author action (§7, §8), and do not freeze (never mark a failed preflight `blocked`).

**Package and freeze.** Only when every gate passes, ask the author to confirm freezing the package and whether to create a local freeze tag (both are confirmation points at every level, §7). Then:

1. copy the final PDF and required deposit files into `wkdrs/builds/deposit/<slug>/` and compute exact byte sizes and SHA-256 checksums for every file;
2. create a confirmed annotated tag on `<source commit>` (`git tag -a <name> -m "<message>" <source commit>`, never an implicit `HEAD`);
3. write `miles/<slug>/RECORD_<date>.md` (package inventory with path, size, and SHA-256; entry point and engine; `<source commit>` and clean-tree verification; `lint.sh --deposit` `Result:` line; freeze tag if created) and set `status: completed` in `milestone.yml` in the same change.

Institution-facing text (such as a cover note) follows §7 (Language and profile). Never commit, push, upload, submit, publish, or edit the thesis: ask the author to commit `RECORD_<date>.md` and `milestone.yml` and archive the packaged files outside the repository (§7).
