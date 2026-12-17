---
name: story-evid-curator
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(bash execs/scpts/import.sh:*), Bash(execs/scpts/import.sh:*), Bash(shasum -a 256:*), Bash(sha256sum:*), Bash(date +%Y-%m-%d), Bash(date +%F), Agent, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git check-ignore:*)
description: Use when thesis evidence under mates/ must be imported, registered, refreshed, or integrity-checked with provenance and fingerprints, from STAR/STAGE/STORY sources or manual research artifacts. Never edits evidence in place and never writes the claim ledger.
argument-hint: "[check | import source=<path> [slug=<name>] | register path=<file>...] [DESCRIPTION] [involve=low]"
---

# Curate thesis evidence

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §2, §3, §6 Feedback & promises, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

Choose one mode:

- `check` (default, read-only): run `bash execs/scpts/import.sh --check` to verify every manifest entry's full SHA-256, separate local `tampered` files from upstream `stale` files via per-slug `--diff`, recognize `- pinned: <commit>` entries (`pinned` / `pinned (upstream diverged)`), and list `missing` or `unregistered` files (conventions §3). Report any unreachable imported source as staleness-unchecked.
- `import source=<path> [slug=<name>]`: run `bash execs/scpts/import.sh --source <path> [--slug <name>]` (using `.env` `RESEARCH_HOME` as the portable source root when applicable, which records `$RESEARCH_HOME/<rel>` in `mates/MANIFEST.md`). Reusing a slug refreshes it and prints per-file `added`, `updated <old12> -> <new12>`, and `unchanged` lines. Replace placeholder `covers:` when the author supplies coverage, and re-confirm curated `covers:` for any `updated` file.
- `register path=<file>...`: after one batch confirmation of each file's origin, owner (attribution, `AGENTS.md` §1 — asked at every involve level), creation date (`YYYY-MM-DD`, or `unknown` only if confirmed), and coverage, run `bash execs/scpts/import.sh --register --path <file>... [--note <text>]`. It atomically copies outside files into `mates/manual/` (or fingerprints an unregistered file already there without self-copying), refuses to overwrite an existing registered file (register a corrected manual artifact under a new filename, conventions §2), flags files matching `git check-ignore`, and warns on files over 10 MB.
- `pin <mates-path> reason=<text>` (or during `check` when upstream diverged intentionally): only after explicit author confirmation (a confirmation point at every involve level), append `- pinned: <source-commit> (<reason>)` to that entry in `mates/MANIFEST.md` so `import.sh --check` and `story-clms-auditor` keep the snapshot valid while still reporting upstream divergence.

A manifest entry is `## <path under mates/>` with `- source-type:`, `- source:`, `- source-commit:` (`n/a` if none), `- sha256:`, `- imported:` (system date), `- covers:`, optional `- pinned:`, and for `manual` entries `- owner:` and `- created:`. `covers:` is never evidence for a claim: drafting skills must still read the file.

Never edit content under `mates/` in place (conventions §2), never edit `manus/` or `notes/claims.md`, and never commit (`mates/` imports and registrations stay in `git status` for author review before committing, conventions §7). Whenever a refresh outputs `updated` files, run `bash execs/scpts/import.sh --impact <mates-path>...` to identify every affected claim ID and `% src:` location, and hand the claim IDs as one comma-separated list (`story-clms-auditor C003,C007`) to `story-clms-auditor` (conventions §3). When an import seeds `manus/bibs/reference.bib`, route it to `story-refs-curator reconcile`. Tick any non-audit `tasks/` line this change resolves (conventions §6), but never tick `tasks/audits.md` — only `story-clms-auditor` ticks `## Claims` after re-auditing. `Next action:` names the earliest remaining gate (conventions §8).
