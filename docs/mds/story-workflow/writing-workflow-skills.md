# Writing Workflow Skills Guide

**Language:** English | [简体中文](writing-workflow-skills.zh-CN.md)

STORY provides sixteen connected thesis-workflow skills that turn academic research or engineering/capstone work into a defensible, deposit-ready bachelor's thesis (or undergraduate capstone design), master's thesis, or doctoral dissertation: a repository wired to one or more research/paper projects or standalone evidence, a read-only fingerprinted evidence store under `mates/`, an author-confirmed degree profile and institutional checklist under `degree/`, a thesis-level narrative whose degree contributions and reused publications are tracked separately from claims, an outline with chapter briefs and owner-keyed visual plans, evidence-bound chapters and tables and figures, a verified bibliography and reading-note base, prose polished without moving a single fact or number, deterministic zero-Python claims and citations audits bound by `inputs_sha256`, a degree-appropriate mock examination, an immutable feedback-and-promise loop, an optional defense deck, and a deposit preflight and freeze record.

This guide is one tight reference per skill. The rules every skill shares — sources of truth, degree-level contract, lazy creation, evidence anchors, record statuses, publication reuse, chapter and file naming, the [human-writing contract](writing-workflow-conventions.md#human-writing-contract), milestones and Deposit Gates 1–8, git auto-commit and outward-transfer rules, verification, project memory, and harness adapters — live in [writing-workflow-conventions.md](writing-workflow-conventions.md); each skill loads only the sections its manifest names via the conventions' top-level `Section loading map`. A fresh clone ships no prefilled `notes/*.md` files: each owning skill creates its artifacts on first use, and downstream consumers treat absence as an uninitialized stage.

## The pipeline

```text
an existing thesis draft, or a fresh clone
  → story-proj-adopt †: safely copy and map an existing draft into STORY layout,
    seed unsourced claims, verify build (never commits)

institutional facts (author-confirmed in degree/profile.tex, requirements.md, committee.md)
  % degree_level: bachelor | master | doctoral   % dissertation_language: en | zh

evidence (STAR / STAGE / STORY / generic repos, or manual files)
  → story-evid-curator: snapshot, register, pin, integrity-check — mates/MANIFEST.md (never commits)

thesis synthesis & structure
  → story-syns-coach †: notes/story.md, contributions.md, publications.md, claims.md
  → story-outl-planner †: notes/outline.md, notation.md, chapter scaffolds, rekey.sh
  → story-refs-curator: manus/bibs/reference.bib, notes/refs/, refs.sh --sync-index

  ┌─ the drafting loop — re-entered per chapter, front/back matter, table, figure ┐
  │  → story-chap-drafter: draft/revise one file (or trace % src: anchors)        │
  │  → story-tabs-builder: tables from mates/ evidence, % src: per row, table-design │
  │  → story-figs-designer: plan/explore/refine/proof/harmonize + fig_render/check │
  │  → story-copy-editor: natural EN/ZH prose + check_conservation + style_metrics│
  └───────────────────────────────────────────────────────────────────────────────┘

audits — deterministic, zero-Python, inputs_sha256-bound
  → story-clms-auditor: numbers & contributions ⇄ mates/ (audit_inputs.pl)
  → story-cite-auditor: \cite keys, bib hygiene & assertions ⇄ notes/refs/ (cite_check.pl)

examination, feedback, defense & deposit — per applicable miles/<slug>/
  → story-exam-reviewer: degree-appropriate mock examination → simulations/
  → story-revs-resolver †: immutable feedback/ → response/ledger.md (R001+), reply, promises
  → story-defn-builder †: defense narrative, editable deck, Q&A bank → materials/
  → story-depo-packer †: lint.sh --deposit (Gates 1–8), checksummed bundle, RECORD, optional freeze tag

  ⌾ story-flow-status: read-only scan across the whole repository —
    degree profile, integrity, inputs_sha256 audits, tasks, build/lint, and one Next action:
```

The pipeline is iterative rather than linear. `story-proj-adopt` runs only when absorbing an existing draft. `story-evid-curator` repeats whenever upstream research advances (`import.sh --diff`, `--check`, `--impact`). The drafting loop repeats per chapter, front/back-matter file, table, figure, and feedback promise; `story-clms-auditor` and `story-cite-auditor` are cheap to rerun whenever numbers or citations change; and milestone skills run only for milestones the confirmed degree level and institution actually require (informal supervisor/coauthor notes live in standing `miles/supervision/`).

![STORY thesis workflow: fifteen skills in the order they run in plus one that reads across them, what each one writes, and how the drafting loop and the correction loop close](../../srcs/story-writing-workflow.png)

| Skill | Use it when | Primary output |
| --- | --- | --- |
| `story-proj-adopt` † | An existing thesis or Overleaf export must enter STORY safely | `notes/adopt.md`, copied and mapped sources, seeded `notes/claims.md` (never commits) |
| `story-evid-curator` | Evidence must be imported, registered, refreshed, pinned, or checked | `mates/` and `mates/MANIFEST.md` (never commits) |
| `story-syns-coach` † | The thesis problem, argument, questions, arc, contributions, or reuse map need confirmation | `notes/story.md`, `contributions.md`, `publications.md`, `claims.md` |
| `story-outl-planner` † | The thesis story must become a chapter architecture and visual plan | `notes/outline.md`, `notes/notation.md`, chapter scaffolds (uses `.agents/scripts/rekey.sh`) |
| `story-chap-drafter` | One chapter or front/back-matter file needs evidence-bound drafting, revision, or anchor-only `trace` | One `manus/chaps/`, `manus/fronts/`, or `manus/backs/` file and synchronized ledgers |
| `story-tabs-builder` | An evidence-backed LaTeX table is needed | `manus/tabs/<owner>_<slug>.tex` (`references/table-design.md`, `degree/requirements.md` precedence, `fig_render.pl table`) |
| `story-figs-designer` | A visual system (`plan`) or traceable figure (`explore`/`refine`/`proof`/`harmonize`) is needed | `manus/figs/<owner>_<slug>.tex`, `figs/srcs/<owner>_<slug>.{html,py,...}`, `.map.md`, `notes/style.md` `## Visual` (`fig_render.pl`, `fig_check.pl`, `audit_figs.pl`) |
| `story-refs-curator` | Sources must be fetched, verified, read, reconciled, or deduplicated | `manus/bibs/reference.bib`, `notes/refs/`, synced via `.agents/scripts/refs.sh` |
| `story-copy-editor` | Prose voice, formulaic clusters, terminology, transitions, or `notes/style.md` need work | Conserved manuscript edits (`check_conservation.pl`, `style_metrics.pl`), `tasks/prose.md`, or `notes/style.md` |
| `story-clms-auditor` | Numbers, comparisons, and contribution claims need traceability auditing | Ledger verdicts, `inputs_sha256` `CLAIMS_*.md` (`audit_inputs.pl`), `tasks/audits.md` |
| `story-cite-auditor` | Citation keys, bib hygiene, or literature assertions need checking | `inputs_sha256` `CITES_*.md` (`cite_check.pl`, `refs.sh --scan`), `tasks/audits.md` |
| `story-exam-reviewer` | The built thesis needs a degree-appropriate mock examination | `miles/<slug>/simulations/SIM_EXAM_<date>.md` (or `wkdrs/reports/` when no milestone applies) |
| `story-revs-resolver` † | Supervisor, committee, examiner, defense, correction, or deposit feedback or an outcome arrived | Immutable `feedback/`, `response/ledger.md` (`R001`+), `reply_<date>.md`, promises, outcome `RECORD_<date>.md` |
| `story-defn-builder` † | An applicable pre-defense or defense narrative, deck, and Q&A bank are needed | Defense plan, editable deck, and Q&A bank under `miles/<slug>/materials/` |
| `story-depo-packer` † | A named deposit milestone is ready for Gates 1–8 preflight and freeze | `lint.sh --deposit` preflight, checksummed bundle, `RECORD_<date>.md`, optional local freeze tag (never commits) |
| `story-flow-status` | The current thesis state or next step is unclear | Read-only status summary (`scan.sh`) and one `Next action:` (never commits) |

## Invoking the skills

| Tool | Skill root | Invocation | Example |
| --- | --- | --- | --- |
| Antigravity | `.agents/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Claude Code | `.claude/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Codex | `.agents/skills/` | `$story-<name>` | `$story-chap-drafter 03_method` |
| Cursor | `.cursor/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Devin | `.agents/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| DSH | `.dsh/skills/` | `/skill:story-<name>` | `/skill:story-chap-drafter 03_method` |
| Kimi Code | `.kimi-code/skills/` | `/skill:story-<name>` | `/skill:story-chap-drafter 03_method` |
| Pi | `.pi/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Qwen Code | `.qwen/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |

All nine harnesses expose the same sixteen skills from the single neutral source under `.agents/skills/` (loaded natively by Antigravity, Codex, and Devin, and ported by `.github/scripts/port.sh` into the six named harness trees). The generic `/story` (`$story` in Codex) router reads `.agents/commands/story.md` and selects one matching skill for a plain-language request.

Six skills — `story-proj-adopt`, `story-syns-coach`, `story-outl-planner`, `story-revs-resolver`, `story-defn-builder`, and `story-depo-packer` — are explicit-only (`†`): they govern thesis-wide structure, milestone decisions, or deposit finalization. The generic `/story` router never starts them on its own — run one only when you invoke it explicitly (or inside a user-typed `/story-auto <goal>` run, whose explicit grant covers all sixteen skills). Named harness manifests carry `disable-model-invocation: true`, Codex carries `allow_implicit_invocation: false` under `.codex/skills/` (linked into `.agents/skills/`), Cursor pins them in `.cursor/rules/skill-roots.mdc`, Devin shadows each with a `triggers: [user]` wrapper under `.devin/skills/`, and `AGENTS.md` §7 guards Antigravity.

Every skill takes `<skill> [TARGET] [DESCRIPTION] [involve=<level>]`. `involve=low|medium|high` is stripped first (overriding `.env` `INVOLVE` for that run without revoking prior authorization or skipping confirmation points or `AGENTS.md` §1 ask-first choices); the target resolves per the skill's rules; and any remaining text is a free-text description steering intent within the skill's documented bounds ([conventions §7](writing-workflow-conventions.md#7-interaction-language-and-provenance)). Claude Code and Qwen Code display per-skill `argument-hint` in their skill menus, Pi in `.pi/prompts/*.md`, and Devin on its `/story` and `/story-auto` wrappers; Claude Code also runs read-only `story-flow-status` with `model: sonnet`, `effort: medium`, `context: fork`, `background: false`. All instructions and `references/*.md` are English-only; a run whose language resolves to Chinese (`STORY_LANG=zh` or dialogue language) follows them, replies in Chinese, and writes new Markdown in Chinese while keeping manuscript prose bound to `degree/profile.tex` (`% dissertation_language`).

Write skills commit **once per verified step**, staging only the explicit paths that run wrote (`git add -- <paths>` and `git commit -m "<skill-name>: ..." -- <paths>`, never `git add -A`, never pre-existing dirty files or `wkdrs/`, never `git push`): `medium`/`high` offer the commit unless already authorized, while `low` commits unasked and reports it. Four skills never commit: `story-flow-status`, `story-evid-curator`, `story-proj-adopt`, and `story-depo-packer` ([conventions §7](writing-workflow-conventions.md#7-interaction-language-and-provenance)).

After every completed step, the report closes with exactly one localized `Next action:` line naming the owning skill and concrete target or command for the earliest unmet gate (spelling out `involve=<level>` when recommending a level different from `.env`), the required author action when only you can clear it, or `Next action: none — the requested workflow is complete.` when no gate remains anywhere in the thesis. This recommendation does not authorize another skill to run. A status, audit, or review-only request ends with its report and never starts a writing successor.

One command stands outside the roster: `story-auto <goal> [involve=<level>]` is the author's explicit goal-run grant, pursuing a stated goal (such as `story-auto chapter 3 drafted and audited`) across all sixteen skills needed for that goal — including the six explicit-only (`†`) skills — one unit of work per start. When the next step is a `†` skill, it announces one line first, dispatches one subagent reading that skill's harness-owned `SKILL.md` in full with the resolved `involve=` token, logs `what matched -> what ran -> what it wrote` in the decisions record, and maintains a per-target Q&A ledger across multi-turn dialogue restarts. Before looping, it snapshots `git status --porcelain` (refusing to overwrite pre-existing uncommitted shared ledgers or target files), enforces a read-only/audit/review goal guard (never starting a writing successor for read-only/audit/review goals), skips redundant evidence/audit checks when `inputs_sha256` or `MANIFEST.md` is already current, and batches ready sibling tables/figures before `story-chap-drafter` while capping repeats per `(skill, target, mode, trigger)` at 2 starts (only after durable progress, never 3). Every confirmation point and `AGENTS.md` §1 ask-first choice still asks and waits (stopping and reporting verbatim in headless runs); it stops at any author action, dirty-ledger conflict, or out-of-grant action. Each started write skill keeps its own explicit-path commit step, while `story-auto` itself never commits, pushes, uploads, submits, tags, imports evidence into `mates/`, invents institutional/degree facts (`degree/`, `milestone.yml`), writes or edits received feedback under `miles/*/feedback/`, declares deposit readiness outside `story-depo-packer` passing `lint.sh --deposit`, or waits for green lint ([conventions §8, Goal runs](writing-workflow-conventions.md#goal-runs); [`.agents/commands/story-auto.md`](../../../.agents/commands/story-auto.md)).

Eight parallel-friendly skills (`story-chap-drafter`, `story-tabs-builder`, `story-figs-designer`, `story-refs-curator`, `story-copy-editor`, `story-clms-auditor`, `story-cite-auditor`, `story-exam-reviewer`) and `story-auto` also support parallel delegation and native multi-agent sessions (Antigravity `/swarm`, `/teamwork`, and on-demand inline `run_workflow`; Claude Code Agent Teams; Codex multi-agent; Kimi Code `AgentSwarm`; Pi `story_subagent`; and subagent compatibility elsewhere) without adding a third command. Disjoint chapters, tables, figures, reading-note batches, or read-only audit scopes may run in parallel while five hard boundaries hold ([conventions §8](writing-workflow-conventions.md#delegation-and-collaborative-multi-agent-sessions) and [§11](writing-workflow-conventions.md#multi-agent-adapters)): free internal collaboration, skills as outcome contracts, disjoint-file main-checkout default (any isolated workspace landed and verified via `run.sh` + `lint.sh` before cleanup), single-writer shared ledgers and Git commits under the coordinator with `mates/` read-only and `miles/*/feedback/` immutable, blind audits and mock examinations isolated from drafting chatter, no authority escalation over `†` skills or Deposit Gates 1–8, and a 2–3 round stall fuse; `/swarm` and `/teamwork` prompts also participate in `involve=` permission hooks with `.env` reset when `involve=` is omitted. On Antigravity (`agy 1.6.2+`), `invoke_subagent` keeps `Model: "inherit"` as the strict default and honors explicit author requests for an enabled Gemini model from the active `Model` enum (falling back strictly to `inherit` if unlisted, with independent child `SessionStart` `--resolve` slug provenance); `run_workflow` stays on the four built-in tiers (`inherit`, `flash_lite`, `flash`, `pro`), while `/swarm` supports concrete worker pinning across `swarm(action="models", all=true)`.

## The skills

### story-proj-adopt

Explicit-only (`†`). Brings an existing thesis draft or Overleaf export under STORY without disturbing originals. It inventories entry points, chapters, assets, bibliography engine (`natbib` or `biblatex`), institutional classes, and >10 MB assets read-only; confirms `% degree_level` before level-specific mapping; requires you to commit a pre-adoption checkpoint (`pre_adoption_commit`); copies — never moves — files into the confirmed `<key>_<slug>` layout; records `notes/adopt.md` and any unresolved mappings in `tasks/adopt.md`; seeds `notes/claims.md` with existing quantitative/comparative statements as `unsourced` (or `drafted` where evidence is already registered); and verifies the resulting build and lint. Never commits so you review the adopted tree first.

### story-evid-curator

The evidence gate. Imports selected artifacts from STAR, STAGE, STORY, or structured generic repositories under `mates/<slug>/` via `execs/scpts/import.sh` (storing portable `$RESEARCH_HOME/<rel>` source paths and preserving curated `covers:` and author-confirmed `- pinned: <commit>` lines), registers standalone drops into `mates/manual/` after confirming origin/owner/date/coverage, runs `import.sh --check` / `--diff` to separate local `tampered` files from upstream `stale` files, pins intentionally frozen snapshots on confirmation, and traces refreshed files to affected claims via `import.sh --impact`. Never edits `mates/` in place, never writes `notes/claims.md`, and never commits so imported evidence stays visible in `git status` for author review.

### story-syns-coach

Explicit-only (`†`). Shapes the thesis-level narrative after confirming `% degree_level` (`bachelor`, `master`, or `doctoral`) in `degree/profile.tex`, covering both academic research theses and undergraduate engineering/capstone designs. It creates or updates `notes/story.md` (one-sentence thesis, problem, central argument, `RQ1`+, research or design arc, synthesis, scope/limitations), `notes/contributions.md` (`D001`+ mapped to RQs, evidence, publications, chapters, and attribution), `notes/publications.md` (`P001`+ with full authorship, candidate contribution, reuse/overlap, and sourced permission/policy status — or a dated confirmed-absence line when none is in scope), and `notes/claims.md` (`C001`+ seeded as `proposed`), plus a fast record-only path for author-supplied publication facts. Moves `notes/story.md` to `status: finalized` and contributions to `confirmed` only on explicit confirmation, then commits its explicit paths.

### story-outl-planner

Explicit-only (`†`). Converts the finalized story (or an explicitly author-chosen provisional outline marked `provisional: true`) into chapter architecture: `notes/outline.md` (`## Chapters`, `## Figures`, `## Tables`, and `## Chapter briefs` with `Inclusion: adapt | as-published`), `notes/notation.md`, scaffolds for uncreated chapters wired in outline order into the active `STORY_MAIN` entry point, and verified build + lint. Existing drafts are mapped rather than overwritten; confirmed renumbers, key-width widenings, splits, merges, and removals run through `.agents/scripts/rekey.sh` so chapters, assets, `\input`/`\includegraphics` paths, and ledgers move atomically. Commits once per verified run.

### story-chap-drafter

Drafts or revises **one chapter or one front/back-matter file per run** (paired bilingual abstracts required by `degree/requirements.md` move together as one target) from its brief, ledgers, registered evidence, reading notes, notation, and optional `notes/style.md` under the [human-writing contract](writing-workflow-conventions.md#human-writing-contract). Every quantitative or comparative statement carries a `% src:` anchor or `\todo{...}`; reused published material respects `notes/publications.md` (`in-scope`/`cleared`, or `cleared` for verbatim/`as-published` text); first `\cite*` activates the entry point's bibliography directives; and `trace TARGET` adds missing `% src:` anchors without changing typeset text (verified via `fmt.sh --check-equiv`). Updates `notes/{claims,outline,notation}.md`, formats English prose via `fmt.sh`, builds and lints, and commits its explicit paths.

### story-tabs-builder

Builds or revises one evidence-backed LaTeX table (`manus/tabs/<owner>_<slug>.tex`, keyed by its owning chapter/appendix or `00` for front matter) strictly from registered `mates/` evidence read in the run, placing a `% src:` anchor on every quantitative or comparative row and `\todo{...}` for missing values. Loads `references/table-design.md` on demand and reads `degree/requirements.md` and `notes/style.md` `## Visual` — confirmed institutional rules (such as monochrome three-line tables 三线表) strictly override Banded shading, while `manus/backs/[a-z]_*` appendices default to Open `booktabs`/`longtable` and permitted main-chapter Banded tables use `story.sty`'s guarded `\tablestyle`, `Light*` tints, and plain-cell struts. Optionally renders a tight standalone preview via `fig_render.pl table` (or chapter-scoped `fig_render.pl onpage --chapter`), owns `\input{tabs/<owner>_<slug>}` and first-table `\listoftables`, uses `.agents/scripts/rekey.sh` for cross-owner moves, syncs `notes/{outline,claims,notation}.md` and non-audit `tasks/`, verifies build + lint, and commits once per verified run.

### story-figs-designer

Plans, explores, builds, refines, proofs, harmonizes, audits, or revises one traceable thesis figure per run, loading four English `references/` on demand (`visual-standards.md`, `html-svg-pipeline.md`, `plot-kit.md`, `studio-workflow.md`). Its `plan` mode measures thesis `\textwidth` via `fig_render.pl measure` and writes `notes/style.md` `## Visual` (co-owned without touching prose sections; respecting `degree/requirements.md` supremacy, `% dissertation_language` EN/ZH font pairings, default ≥9pt type floor, locked palette, non-repeating Primary/Backup chart forms, flagship vs. chapter vs. `manus/backs/` appendix tiers, and `mates/manual/` references). Supports portable single-file `.html`/SVG → Chrome vector PDF (`fig_render.pl html` with pure-Perl `@font-face` injection from `FIG_FONTS_DIR`/`--fonts`, `<!-- src: ... -->` + `.map.md` + `.render.yml`, and optional `role: illustrative-only` spot rasters) alongside Python/Matplotlib (`plot-kit.md` with CJK `.otf` warning), TikZ, SVG, Draw.io, and PPTX. Optional studio modes (`explore`, `refine`, `proof`, plus STORY `harmonize` gated on `notes/publications.md` `cleared` and never touching `as-published` chapters) stage candidates under git-ignored `wkdrs/figs_studio/<owner>_<slug>/` using neutral `fig_render.pl grid` contact sheets and cold-context proofreading before promoting only winning tracked artifacts and logging prose-handover checkboxes in `tasks/`. Runs `fig_check.pl` (hard exit-2 gate on multi-page, unembedded/Type 3 fonts, tiny type, clipping, text overlap, or unbacked `strays` numbers blocking `ready`), optional fast chapter-scoped `fig_render.pl onpage --chapter`, and `audit_figs.pl`, then builds, lints, and commits explicit paths (read-only audits never commit).

### story-refs-curator

Builds and reconciles the thesis bibliography and reading-note base, lazy-loading its three English `references/` (`source-policy.md`, `venue-tiers.md`, `refs-index-template.md`) on demand. Fetches authoritative records in DBLP → Crossref → Semantic Scholar → arXiv order (caching raw payloads under `wkdrs/refs_<date>/raw/`, never transcribing from memory, placing unfetchable works in `%% Needs manual check`), writes `notes/refs/<key>.md` reading notes with verified citable facts, maintains `notes/refs/refs_index.md` (`unverified | metadata-verified | content-verified | stale`), activates entry-point bibliography directives only when active `\cite*` keys exist, runs `.agents/scripts/refs.sh --sync-index` (and `--rename` after confirmation) plus `cite_check.pl scan` self-audit, and commits its explicit paths (never `wkdrs/`).

### story-copy-editor

Polishes one chapter, one wired front/back-matter file (including paired bilingual abstracts), or the whole thesis (`full`) under the [human-writing contract](writing-workflow-conventions.md#human-writing-contract) without changing any fact, number, math span, citation/ref/label key, `% src:` anchor, `\todo{}`, claim scope, or attribution. Before compiling, proves exact protected-content conservation across every edited file with `check_conservation.pl` (exit `0` required); runs `fmt.sh` on English prose, builds and lints, and measures EN/ZH prose dials and `Never`/notation-canon compliance via `style_metrics.pl`. Its `style` mode loads `references/style-profile.md` on demand to create or update the prose sections of `notes/style.md` (via interview, measured sample, or thesis preset) without editing manuscript prose, preserving any existing `## Visual` section owned by `story-figs-designer` untouched. Commits edited manuscript files and advisory `tasks/prose.md` (or `notes/style.md` alone on `style`).

### story-clms-auditor

Audits quantitative statements, comparisons, source anchors (in prose, tables, and figure `.map.md` maps), and degree-contribution claims against fingerprinted `mates/` evidence and `degree/profile.tex` (`% degree_level`), read-only on `manus/` and `mates/`. Verifies `mates/` via `import.sh --check`/`--diff` (honoring `- pinned: <commit>` entries), flips `notes/claims.md` statuses (`verified` / `weakened` / `unsourced`) and `notes/contributions.md` (`confirmed` ↔ `evidenced` on thesis-wide runs), reconciles `## Claims` in `tasks/audits.md` (auditor-only ticking), and binds `wkdrs/reports/CLAIMS_<date>.md` (`scope: all`) or `CLAIMS_<date>_<scope-slug>.md` (scoped) to an exact `inputs_sha256` snapshot via `audit_inputs.pl snapshot` + `check`. Commits only modified ledger/task files (`notes/claims.md`, `notes/contributions.md`, `tasks/audits.md`), never `wkdrs/reports/`.

### story-cite-auditor

Audits every citation key, bibliography hygiene defect, reading-note backing, literature assertion, missing citation, and `Used in chapters` drift, read-only on `manus/`, `manus/bibs/reference.bib`, and `notes/refs/`. Runs `cite_check.pl scan` (natbib + biblatex keys, duplicate keys/titles/DOIs, `@` in comments, `%% Needs manual check` overlap, reading-note resolution across `notes/refs/` and `MANIFEST`-registered `mates/*/metds/refs/`) alongside `refs.sh --scan`, reconciles `## Citations` in `tasks/audits.md`, and binds `wkdrs/reports/CITES_<date>.md` (`scope: all`) or `CITES_<date>_<scope-slug>.md` (scoped) to an exact `inputs_sha256` snapshot via `cite_check.pl snapshot` + `check`. Commits only `tasks/audits.md` when modified, never `wkdrs/reports/`.

### story-exam-reviewer

Simulates a degree-appropriate examiner or committee review of the built thesis. Resolves `% degree_level` and target milestone, builds and lints the active entry point, runs a non-blocking `inputs_sha256` freshness pre-check (`audit_inputs.pl` and `cite_check.pl`), reads all core ledgers plus confirmed committee/rubric records, evaluates coherence, degree-appropriate contributions, publication reuse, methods, evidence, literature, limitations, and natural prose ([conventions §5](writing-workflow-conventions.md#human-writing-contract)), and writes `miles/<slug>/simulations/SIM_EXAM_<date>.md` (appending `_02` on same-day collision, or `wkdrs/reports/SIM_EXAM_<date>.md` with no milestone). Never edits `manus/`, ledgers, or `feedback/`; commits only when writing inside `miles/<slug>/simulations/`.

### story-revs-resolver

Explicit-only (`†`). Ingests received supervisor, committee, examiner, defense, correction, or deposit feedback (or an official outcome) into the confirmed `miles/<slug>/` milestone (or standing `miles/supervision/` for informal feedback). Copies received comments unchanged into `feedback/`, maintains the working point ledger `response/ledger.md` (`R001`+, dispositions `accepted | planned | completed | disagreed | needs-author`), drafts separate formal committee replies (`response/reply_<date>.md`) in committee-facing language, tracks `planned`/`needs-author` promises in `tasks/<slug>_promises.md`, records official outcomes as `RECORD_<date>.md` (`status: completed`), and transfers unresolved promises cleanly when opening a confirmed `kind: correction` milestone. Commits its explicit milestone/promise/notes paths once per run.

### story-defn-builder

Explicit-only (`†`). Plans, builds, and checks an applicable `pre-defense` or `defense` narrative, editable slide deck (`miles/<slug>/materials/deck.<ext>`), and Q&A bank strictly from `verified` claims, registered evidence, mock examinations, feedback ledgers, and confirmed timing/format/language keys in `milestone.yml`. Builds LaTeX/Beamer decks via `bash execs/run.sh --main miles/<slug>/materials/deck.tex` into a git-ignored `.build/`, counts logical frames against `talk_minutes`, renders logical-frame contact sheets via `fig_render.pl pages` for pacing and legibility checks, reuses `html-svg-pipeline.md` when redrawing simplified presentation figures verified with `fig_check.pl --floor 14 --sources` (`strays` against verified thesis evidence), surfaces any unverified claims or stale `inputs_sha256` audits as explicit defense risks, and commits only editable sources under `miles/<slug>/` (never `.build/` or `wkdrs/`).

### story-depo-packer

Explicit-only (`†`). Runs the final Deposit Gates 1–8 preflight for a **named** `deposit` milestone — checking Gate 8 clean tree first, building with `execs/run.sh`, running deterministic `bash execs/scpts/lint.sh --deposit` (which verifies build/lint, finalized story, evidenced contributions, ready outline, zero `drafted`/`unsourced` claims, `mates/` integrity, cleared publications, confirmed committee, zero open requirements/tasks/promises, Gate 5 `inputs_sha256` freshness via `audit_inputs.pl` and `cite_check.pl`, Gate 7 no-starter/final mode, and `pdffonts` embedded/zero-Type 3 + `pdfinfo` checks) plus upgraded `audit_figs.pl` (hard PDF/font/Type 3/clipping/overlap/`strays` gate), optional `fig_render.pl pages` visual spot-checks in `wkdrs/builds/deposit/<slug>/`, and qualitative `degree/requirements.md` checks. Fixes nothing on failure; when every gate passes and you explicitly confirm, writes the checksummed working bundle under `wkdrs/builds/deposit/<slug>/`, creates an optional local annotated freeze tag on `<source commit>`, writes `miles/<slug>/RECORD_<date>.md` and sets `status: completed` in `milestone.yml`. Never commits, pushes, uploads, or edits the thesis.

### story-flow-status

Strictly read-only repository map. Runs `.agents/skills/story-flow-status/scripts/scan.sh` (compact by default; `--verbose` for raw excerpts) and summarizes degree profile and committee confirmation, story/outline/provisional state, ledger status counts, `mates/` integrity, `refs.sh --scan` citation/reading-note health, milestones and response dispositions, blocking vs advisory `tasks/`, whole-thesis claims and citations `inputs_sha256` freshness (`audit_inputs.pl` and `cite_check.pl`), build freshness, `\todo` count, and `lint.sh --no-build` diagnostics — ending with exactly one `Next action:`. Writes nothing and never commits.

## Where everything is defined

- Shared workflow contract and § numbers: [writing-workflow-conventions.md](writing-workflow-conventions.md) — `§1` sources & degree contract, `§3` record states, `§5` chapter naming & human-writing contract, `§6` milestones & Deposit Gates 1–8, `§7` authorization, language & git auto-commit, `§8` verification, handoff, `story-auto` & delegation/multi-agent sessions, `§9` roster, `§10` project memory, `§11` harness & multi-agent adapters.
- Neutral skill manifests, on-demand `references/*.md`, and seven zero-Python core Perl 5 helpers (`audit_inputs.pl`, `cite_check.pl`, `check_conservation.pl`, `style_metrics.pl`, `audit_figs.pl`, `fig_render.pl`, `fig_check.pl`): authored once under `.agents/skills/` (loaded natively by Antigravity, Codex, and Devin) and ported mechanically into the six named harness trees by `.github/scripts/port.sh`.
- User-facing overview, quick start, harness setup, and updater reference: repository [README](../../../README.md).
