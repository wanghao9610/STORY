# STORY thesis-workflow conventions

This is the shared contract for every `story-*` skill. STORY means **Systematic Toolchain for Organizing Research over Years**; one repository holds one bachelor's thesis (or undergraduate capstone design), master's thesis, or doctoral dissertation.

**Adapter boundary.** §1–§10 hold for every harness STORY ships and name none of them. Invocation spelling, hook events, registration, and trust live in §11 and the harness manifests, which implement these rules without changing scope, authority, or artifact ownership.

### Section loading map

Skills load only the sections their manifest names rather than reading the entire file on every run. Load `§10` only when offering, writing, or retiring a `.story/memory/` entry, and `§11` only when inspecting harness invocation spellings, hooks, or model-ID resolution.

| Section | Lines | Covers |
| --- | --- | --- |
| `§1` | `L41–89` | Sources of truth, `Degree-level contract` (`L58`), `Lazy creation` (`L72`), `degree/` confirmation writes, single-language rule |
| `§2` | `L90–98` | Evidence contract, `mates/` immutability, `% src:` anchors, `\todo{...}`, `$RESEARCH_HOME` portable paths, `pinned` sources |
| `§3` | `L99–188` | Record IDs and status enums, `provisional: true`, `blocked` vs `\todo`, `Who sets each status` (`L159`) |
| `§4` | `L189–192` | Publication reuse, authorship, attribution, permission/policy clearing |
| `§5` | `L193–228` | Chapter contract, `Manuscript file names` (`L201`, `<owner>_<slug>`, `.map.md`); `Human-writing contract` (`L215`, prose skills only) |
| `§6` | `L229–309` | Milestone schema (`milestone.yml` + defense keys), `Milestone lifecycle` (`L260`), `Feedback and promises` (`L271`), `Deposit gates` (`L295`) |
| `§7` | `L310–349` | Arguments, authorization, `INVOLVE`, language/profile, `STORY_MAIN`, shared controls, provenance, `Ownership` (`rekey.sh`, `refs.sh`), git auto-commit & outward transfer |
| `§8` | `L350–388` | Verification (`run.sh`, `lint.sh`, `fmt.sh`, 7 `.pl` helpers, `wkdrs/figs_studio/`), `Completion handoff` (`L361`), `Goal runs` (`L369`), `Delegation and collaborative multi-agent sessions` (`L377`) |
| `§9` | `L389–411` | Skill roster and explicit-only (`†`) boundary |
| `§10` | `L412–427` | Project memory store (`.story/memory/`), frontmatter, 180-day `env` aging, retirement |
| `§11` | `L428–505` | Harness adapters: `Invocation and tags` (`L432`), `Hooks and model provenance` (`L455`), `Multi-agent adapters` (`L496`) |

| Group | Skills | Sections to load |
| --- | --- | --- |
| Status | `story-flow-status` | `§1, §3, §6, §7, §8, §9` |
| Adoption | `story-proj-adopt` | `§1, §2, §3, §5 (excl. Human-writing), §6 (Feedback & promises), §7, §8` |
| Evidence & refs | `story-evid-curator`, `story-refs-curator` | `§1, §2, §3, §6 (Feedback & promises), §7, §8` |
| Synthesis | `story-syns-coach` | `§1, §2, §3, §4, §7, §8` |
| Outline | `story-outl-planner` | `§1, §3, §4, §5 (excl. Human-writing), §6 (Feedback & promises), §7, §8` |
| Tables & figures | `story-tabs-builder`, `story-figs-designer` | `§1, §2, §3, §4, §5 (excl. Human-writing), §6 (Feedback & promises), §7, §8` |
| Drafting | `story-chap-drafter` | `§1, §2, §3, §4, §5, §6 (Feedback & promises), §7, §8` |
| Copy-editing | `story-copy-editor` | `§1, §3, §5, §6 (Feedback & promises), §7, §8` |
| Audits | `story-clms-auditor`, `story-cite-auditor` | `§1, §2, §3, §6 (Feedback & promises), §7, §8` |
| Mock exam | `story-exam-reviewer` | `§1, §3, §4, §5, §6 (Milestone lifecycle), §7, §8` |
| Feedback | `story-revs-resolver` | `§1, §3, §6 (excl. Deposit gates), §7, §8` |
| Defense | `story-defn-builder` | `§1, §2, §3, §6 (excl. Deposit gates), §7, §8` |
| Deposit | `story-depo-packer` | `§1, §3, §6, §7, §8` |

## 1. Sources of truth

| Question | Owning file or directory |
| --- | --- |
| What degree and institutional rules apply? | `degree/profile.tex`, `degree/requirements.md` |
| Who is on the committee? | `degree/committee.md` |
| What is the thesis's central argument? | `notes/story.md` |
| What are the degree contributions? | `notes/contributions.md` |
| What published material is reused and how? | `notes/publications.md` |
| What is each chapter supposed to do? | `notes/outline.md` |
| Where is a claim stated and evidenced? | `notes/claims.md` |
| What does a cited work support? | `notes/refs/` |
| What did a review, defense, or deposit attempt require? | `miles/<slug>/` |
| What remains unresolved? | `tasks/` |

Chat history and `.story/memory/` never override these files.

### Degree-level contract

`degree/profile.tex` records the author-confirmed `% degree_level: bachelor|master|doctoral`; no other value is valid. A missing or invalid entry is `unknown`: read-only workflows report it, and a workflow that would make a level-specific judgment stops and asks the author to confirm and record it. Never infer the level from the title, degree name, chapter count, publications, or conversation.

`degree/` has no owning skill, and no skill invents a fact, ticks a requirement row, confirms a committee row, or fills a profile field on its own judgment. The author fills `degree/`, or the generic router (`story`) or an upstream skill (such as `story-proj-adopt`, `story-syns-coach`, or `story-outl-planner`) may write confirmed values into `degree/profile.tex`, `degree/committee.md`, or `degree/requirements.md` — together with the source `degree/requirements.md` requires — only when the author explicitly states the fact and source in that run and confirms recording it (a confirmation point at every involve level, §7).

*Thesis* is the generic workflow term; say *bachelor's thesis* (or undergraduate capstone design), *master's thesis*, *doctoral dissertation*, or the institution's official wording when the level or title matters. `degree/requirements.md` always overrides generic expectations.

- `doctoral`: test for the original, significant, thesis-level contribution the confirmed doctoral rules require, including cross-study synthesis where the research arc calls for it.
- `master`: frame a bounded contribution fit to the confirmed master's rules — an original result, application, replication, validation, design, or evidence-based synthesis. Do not require publications, multiple studies, field-level originality, or a separate synthesis chapter unless the program or the confirmed research design does.
- `bachelor`: frame a scoped undergraduate thesis or capstone/engineering design fit to the confirmed bachelor's rules — an independent investigation, replication or analysis, or system design, implementation, and reproducible evaluation. Do not require original research breakthroughs, publications, multiple studies, or a separate synthesis chapter unless confirmed program rules (such as an honors thesis) require them; recording a confirmed absence in `notes/publications.md` is low-friction when no publications are in scope, and `degree/committee.md` stays program-scoped (for example, advisor-only or advisor + reviewer).
- All three levels keep the same evidence, citation, attribution, reproducibility, and no-invention standards: the level changes the expected scope and examination rubric, never the provenance bar.
- Create and gate only milestones the confirmed program requires; appearing in the generic roster does not make a milestone universal. The standing `supervision` record (§6) is the one exception and gates only its own promises.

### Lazy creation of writing metadata

A fresh clone holds only `notes/.gitkeep` and `notes/refs/.gitkeep`. The Markdown artifacts under `notes/`, and the other artifacts below, are created on first use by their owning skills, not shipped as empty templates:

| Artifact | First creator |
| --- | --- |
| `notes/adopt.md` | `story-proj-adopt` |
| `notes/story.md`, `notes/contributions.md`, `notes/publications.md`, `notes/claims.md` | `story-syns-coach`; `story-proj-adopt` may initialize `notes/claims.md` for an existing draft |
| `notes/outline.md`, `notes/notation.md` | `story-outl-planner` |
| `notes/style.md` | `story-copy-editor style` (prose sections) or `story-figs-designer` (`## Visual`); each preserves the other's sections untouched |
| `notes/refs/refs_index.md`, `notes/refs/<key>.md` | `story-refs-curator` |
| `manus/bibs/reference.bib` | `story-refs-curator`; `execs/scpts/import.sh` may seed it from an imported source |

- An absent artifact means its stage is uninitialized; by itself it is not corruption. A consumer that finds a required artifact absent stops and routes to its first creator rather than inventing a substitute schema.
- The owner creates an artifact just before its first durable write and preserves any existing content, writing it once, in the language §7 resolves for new Markdown, with no translated twin. Changing `STORY_LANG` never translates or replaces an existing artifact.
- Structural keys — frontmatter keys, the section headings and table column headers a skill's schema names, status and verdict tokens, IDs, paths, and the `none` sentinel — stay in English exactly as the schema spells them, since the status scan and lint read them literally. Prose and free-text cells follow the resolved language, and text a run adds to an existing file follows that file's language.
- `notes/publications.md` exists once the author confirms the reuse map, even with nothing in scope: its header and one dated line, in the resolved language, recording that confirmed absence. If a publication later enters scope, replace the absence line with the standard table while keeping the file's history.

## 2. Evidence contract

1. **Registered evidence.** A file becomes evidence only after it has a `mates/MANIFEST.md` entry and a matching SHA-256 fingerprint. A `tampered`, `missing`, or `stale` file (§3) is not registered evidence until refreshed. A file whose manifest entry carries an author-confirmed `- pinned: <commit> (<reason>)` line remains registered evidence while its SHA-256 matches, even when upstream moves ahead (§3).
2. **Immutability and portable paths.** `mates/` is immutable in place. Refresh an imported artifact from its source with `bash execs/scpts/import.sh`, or register a corrected manual artifact as a new record with `bash execs/scpts/import.sh --register --path <file>...`. When the source directory lies under `.env` `RESEARCH_HOME`, `import.sh` records portable source paths as `$RESEARCH_HOME/<rel>` in `mates/MANIFEST.md` (falling back to an absolute path otherwise).
3. **Source anchors.** Every quantitative or comparative statement in `manus/` has a `% src: mates/<path>#<anchor>` comment in its paragraph (for a table, on its row; for a figure, in its `<owner>_<slug>.map.md` evidence map or source directory, §5) or a claim-ledger evidence link. `<anchor>` is a grep-able locator, unique in the file and stable across re-import: a Markdown heading slug, a CSV or TSV key-column value with its column name (never a bare row number), a JSON or YAML key path, or `p<page>` with the table or figure label for a PDF; omit it only when the whole file is the source. A claim-ledger `Evidence` cell uses the same form. A `% src:` line in `manus/bibs/reference.bib` records the fetched bibliographic record, not evidence.
4. **No invention.** When evidence is missing, write `\todo{...}`. Never interpolate, remember, or invent a plausible value.
5. **Literature assertions.** Assertions about cited work require a reading note or imported source checked in the current run.
6. **Published papers as evidence.** A STAGE paper can supply wording and a published result, but it does not erase the underlying STAR evidence, coauthor attribution, or reuse policy.

## 3. Structured record IDs and states

Machine-read fields and `Status` columns use the canonical lowercase tokens below, never synonyms. Leave an unknown optional value empty; write `none` in a free-text or list cell only for a confirmed absence or non-applicability, and never as a status. Dates are `YYYY-MM-DD`, paths are repository-relative, URLs point to stable `https://` locations, and multi-value cells hold comma-separated stable IDs or paths.

`notes/story.md` frontmatter accepts:

- `status: discovery | finalized` — `discovery` means the argument or contribution map is still forming; `finalized` requires author confirmation of the central argument and the contribution/attribution map. A substantive change returns it to `discovery` until reconfirmed.
- `updated: YYYY-MM-DD` — the system date of the durable change.

**Evidence integrity verdicts** (reported by `bash execs/scpts/import.sh --check` via `story-evid-curator check` and, except upstream `stale`, by the status scan):

- `ok`: the file's SHA-256 matches its manifest entry and (when checked against a reachable upstream source) upstream matches;
- `pinned` (`pinned (upstream diverged)` when upstream moved past the pinned commit): the file's SHA-256 matches its manifest entry and carries an author-confirmed `- pinned: <commit> (<reason>)` line in `mates/MANIFEST.md`;
- `tampered`: the local file's SHA-256 differs from its manifest entry (distinct from upstream `stale`, never conflated with it);
- `missing`: a manifest entry without its file on disk;
- `unregistered`: a file under `mates/` without a manifest entry;
- `stale`: the local snapshot matches its manifest entry, but `import.sh --diff` reports `stale <rel>` because its unpinned upstream source changed. `stale` is per-file: `new upstream <rel>` and `removed upstream <rel>` mark no existing file `stale` (a `removed upstream` line is reported while the snapshot stays). `--diff` exits 2 when it printed at least one `stale` or `new upstream` line, and 1 when the check could not run.

**Claims** (`notes/claims.md`, IDs `C001`, `C002`, …, columns `ID | Claim | Contribution | Stated in | Evidence | Status | Notes`):

- `proposed`: accepted into the thesis plan but not yet stated;
- `drafted`: stated in `manus/` but not audited;
- `verified`: wording and evidence agree;
- `weakened`: the author confirmed a narrower scope after evidence or review, but the manuscript wording is not yet narrowed to it; its `## Claims` line in `tasks/audits.md` stays open until an audit finds the narrowed wording `matched` and sets `verified`, and `Notes` keeps the narrowing and its source (audit date or feedback point ID);
- `unsourced`: stated content lacks sufficient evidence;
- `retired`: intentionally removed and no longer stated.

**Degree contributions** (`notes/contributions.md`, IDs `D001`, `D002`, …, where `D` means *degree*, not *doctoral*):

- `proposed`: a candidate contribution not yet confirmed by the author;
- `confirmed`: scope and attribution are author-confirmed, but evidence or chapter mappings may remain incomplete;
- `evidenced`: the contribution's supporting claims, evidence, attribution, and chapter mappings have been verified;
- `weakened`: its scope was narrowed after evidence or review;
- `retired`: intentionally removed from the active thesis argument.

A contribution row holds free text for the contribution and attribution, comma-separated IDs (`RQ1`, `RQ2`, … declared under `Research questions` in `notes/story.md`) for research questions, and comma-separated paths or IDs for evidence, publications, and chapters. Claims map to contributions through the `Contribution` column of `notes/claims.md`, not a column of their own. A chapter is not automatically a contribution, and a publication is not automatically a degree contribution.

**Publications** (`notes/publications.md`, IDs `P001`, `P002`, …):

- `candidate`: identified for possible use but not author-confirmed as in scope;
- `in-scope`: author-confirmed for possible or planned reuse, with policy work possibly still open;
- `cleared`: planned reuse, attribution, overlap handling, and permission or policy checks are resolved;
- `excluded`: intentionally outside the thesis, with the reason retained in the row.

The `Permission / policy` cell starts with exactly one of `unknown | not-required | pending | cleared | restricted`, followed when available by `; source: <URL-or-path>; notes: <free text>`. Complete-authorship and author-contribution cells are free text; candidate-chapter and reused-material cells hold comma-separated paths or concise free text as appropriate.

**Outline, figures, tables, and notation** (`notes/outline.md`, `notes/notation.md`):

- When the author explicitly authorizes outlining before `notes/story.md` reaches `status: finalized`, `story-outl-planner` records `provisional: true` (with `provisional_date: YYYY-MM-DD`) in `notes/outline.md` frontmatter and removes it once reconciled against a `finalized` story.
- Figure and table IDs are `F001` and `T001` onward and stay the asset's identity across any rename. Under `## Figures` and `## Tables`, the `Chapter` column holds the **full repository-relative path** of the owning manuscript file (a chapter `manus/chaps/...`, an appendix `manus/backs/...`, or front matter `manus/fronts/...`), whose key the `File` path carries (§5, Manuscript file names).
- In `notes/notation.md` (`Symbol or term | Meaning | First use | Scope`), `First use` holds a repository-relative manuscript path or empty, and `Scope` holds `thesis-wide` or a chapter or appendix path (`manus/chaps/...` or `manus/backs/...`).
- Every chapter, figure, and table row in `notes/outline.md` uses one of:
  - `planned`: the brief exists but the manuscript artifact is not yet being developed;
  - `in-progress`: an artifact or draft exists, but its exit condition is not met (including a draft that carries local `\todo{...}` evidence placeholders);
  - `ready`: the exit condition is met, no `\todo` remains in the artifact, every claim the artifact states has current `Stated in` and `Evidence` cells in `notes/claims.md`, and the manuscript builds; a substantive brief change, or a write that leaves a `\todo` or unmet exit condition, returns it to `in-progress`;
  - `blocked`: a missing prerequisite that **cannot** be placeholdered with a local `\todo{...}` prevents developing or building the artifact (for example, unconfirmed chapter architecture or scope, a required institutional template or external upstream dependency not yet supplied, an excluded or unconfirmed publication reuse block covering the artifact's core content, or a broken prerequisite chapter/data schema). Do **not** mark an artifact `blocked` merely because a local number or citation needs `\todo{...}` — that stays `in-progress`;
  - `retired`: intentionally removed from the active outline without deleting its history.

**References** (`notes/refs/refs_index.md`): `Verification status` uses `unverified | metadata-verified | content-verified | stale`. `metadata-verified` confirms bibliographic identity only; `content-verified` means the source itself was checked and its reading note supports the recorded facts; `stale` requires re-verification before further claim-bearing use. An entry in `manus/bibs/reference.bib` without an index row counts as `unverified`, and `Used in chapters` derives from `\cite*` keys in active `manus/` files (synced by `.agents/scripts/refs.sh --sync-index`).

### Who sets each status

Only a run of the skill named here moves a status, in the same change as the edit that justifies it; a run that finds a status it may not move reports and routes it (§7, Ownership).

- **Thesis story (`notes/story.md`).**
  - `story-syns-coach` writes `discovery`, and writes `finalized` only after the author confirms the central argument and the contribution/attribution map.
  - A substantive change to the argument, contribution scope, or attribution returns `status` to `discovery`, listing the affected contribution, claim, and chapter IDs.
  - Planning from a `discovery` story is an `AGENTS.md` §1 choice; when chosen, `story-outl-planner` marks `provisional: true` in `notes/outline.md` frontmatter.
- **Claims (`notes/claims.md`).** `Notes` is append-only; `story-copy-editor` never changes a claim.
  - `story-syns-coach`: enters a planned claim as `proposed` (or `drafted` with `Stated in` filled if `manus/` already states it); sets `retired` on a `proposed` claim the author drops.
  - `story-proj-adopt`: enters an adopted draft's claims as `unsourced`, or `drafted` when their evidence is already registered.
  - `story-chap-drafter` (including `trace`), `story-tabs-builder`, `story-figs-designer`: sets a claim it states to `drafted` (or `unsourced` when `\todo` is its only support), filling `Stated in` and `Evidence`; a substantive change to a `verified` or `weakened` claim's number, comparison, scope, or anchor returns it to `drafted`. Non-`trace` runs add a row for a claim stated for the first time (leaving `Contribution` empty for `story-syns-coach`); `trace` only reports a stated claim without a row. Removing a claim's last statement sets `retired`.
  - `story-clms-auditor`: sole setter of `verified`, appending `verified YYYY-MM-DD` to `Notes` and binding its report in `wkdrs/reports/CLAIMS_<date>[_<scope>].md` to `inputs_sha256` via `perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl snapshot` (§6, §8); also sets `unsourced`, and `weakened` once the author confirms a narrower scope.
  - `story-revs-resolver`: moves no claim status; for a conceded claim it appends the point ID and conceded scope to `Notes` and marks the point `planned`. The drafting run that keeps that promise removes or narrows the statement (a narrowed claim returns to `drafted`), and the next audit verifies it.
  - `story-outl-planner`: on an author-approved chapter removal (not a split or merge), drops the removed chapter's path from each claim's `Stated in` and sets `retired` on any claim left with no path in a file the entry point builds.
  - `story-evid-curator`: moves no claim status; when a refresh changes a file's SHA-256, it runs `import.sh --impact` and hands affected claims to `story-clms-auditor`.
  - **Retiring a claim** keeps its row, asks first when the claim maps to a confirmed contribution, and is the single exception where a non-auditor ticks a `## Claims` line in `tasks/audits.md` keyed by that claim (`— done YYYY-MM-DD: <claim ID> retired`).
- **Contributions (`notes/contributions.md`).**
  - `story-syns-coach` sets `proposed`, `confirmed` (after author confirms scope and attribution), `weakened`, and `retired`.
  - `story-clms-auditor` moves only `Status`, between `confirmed` and `evidenced`: up only in a thesis-wide run when every non-retired claim mapped to the contribution is `verified` (a `weakened` claim holds an open `## Claims` failure until narrowed and re-audited) and chapter mapping and attribution pass; down when one no longer does.
- **Publications (`notes/publications.md`).**
  - Only `story-syns-coach` writes rows (`candidate`, then `in-scope` or `excluded` on the author's answer; `Permission / policy` prefix only from an author-supplied or fetched source named in `source:`; `cleared` only when that prefix is `cleared` or `not-required` and overlap handling is recorded). Reusing substantial published wording, a figure, or a table needs a `cleared` row.
  - Once `notes/outline.md` exists, `story-outl-planner` maintains `Candidate chapters` (§7, Ownership).
- **Outline rows (`notes/outline.md`).**
  - `story-outl-planner` sets `planned` for an uncreated artifact, `in-progress` for an existing draft it maps, `retired` on an author-approved removal, and `in-progress` again for a `ready` row whose purpose, contributions, claims, or exit condition it changes.
  - `story-chap-drafter`, `story-tabs-builder`, and `story-figs-designer` (the last two may add their own `planned` row) set the row when writing the artifact or stopping on a blocking prerequisite: `blocked` (only under the `blocked` vs `\todo` boundary above, logging a `tasks/blocked.md` line); `ready` only when the brief's exit condition holds, no `\todo` remains in the artifact, every claim the artifact states has current `Stated in` and `Evidence` cells in `notes/claims.md`, and `bash execs/run.sh` passed in that run; otherwise `in-progress`. `story-chap-drafter trace` leaves `planned`, `blocked`, and `ready` rows unchanged, and may promote an `in-progress` row to `ready` when all four `ready` conditions hold after tracing. A run that moves a row off `blocked` ticks its `tasks/blocked.md` line.
- **References (`notes/refs/refs_index.md`).**
  - Only `story-refs-curator` writes `notes/refs/refs_index.md` (`unverified`, `metadata-verified`, `content-verified`, `stale`) and updates `Used in chapters` via `.agents/scripts/refs.sh --sync-index`; `story-cite-auditor` reports drift via `.agents/scripts/refs.sh --scan`.
- **Milestones and feedback.** §6.

## 4. Publication reuse and attribution

Before adapting substantial text, figures, tables, or structure from a paper, add or confirm its row in `notes/publications.md`, recording complete authorship; the author's contribution; candidate thesis chapters; reused or adapted material; copyright, license, or program-policy status; and, in the reused-material cell, overlap that must be rewritten or disclosed. Never describe collaborative work as solely the candidate's, and never infer permission from public availability.

## 5. Chapter contract

Chapter files are `manus/chaps/<nn>_<slug>.tex`, with a two-digit key `01`–`99`; the key, `notes/outline.md`, and the `\input` order of the active entry point (§7) must agree. A thesis whose chapters already use one-digit keys and number nine or fewer may keep them, but every key in a directory has one width.

A chapter brief is the chapter's row in `notes/outline.md` plus its `### <nn>_<slug>` block, named by the chapter file's basename, under `## Chapter briefs`, stating purpose, research questions, contribution and claim IDs, required evidence, planned figures and tables, dependencies, exit condition, and inclusion. Inclusion is `adapt` unless the confirmed `thesis_type` and the published-work row of `degree/requirements.md` require a paper to appear as published: an `as-published` chapter keeps the confirmed published or accepted text, adding only a confirmed preface (co-authorship statement, place in the arc) and linking text, and thesis-level synthesis lives in the introduction, linking sections, and conclusion. Otherwise reused published work is rewritten into the thesis arc: concatenating paper introductions and conclusions is not synthesis. Do not impose a publication-based architecture or a separate synthesis chapter on a bachelor's or master's thesis without a confirmed reason; a confirmed capstone/engineering design thesis may organize around requirements, architecture/design, implementation, and evaluation.

Front matter lives in `manus/fronts/`, appendices and other back matter in `manus/backs/`. A front- or back-matter target is a file the active entry point inputs, and a whole-thesis pass skips starter files it does not input. When `degree/requirements.md` requires abstracts in more than one language, each is manuscript content in its required language, and together they are one target kept consistent in the same change. The STORY class supports this: each `storyabstract` environment and `\storykeywords` names its language (`[en]` or `[zh]`, defaulting to the class language), and an English entry point typesets a Chinese abstract only with the `cjk` class option under XeLaTeX or LuaLaTeX. Project-specific LaTeX commands belong in the active entry point, not the reusable class or package.

### Manuscript file names

Every file in `manus/chaps/`, `manus/backs/`, `manus/figs/`, `manus/figs/srcs/`, and `manus/tabs/` is named `<key>_<slug>.<ext>`, with exactly one `_`, between the key and the slug. The slug matches `[a-z][a-z0-9]*(-[a-z0-9]+)*` — lowercase letters and digits, starting with a letter, words joined by `-` — and is unique within its directory; extensions are lowercase, and a language twin ends in `-zh` (`a_supporting-material-zh.tex`).

- **Chapter key:** two-digit number in outline order (`03_method.tex`), or one digit as above.
- **Back-matter key:** lowercase letter in back-matter order (`a_`, `b_`, …).
- **Asset `<owner>` key:** key of the one chapter or appendix file that includes the asset, or the zero key (`00`, or `0` in a one-digit thesis) for an asset front matter includes:
  - figure file: `manus/figs/<owner>_<slug>.tex` — holds the figure environment, caption, label, and either the drawing itself (TikZ, pgfplots) or `\includegraphics{figs/srcs/<owner>_<slug>}`; `manus/figs/` holds no other file;
  - figure graphics, editable sources, and evidence map: `manus/figs/srcs/<owner>_<slug>.*` (PDF, HTML/SVG `.html`, plotting script `.py`, SVG, Draw.io, PPTX), optional `.render.yml` hash binding, and the grep-readable evidence map standardized at `manus/figs/srcs/<owner>_<slug>.map.md` (or inside a multi-file source directory `manus/figs/srcs/<owner>_<slug>/`); never place shared custom fonts directly at `manus/figs/srcs/fonts/` (load custom fonts via `.env` `FIG_FONTS_DIR`, `--fonts`, or a per-figure source directory);
  - table file: `manus/tabs/<owner>_<slug>.tex`.
- **Front matter** in `manus/fronts/` stays unprefixed (`abstract.tex`, `abstract-zh.tex`).

The owner includes a figure with `\input{figs/<owner>_<slug>}` and a table with `\input{tabs/<owner>_<slug>}`. An asset carries no ordinal of its own: LaTeX numbers floats, and its `F` or `T` ID in `notes/outline.md` stays its identity across any rename. With this grammar a directory lists in the same order in git and the terminal as in file explorers that sort digit runs numerically. Lint warns on a name off the grammar; mixed key widths; names differing only in leading zeros (`03_seed1.pdf` beside `03_seed01.pdf`); an orphan owner key; an include whose asset carries another file's key; and a figure file whose graphic under `manus/figs/srcs/` has another name. Lint follows symlinks and skips git-ignored names (§8). Confirmed renumbers, splits, merges, and asset moves use `.agents/scripts/rekey.sh` (§7, Ownership).

### Human-writing contract

Thesis prose keeps the author's scholarly voice and never uses formulaic language to inflate a claim, hide a source, or simulate significance; the aim is clear, natural scholarship, not authorship detection or detector evasion. Chapter drafting, copy-editing, and mock examination apply four rules, under the evidence, citation, attribution, and claim rules elsewhere in this document.

**Preserve the record.** A style edit may reorganize prose but never changes what the thesis can defend. Before editing, read every record that governs the passage — the chapter brief, `notes/story.md`, the outline, claim, contribution, and publication records, mapped `mates/` evidence, reading notes, notation, the style profile, and confirmed degree or institutional wording — and report a conflict instead of resolving it in prose. Keep facts, numbers, thresholds, dates, quotations, citations, `% src:` anchors, `\todo{...}` markers, claim and contribution IDs with their strength and ledger status, technical distinctions, uncertainty, negative results, attribution, comparison sets, conditions, and required qualifiers; titles, names, code, notation, LaTeX, institutional wording, and source terminology are protected unless the task owns them. Concrete detail comes only from registered evidence or the author: missing support stays a visible `\todo{...}` or routes to the owning workflow, never becoming a plausible value, source, fact, or degree requirement. Adding, removing, moving, weakening, or strengthening a claim is not style: route it through the owning workflow and update `notes/claims.md` in the same change. Reused publication text must fit the thesis arc, terminology, attribution, and reuse record (§2, §4), except in an `as-published` chapter.

**Match the writer.** Follow the author-confirmed sample `notes/style.md` records — vocabulary, sentence movement, punctuation, transitions, qualification, first-person practice, deliberate repetition — without borrowing its sentences or adding facts, opinions, humor, or disorder; without one, write restrained, direct scholarly prose. Write in the manuscript language of `degree/profile.tex`, lead with the substantive point, prefer canonical terms and simple verbs, and name the actor or contributor where agency or attribution affects interpretation. Build each paragraph on its mapped claim–evidence–inference sequence toward the chapter brief and `notes/story.md`, connecting evidence to the local inference and the inference to the research question or contribution, and claiming no more than the evidence supports; let the reasoning set length and shape, and end on a supported finding, limitation, synthesis, or transition rather than generic optimism. A whole-thesis pass also checks recurring openings, literature summaries, method recaps, contribution statements, limitations, and chapter endings, keeping purposeful consistency. Add personality only where the author-confirmed voice and the scholarly context call for it; never manufacture a persona or imply sole authorship of collaborative work.

**Review pattern clusters, not words.** Rewrite at paragraph scale when signals accumulate, a template recurs, or a pattern carries an unsupported claim. The families are inflation (overstated significance, sales language), evasion (vague attribution, hidden actors, stacked qualifiers), false depth (shallow analytical tails, "not X but Y", forced triads), padding (signposting, filler, generic endings, chatbot residue), and monotony (stock diction, repeated openings, uniform cadence). Aim for the exact result and its supported consequence, a named and verified source or an explicit gap, a direct fact–inference link with a clear actor and only the qualification the evidence needs, and only the structure the reader needs. These are signals, not bans or evidence of AI authorship: no word, transition, passive, first person, long sentence, list, or dash is wrong in isolation, a form stays when it carries a real relation, technical meaning, or the author's habit, and quotations, titles, notation, data, and literal fields are never rewritten to avoid a pattern.

**Rewrite and verify.** Mark every protected literal and semantic element, diagnose by paragraph, and rewrite each unit around its point rather than patching words; then compare with the original and the records above, restoring every dropped qualifier, trace, or attribution and removing every added or strengthened claim. Keep one sentence per source line, and after a `manus/` edit build and lint (§8). Leave a passage unchanged and report it when smoother prose would need unimported evidence, a different claim or degree requirement, an unsupported statement about prior work, a new canonical term (report it for `notes/notation.md`), changed attribution, or the removal of a necessary qualifier. A revision is ready only when claim fidelity and traceability pass, attribution stays accurate, terminology stays stable, and it still serves the chapter and thesis arguments.

`bash execs/scpts/lint.sh` flags high-confidence chatbot residue and clustered formulaic prose under a UTF-8 locale (skipping code, math, quote, and tabular environments as well as inactive/retired files) with advisory warnings — `chatbot-residue`, `inflated-significance`, `vague-attribution`, `formulaic-contrast`, `stock-signposting`, `shallow-analysis`, `generic-outlook`, `manufactured-depth`, `stock-diction` — that mark passages for human review, establish nothing about authorship, and never block deposit alone; a clean scan means only that no configured pattern fired. `lint.sh` holds the English and Chinese patterns for each label; a field term that matches a watched word, such as 协同过滤, is protected terminology, not stock diction. Never assign a numerical "human score".

## 6. Milestone contract

Each applicable durable event lives in `miles/<slug>/` with an author-confirmed `milestone.yml`. Like `notes/`, a milestone directory is created on first use: the first milestone-scoped run (`story-revs-resolver`, `story-defn-builder`, or `story-depo-packer`) creates `miles/<slug>/milestone.yml` from author-confirmed facts just before its first durable write, asking rather than inventing a kind, date, or requirement. `story-exam-reviewer` writes into an existing milestone but never creates one. Recommended fields are:

```yaml
kind: defense
official_name: ""
status: planned
due: ""
requirements_source: ""
max_pages: ""
blocked_by: ""
parent: ""
confirmed_by: ""
confirmed_on: ""
```

Milestone slugs match `^[a-z0-9][a-z0-9._-]*$`. Fill the fields as follows:

- `kind`: `proposal | review | midterm-review | annual-review | pre-defense | external-examination | defense | correction | deposit | supervision | other` (required). `supervision` is the standing record below; use `other` only when no canonical kind fits.
- `official_name`: empty or the institution's confirmed name as free text (required when `kind: other`).
- `status`: `planned | active | blocked | completed | cancelled` (required). `blocked` names its gate in `blocked_by`, `completed` requires a matching `RECORD_<date>.md` (`supervision` never completes), and `cancelled` requires a confirmed reason.
- `due`: empty or a confirmed `YYYY-MM-DD` date.
- `requirements_source`: empty, a stable `https://` URL, or a repository-relative path to an official supplied record, including an examiner rubric the institution supplies.
- `max_pages`: empty or a positive integer without units. Lint compares it with the built PDF's total page count, so a limit with exclusions (front matter, appendices, bibliography) stays empty here and is recorded with its counting rule in `degree/requirements.md` for `story-depo-packer` to check.
- `blocked_by`: empty, or the gate a `blocked` milestone waits on, as free text.
- `parent`: empty, or the slug of the milestone a `correction` milestone continues.
- `confirmed_by`: empty, `author`, a confirmed person's name, or a confirmed institutional role.
- `confirmed_on`: empty or the confirmation date in `YYYY-MM-DD` format.
- Optional defense keys (for `pre-defense` and `defense` milestones, recorded only when author-confirmed): `language` (`en | zh` or confirmed language), `slides_language`, `notes_language` (for bilingual slide/note splits), `talk_minutes` (positive integer), `qa_minutes` (positive integer), `aspect_ratio` (e.g., `16:9` or `4:3`), and `deck_format` (e.g., `beamer`, `pptx`, `keynote`, `pdf`).

### Milestone lifecycle

`miles/<slug>/` holds `milestone.yml`; `feedback/`, received comments copied unchanged; `simulations/`, generated reviews; `response/`, point ledgers (`ledger.md`) and committee reply letters (`reply_<YYYY-MM-DD>.md`); `materials/`, defense plans and deck sources; `template/`, an official template the author supplied, never generated or reformatted; and `RECORD_<date>.md`, a frozen outcome.

- `status` is an author-confirmed fact. The run creating `milestone.yml` records the confirmed initial status (`planned`, or `active` for an event under way). Moving between `planned` and `active`, or returning from `blocked` once `blocked_by` clears, requires author confirmation. Set `blocked` (with `blocked_by`) only for a gate that outlives the run. Only the author cancels a milestone.
- The active milestone is the one milestone, other than `miles/supervision/`, whose `status` is `active`; at most one may be, and lint takes its page limit from it.
- When the author supplies an official outcome (defense result, examination decision, correction approval), `story-revs-resolver` copies it unchanged into `feedback/`, writes `RECORD_<date>.md` (the outcome, its conditions, the confirming document's path, `confirmed_by`, and the date), and sets `completed` in the same change.
- When a completed milestone's outcome requires corrections, `story-revs-resolver` asks whether to open a `kind: correction` milestone whose `parent` names the completed milestone. On confirmation, unresolved `planned` and `needs-author` promises transfer to `tasks/<correction-slug>_promises.md` (carrying origin point references into `miles/<correction-slug>/response/ledger.md`), and the transferred lines in `tasks/<parent-slug>_promises.md` are ticked with `— done YYYY-MM-DD: transferred to miles/<correction-slug>/` so parent tasks do not double-block Gate 4.
- `story-depo-packer` sets `completed` on a `deposit` milestone in the same change as its deposit `RECORD_<date>.md`.
- `miles/supervision/` (`kind: supervision`, `status: active`, empty `due`) is the standing record for informal supervisor or coauthor feedback tied to no institutional event. Each item is saved unchanged as `feedback/<YYYY-MM-DD>_<sender-role>.<ext>` (appending `_02`, `_03`, … for additional same-day items from the same role, as in every milestone), and its points join `miles/supervision/response/ledger.md`. It needs no RECORD, is never the active milestone, and gates only its own promises.

### Feedback and promises

`story-revs-resolver` owns feedback ingestion: it copies received feedback unchanged into `feedback/` before reading it — naming inline pasted feedback `feedback/<YYYY-MM-DD>_<sender-role>.<ext>`, or `feedback/<YYYY-MM-DD>_<sender-role>_<nn>.<ext>` (`_02`, `_03`, …) when another item from the same role already exists on that date — and nothing else writes there. Generated review material (mock examination, simulated committee pass) lives in `simulations/`, or in `wkdrs/reports/` when no milestone applies, never in `feedback/`, and enters the point ledger only when the author explicitly asks.

- **Working point ledger (`miles/<slug>/response/ledger.md`).** Uses the columns `ID | Source | Summary | Disposition | Target | Evidence | Notes`, with stable IDs `R001`, `R002`, … (`Target` names affected chapters, claims, contributions, and owner skill; `Notes` holds rationale and cross-milestone origin). Every point gets one disposition:
  - `accepted`: agreed, and nothing is owed beyond the reply;
  - `planned`: agreed, with a promised manuscript or artifact change;
  - `completed`: a `planned` change made, with completion evidence naming the path, claim ID, or commit;
  - `disagreed`: a reasoned disagreement the author has confirmed;
  - `needs-author`: awaiting the author's decision.
- **Committee reply letter (`miles/<slug>/response/reply_<YYYY-MM-DD>.md`).** When a formal reply is required, draft it separately from `ledger.md` in the committee-facing language (§7), citing the confirmed dispositions and completion evidence.
- **Promise sync.** Only `planned` and `needs-author` points open a checkbox in `tasks/<slug>_promises.md`, and a `planned` point becomes `completed` only when its box is ticked (and, for a conceded claim, after re-audit confirms the narrowed or removed prose).

**`tasks/` ledger contract:**

- Each file holds durable open work, one checkbox line per item with a stable key (point ID, claim ID or citekey with location, outline row, manuscript location, notation term, or adopted file's source path) and its owning skill:
  - `tasks/<slug>_promises.md` (`story-revs-resolver`);
  - `tasks/audits.md`, with `## Claims` (`story-clms-auditor`) and `## Citations` (`story-cite-auditor`) holding durable failure checkboxes (and optional dated pass notes such as `Chapter pass: <target> YYYY-MM-DD (0 failures)` for clean scoped runs). Whole-thesis audit freshness is proven deterministically by `inputs_sha256` snapshots in `wkdrs/reports/CLAIMS_<date>.md` (`perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check --has-current-all`) and `wkdrs/reports/CITES_<date>.md` (`perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check --has-current-all`), never by calendar dates or `git diff` alone; scoped audits write `CLAIMS_<date>_<scope-slug>.md` / `CITES_<date>_<scope-slug>.md` so they never overwrite today's whole-thesis report;
  - `tasks/adopt.md` (`story-proj-adopt`);
  - `tasks/blocked.md` (the skill that set a `blocked` outline row);
  - `tasks/prose.md` (`story-copy-editor`), advisory and never a deposit gate.
- **Ticking ownership.** For non-audit task files, the skill whose change resolves a line ticks it in that change and appends `— done YYYY-MM-DD: <path or ID>`. For **`tasks/audits.md`**, checkboxes under `## Claims` and `## Citations` are ticked **only by their owning auditor on a passing rerun**, with the single exception of retiring a claim (§3, `— done YYYY-MM-DD: <claim ID> retired`). Drafting, evidence, table, figure, and reference skills never tick `tasks/audits.md`.
- **Auditor reconciliation.** An auditor's rerun reconciles only its own section against this run's verdicts: it ticks open lines whose key now passes, keeps open lines that still fail without adding a duplicate, and opens an unchecked line for every other failure, including a key whose earlier line is ticked; the ticked line stays as history, and the new line ends `— reopened YYYY-MM-DD: <earlier done date>`. A ticked line is never unticked, and the rule against duplicates applies among unchecked lines only.

### Deposit gates

A `deposit` milestone is ready only when `story-depo-packer` reports every gate below as passing, each with its evidence; nothing else declares deposit readiness. `bash execs/scpts/lint.sh --deposit` deterministically checks the machine-verifiable conditions across Gates 1–8.

1. **Build, lint, page limit, and manuscript completion.** `bash execs/run.sh` builds the active entry point, and `bash execs/scpts/lint.sh --deposit` reports no hard failure (zero visible `\todo`, valid UTF-8, readable `.fls`, no multiply-defined labels, no BibTeX/Biber errors) and none of these warnings: a title-page placeholder; an unset or mismatched `dissertation_language`; an unparsable or unchecked `max_pages`, or an unreadable `milestone.yml`; more than one active milestone; missing characters in the build log; an unwired non-retired chapter or misordered chapters; or invalid ledger status tokens. `notes/story.md` is `status: finalized`, every non-retired row in `notes/contributions.md` is `evidenced`, and every non-retired row in `notes/outline.md` is `ready`. If lint's `Page limit:` line does not cite this milestone's `milestone.yml`, `story-depo-packer` compares the PDF's page count with `max_pages` directly. Check `pdffonts` (embedded fonts, zero Type 3 fonts), `pdfinfo` metadata, and `audit_figs.pl` PDF print-quality checks against confirmed rules.
2. **Institutional requirements.** Every row of `degree/requirements.md` is checked, with its applicability and source, including page/word counting rules, official template compliance, format, naming, accessibility, file size, embargo, and license.
3. **Approvals, committee, and milestone facts.** Every approval the confirmed degree level requires, every fact of this milestone's `milestone.yml`, and every committee row in `degree/committee.md` (`Confirmed: yes`) are recorded.
4. **Open tasks and feedback ledgers.** No unchecked box remains under `tasks/` (except advisory `tasks/prose.md`), and no `miles/*/response/ledger.md` row has an unsynced `planned` or `needs-author` disposition.
5. **Fresh audits, verified claims, and evidence integrity.** Both whole-thesis audits are current against the repository's exact content digests (`perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check --has-current-all` over `wkdrs/reports/CLAIMS_*.md` and `perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check --has-current-all` over `wkdrs/reports/CITES_*.md`, both exit `0`); no claim stated in a built file is `drafted` or `unsourced`; and `mates/` integrity passes (`ok` or author-confirmed `pinned`, with zero `tampered`, `missing`, or `unregistered` entries).
6. **Publication reuse.** `notes/publications.md` exists, and every row that is not `excluded` is `cleared`.
7. **No starter text and final mode.** `degree/profile.tex` sets `\copyrightyear` to a confirmed four-digit year (neither `\the\year` nor absent) and fills every active title-page macro (`\university`, `\department`, `\degree`, `\advisor`, `\graduationdate`, `\submissionstatement`); no shipped placeholder sentence or keyword remains in `abstract*.tex`, `acknowledgements*.tex`, `declaration*.tex`, or `a_supporting-material*.tex`; every front- or back-matter file the entry point inputs has an uncommented body; and the entry point builds in `final` mode (no `draft` option, passing `final` when the active class defaults to draft).
8. **Clean tree.** Before the final build, `git status --porcelain -- manus degree notes mates tasks miles latexmkrc` (plus the active `STORY_MAIN` entry point if outside `manus/`) is empty, so the package and freeze name one exact commit.

The deposit `RECORD_<date>.md` embeds the package inventory (path, size, and SHA-256 of every file), the entry point and engine, the source commit (`git rev-parse HEAD`) and that the tree was clean, the final lint `Result:` line, and the freeze tag's name if one was made; `wkdrs/builds/deposit/<slug>/` holds only a regenerable working copy.

## 7. Interaction, language, and provenance

- **Arguments.** Every skill takes `<skill> [TARGET] [DESCRIPTION] [involve=<level>]`. Strip `involve=<level>` first — even where `argument-hint` omits it or the skill takes no other argument, and a skill matching outline rows never reads `involve=low` as a target — then resolve the target and treat the rest as the description. A free-text first argument is the description.

- **Authorization.**
  - Background or a vague preference in a description authorizes nothing. A clear instruction to perform a specified operation within the skill's documented paths selects that path, target, and scope and authorizes that routine action; work already authorized in the run is not asked for again.
  - The description's intent and limits still bind: an explicit read-only request or limit holds, and a run never silently widens its mode, target, or scope.
  - No description replaces a confirmation point (below) or an `AGENTS.md` §1 ask-first choice (thesis-wide argument, chapter boundaries, attribution, publication reuse, degree requirement), settles an ambiguous target, licenses an unsourced number, or authorizes a freeze. A §1 choice is authorized only by the author's answer to that question, which then holds within its scope.
  - Only a typed `story-auto` goal run authorizes more than its own run (§8, Goal runs), and it authorizes none of those choices either.

- **Involvement.** `INVOLVE=low|medium|high` sets how much unresolved judgment a skill asks about; no level creates authority.
  - **Levels:** `low` takes the recommended safe option on a judgment call and reports it; `medium` (default) asks as each skill documents; `high` asks each consequential call on its own and waits.
  - **Confirmation points (asked at every level alongside `AGENTS.md` §1 choices):** recording an institutional, degree-requirement, or milestone fact as confirmed; deleting a file or ledger row; replacing an existing file wholesale over author content (in-place edits of owned targets, rows, or fields are not overwrites); freezing or tagging a deposit; and any confirmation a skill names as one. Any other confirmation a skill asks for is a judgment call, and the skill says what `low` takes instead.
  - **Resolution order:** resolve once at run start from `INVOLVE` in `.env` (absent, unset, or invalid → `medium`), then the invocation's `involve=` token, then plain language during the run; the last instruction holds for the rest of the run.
  - **Permission hooks:** a hook answering permission prompts sees neither plain language nor a run's end, so where supported it reads the `involve=` token of the session's latest typed STORY or collaborative multi-agent command from the transcript, else `.env` (resetting to `.env` when a subsequent command carries no `involve=` token). At `low`, a supported hook auto-allows routine in-project edits and safe shell commands, while keeping prompts for writes to `mates/` (except through `import.sh`), `degree/`, `miles/*/feedback/`, root dotfiles/dotdirs (`.env`, `.git/`, harness directories, `.story/`), outside-project paths, and destructive or outward-transfer commands. A permission prompt is not a confirmation point.

- **Language and profile.** Resolve once per run:
  - **Replies and new Markdown:** explicit author request for what it names → valid `STORY_LANG=en|zh` in `.env` → dialogue language (that of the author's latest message in their own prose, never of code, paths, commands, skill names, pasted text, file contents, tool output, or the English manifests a run loads). A compacted summary or sub-agent task keeps its recorded language, and a run spawning a sub-agent names the resolved language in its task; with no user turn, use the invocation's language. When none yields a language, ask once before the first new Markdown artifact (at `low`, take the manuscript language and say so).
  - **Existing files and manuscript language:** existing files keep their language, including appended text. Degree level and manuscript language come solely from `degree/profile.tex` (`% degree_level`, `% dissertation_language`), never from conversation wording.
  - **Committee-facing text** (committee reply letters, defense plans, slides, speaker notes, deposit cover notes): use the language recorded in `milestone.yml` or `degree/requirements.md`, else the manuscript language; before finalizing, name the language used and ask the author to confirm it.
  - **English-only instructions:** `AGENTS.md`, every `SKILL.md`, `story.md`, `story-auto.md`, and this document are English only; a run in Chinese follows them and replies in Chinese.
  - **Active entry point:** `.env` `STORY_MAIN` (default `manus/main.tex`) selects the build and lint entry point; `--main` overrides it for one command. Every skill wiring `\input` or reading front/back matter uses the active entry point. Neither `STORY_MAIN` nor `--main` changes the manuscript language.

- **Shared controls.** A skill reads `.env` once for `INVOLVE`, `STORY_LANG`, and `STORY_MAIN` and reuses them for the rest of the run (a later author instruction still changes level or language as above). Every `SKILL.md` opens with a compact 2-line **Shared conventions** pointer naming this file, the exact `§` sections that skill loads (per the Section loading map), those `.env` controls, and the authorization/confirmation boundary; this section is the full contract behind that pointer.

- **Dates and provenance.** Dated artifacts use the system date. An artifact recording model provenance (in STORY, a memory's `model_id`, §10) copies the writing session's id verbatim from the provenance line the session hook injects (§11), read in this order: a resolver command, run at the moment of the write, whose output is copied; an id stated outright, copied even though a mid-session model switch may have staled it; or nothing, and then an id the runtime's own session context states outright, else §11's fallback read tried once, and `unrecorded` only when the session names no model anywhere. Never infer the id from behavior, copy one artifact's value into another, or take a model-family description for an id. Where the session also supplies a post-write check (§11), run it once per artifact that records `model_id`, after its last write and before reporting completion or committing; a nonzero exit blocks both until the value is corrected and the check passes.

- **Ownership.** A skill edits only the files it owns and routes work when ownership changes. To route is to leave an item undone, name its owning skill in the report, and add a `tasks/` line when the item must outlive the run; routing never starts that skill (§8). Shared records are owned by row and field (`notes/outline.md`, `notes/claims.md`, `notes/contributions.md`, `notes/publications.md`, `notes/notation.md`, `tasks/*`), plus these lines in manuscript files:
  - `story-outl-planner`: chapter `\input` lines in the active entry point;
  - `story-refs-curator` (and `story-chap-drafter` when landing the manuscript's first `\cite`): bibliography lines (`\bibliographystyle`/`\bibliography` or `biblatex` `\addbibresource`/`\printbibliography`) in the active entry point, activated only once at least one `\cite` exists in `manus/`;
  - `story-tabs-builder` and `story-figs-designer`: `\listoftables` and `\listoffigures` in the active entry point (uncommented when wiring the first table or figure unless `degree/requirements.md` excludes the list), **and** the `\input{tabs/<owner>_<slug>}` / `\input{figs/<owner>_<slug>}` line inside the owning manuscript `.tex` file (when moving an asset out of an owner file, check for and report any dangling `\tabref`, `\figref`, or `\cref` references for prose follow-up);
  - `story-chap-drafter`: the `\input` of a front- or back-matter file it first fills (in `degree/requirements.md` order, plus re-lettered back-matter `\input` lines), and, for a second-language abstract the entry point cannot typeset under STORY's class, the `cjk` class option, `% !TeX program`, and any `% !LW recipe` line beside it (§5).
  - **Mechanical rekeying (`rekey.sh`).** For any author-confirmed chapter rename, renumber, one-digit → two-digit widening (including front-matter `0_*` → `00_*`), split, merge, back-matter re-lettering, or single-asset cross-owner move, run `bash .agents/scripts/rekey.sh [--dry-run] [--main PATH] move <old> <new> | map <old1>=<new1>...`. It performs conflict-free two-stage moves across `manus/{chaps,backs,figs,figs/srcs,tabs}`, rewrites active entry-point `\input` lines, asset `\input`/`\includegraphics` paths, `notes/outline.md` headings and path cells, other `notes/` ledgers, active `tasks/` lines, and active `miles/*/response/ledger.md` chapter paths — leaving historical `notes/adopt.md`, `tasks/adopt.md`, ticked task lines, and `notes/refs/refs_index.md` untouched (route `refs_index.md` sync to `story-refs-curator`). On an author-approved chapter removal (not split/merge), `story-outl-planner` retires the chapter and its assets (or reassigns on confirmation), drops removed paths from `Stated in`, retires claims left with no built path (§3), and keeps `notes/contributions.md` (`Chapters`) and `notes/publications.md` (`Candidate chapters`) aligned.
  - **Citation sync and rename (`refs.sh`).** Use `bash .agents/scripts/refs.sh [--main PATH] --scan` to inspect active `\cite*` coverage and drift, `--sync-index` to recompute `Used in chapters` in `notes/refs/refs_index.md`, and `--rename <old> <new>` (after author confirmation) to safely rename a citekey on whole-key boundaries across `manus/`, `manus/bibs/reference.bib`, `notes/refs/refs_index.md`, `notes/refs/<key>.md`, and `tasks/{audits,*_promises}.md`.

- **Git and outward transfer.** Write skills commit **once per verified step**, staging only explicit paths that run wrote (`git add -- <paths>` then `git commit -m "<skill-name>: <summary>" -- <paths>`, so already-staged paths stay untouched; never `git add -A`, `git add .`, `git add -u`, or `git commit -a`). Snapshot `git status --porcelain` before writing and never stage a path that already carried uncommitted changes when the run started (name those paths to the author instead); never commit `wkdrs/`, `.env`, or files over 10 MB. Offering to commit a run's explicit paths is a judgment call: `medium` and `high` offer it unless the invocation already authorized committing that scope, and declining is always valid; `low` commits the run's explicit paths unasked and names the commit subject and staged files in the final reply.
  - **Skills that never commit (4):** `story-flow-status` (strictly read-only), `story-evid-curator` (evidence in `mates/` stays in `git status` for author review before commit), `story-proj-adopt` (adopted layout stays uncommitted for author review), and `story-depo-packer` (tags `<source commit>` and leaves `RECORD_<date>.md` and `milestone.yml` for the author to commit and archive).
  - **Committing skills (12) and stageable paths:** `story-syns-coach` (`notes/{story,contributions,publications,claims}.md`, confirmed `degree/` edits); `story-outl-planner` (`notes/{outline,notation}.md`, new `manus/chaps/` scaffolds, entry-point `\input`s, rekeyed paths, confirmed `degree/` edits); `story-chap-drafter` (edited `manus/` target, entry-point wiring, updated `notes/{claims,outline,notation}.md`, resolved non-audit `tasks/`); `story-tabs-builder` (target `manus/tabs/<owner>_<slug>.tex`, owning `\input`, `\listoftables`, updated `notes/` and non-audit `tasks/`); `story-figs-designer` (`manus/figs/<owner>_<slug>.tex`, `manus/figs/srcs/<owner>_<slug>*`, owning `\input`, `\listoffigures`, updated `notes/` including `notes/style.md` `## Visual`, and non-audit `tasks/` including prose-handover checkboxes — never `wkdrs/figs_studio/`); `story-refs-curator` (`manus/bibs/reference.bib`, `notes/refs/`, entry-point bibliography directives, renamed citekey files, resolved non-audit `tasks/`); `story-copy-editor` (edited `manus/` files, `tasks/prose.md`, confirmed `notes/notation.md` fixes — or `notes/style.md` prose sections alone on `style`); `story-clms-auditor` (`notes/{claims,contributions}.md`, `tasks/audits.md` — never `wkdrs/reports/`); `story-cite-auditor` (`tasks/audits.md` when changed — never `wkdrs/reports/`); `story-exam-reviewer` (`miles/<slug>/simulations/SIM_EXAM_<date>*.md` only — never when writing to `wkdrs/reports/`); `story-revs-resolver` (`miles/<slug>/` files, `tasks/*_promises.md`, `notes/claims.md` `Notes`); `story-defn-builder` (`miles/<slug>/milestone.yml`, `miles/<slug>/materials/` editable sources — never `.build/` or `wkdrs/`).
  - **History and outward transfer:** Never push, amend, rebase, reset, force-push, delete a remote branch, force-clean, drop stashes, or delete or move a tag; only `story-depo-packer` creates a local freeze tag, after explicit confirmation. No run uploads, publishes, or submits manuscript, evidence, or package files off the machine: that is an author action. The commit guard (§11) enforces a floor of this rule.

## 8. Verification

- After a change under `manus/`, run `bash execs/run.sh` and, only when it succeeds, `bash execs/scpts/lint.sh --no-build`; after a failed build report lint as `not run (build failed)`. After a run that left `manus/` unchanged but may have changed citations, references, todos, metadata, page limits, or deposit readiness, run `bash execs/scpts/lint.sh`, which builds first. For deposit preflight, run `bash execs/scpts/lint.sh --deposit`.
- Seven zero-Python core Perl 5 helpers back deterministic auditing, rendering, and print-quality verification across skills (exit `0` clean/current, `2` findings/stale/hard-blocker, `1` error/unknown): `audit_inputs.pl` (`story-clms-auditor`, `inputs_sha256` snapshot/check), `cite_check.pl` (`story-cite-auditor`, citation scan, bib hygiene, note resolution, and `inputs_sha256` snapshot/check), `check_conservation.pl` (`story-copy-editor`, exact conservation of numbers, math, keys, `% src:`, `\todo{}`, and float bodies), `style_metrics.pl` (`story-copy-editor`, EN/ZH prose dial and `Never`/notation-canon checks, ignoring `## Visual`), `audit_figs.pl` (`story-figs-designer`, figure inventory, `.map.md`/`.render.yml`, `MANIFEST.md` SHA-256, `<owner>_` key audit, and batch `fig_check.pl` PDF gate), `fig_render.pl` (`story-figs-designer`, headless Chrome vector HTML/SVG rendering with pure-Perl `@font-face` injection, tight standalone table previews, fast chapter-scoped `onpage` previews, contact-sheet `grid`/`pages`, and TeX width `measure`), and `fig_check.pl` (`story-figs-designer`, graded PDF/font/Type 3/type-floor/clipping/overlap/`strays` gate).
- Keep one sentence per source line: run `bash execs/scpts/fmt.sh [FILES...]` on edited English `.tex` files (`fmt.sh` preserves verbatim environments and CJK paragraphs; break Chinese prose one sentence per line by hand). `story-chap-drafter trace` verifies typesetting equivalence with `bash execs/scpts/fmt.sh --check-equiv <orig> <new>`.
- Besides hard failures (visible `\todo`, unreadable or UTF-16/UTF-32 `.tex`, missing/unreadable `.fls`, multiply-defined labels, BibTeX/Biber errors, invalid `milestone.yml` or ledger status tokens, tampered/missing/unregistered `mates/` entries), lint warns on a source newer than the PDF (`--no-build`), an unwired non-retired chapter, misordered chapter `\input`s, a file name off §5, unresolved `degree/requirements.md` rows, unset or mismatched `dissertation_language` under STORY's class, unchecked page limits, unreadable metadata, missing characters in `.log`, and advisory prose-pattern clusters; §6 (Deposit gates) says which warnings block deposit.
- A visible `\todo` fails lint by design: red lint is the normal state of a manuscript with open evidence gaps and blocks only deposit, not drafting. Input discovery is shared by lint and status: when `.fls` is readable, freshness checks cover the active entry point, `.fls` recorded inputs, and `.fdb_latexmk` bibliography sources (excluding unwired and `retired` files so they never cause false `build: stale` loops).
- Re-read each cited evidence value during the run; a remembered value or fingerprint is insufficient.
- Reports and exploratory figure studios under `wkdrs/` (including ephemeral `wkdrs/figs_studio/<owner>_<slug>/` candidate workspaces) are regenerable; durable decisions update `degree/`, `notes/`, `miles/`, or `tasks/`.
- A completion report names the built PDF, page count, lint verdict, ledger changes, and remaining gates, writing `not run` or `not applicable` for any check that does not apply rather than omitting it.

### Completion handoff

- After every completed workflow step, end the user-facing handoff with exactly one localized line beginning `Next action:` (English) or `下一步：` (Chinese); do not scatter alternatives across the report.
- A gate is a precondition of a later stage, and an unmet gate blocks that stage. Gates follow the pipeline: the degree profile; evidence (`missing` or `tampered`); the thesis story (absent, or `discovery`); the outline; chapters, tables, figures, and references, in outline order; polish; audits; the active milestone; and the deposit (§6, Deposit gates). A visible `\todo` is a gate only for the audit and deposit stages.
- Name the earliest unmet gate that can make useful progress: its owning `story-*` skill with a concrete target or exact command, spelling out `involve=<level>` when that differs from what `.env` resolves to (§7) — `story-outl-planner involve=high` — so the line works pasted as printed; at the level `.env` already gives, print the bare command. When no skill owns the needed institutional fact, attribution decision, or other author-only input, label it an author action and name the file or fact to confirm.
- The handoff is a recommendation, not authorization to start a different skill. Continue only when the request already authorizes a multi-step workflow (a typed `story-auto <goal>` is its one standing form: Goal runs, below), stating the handoff first; otherwise stop after the report. A status, explanation, audit, or review-only request authorizes only that deliverable: it ends there and never starts a writing successor, whatever the handoff recommends. Thesis-wide argument, chapter-boundary, attribution, publication-reuse, milestone, and degree-requirement choices still need the author's answer (§7 confirmation points; `AGENTS.md` §1).
- When the requested workflow is complete and no applicable gate remains anywhere in the pipeline (completing the request clears none of them), write `Next action: none — the requested workflow is complete.` (in Chinese, `下一步：无——请求的工作流已完成。`) instead of inventing work. A blocked or failed step still gives one next action: the concrete action most likely to clear the block.

### Goal runs

`story-auto <goal> [involve=<level>]` is a command, not a skill: the one standing authorization for a multi-step workflow. Its procedure, [`.agents/commands/story-auto.md`](../../../.agents/commands/story-auto.md), defines how it loads the core conventions once per goal run, snapshots `git status --porcelain` upfront (refusing to overwrite pre-existing uncommitted shared ledgers), enforces a read-only/audit/review goal guard (never starting a writing successor), skips redundant evidence/audit checks when `inputs_sha256` or `MANIFEST.md` is already current, batches sibling floats before `story-chap-drafter` while capping repeats per `(skill, target, mode, trigger)`, picks each step toward the goal (including `trace` whenever `notes/claims.md` and `mates/MANIFEST.md` exist), turns the goal into a check on repository state, counts clean chapter-scoped audits as progress, and decides when to stop; §11 gives each harness's spelling. The grant's limits:

- Typing `story-auto <goal>` is the explicit grant authorizing the goal run to start all sixteen skills of §9 needed for the stated goal — including the six explicit-only skills marked † — one unit of work per start, each as if the author had typed it, at the goal run's `involve=` level, else `INVOLVE` in `.env` (§7), raised to the level a handoff line spells out when that one asks more, and never lowered by one. For an unmarked skill, start it through the active harness's native skill mechanism; for a skill marked †, announce one line first (what matched, which target), dispatch one subagent that reads that skill's harness-owned manifest in full and follows it with the resolved `involve=` token, and log `what matched -> what ran -> what it wrote` in the decisions record, maintaining a per-target Q&A ledger across multi-turn dialogue restarts. An author action or an action outside the grant still ends the run, with that exact command or action as its `Next action:`.
- Every confirmation point of §7 and every ask-first choice of `AGENTS.md` §1 is still asked and waited on at every level; the run never answers one itself and stops (reporting the pending question verbatim) where nobody can.
- It never imports, registers, refreshes, or pins evidence (writing `mates/`), invents or unconfirmedly writes institutional or degree facts (`degree/`, `milestone.yml`), writes or edits received feedback under `miles/*/feedback/`, declares a deposit ready outside `story-depo-packer` passing `bash execs/scpts/lint.sh --deposit` and Deposit Gates 1–8 with author confirmation, launches or waits on background work, or commits, pushes, uploads, submits, or tags on its own (each started write skill keeps its own explicit-path commit step per §7, never touching pre-existing dirty files snapshotted before the loop; `story-flow-status`, `story-evid-curator`, `story-proj-adopt`, and `story-depo-packer` never commit), and green lint is never its goal.

### Delegation and collaborative multi-agent sessions

Independent thesis units — disjoint chapters (`manus/chaps/*.tex`), figures (`manus/figs/` and `manus/figs/srcs/`), tables (`manus/tabs/`), batched literature reading notes (`notes/refs/<key>.md`), or read-only audit and mock-examination scopes (`story-chap-drafter`, `story-tabs-builder`, `story-figs-designer`, `story-refs-curator`, `story-copy-editor`, `story-clms-auditor`, `story-cite-auditor`, `story-exam-reviewer`) — may fan out in parallel across workers. Single-agent thesis-wide, milestone, adoption, evidence-ingestion, and deposit skills stay serialized. The main agent (coordinator) integrates worker outputs, resolves cross-chapter coherence and notation/claim conflicts, owns shared ledgers (including `tasks/audits.md` and `inputs_sha256` snapshots), and runs `bash execs/run.sh` and `bash execs/scpts/lint.sh --no-build` after landing all edits. When the active host exposes no delegation or multi-agent capability, execute the same units sequentially locally under the same contracts.

When running inside a native collaborative multi-agent or peer-team session, five hard boundaries govern the session while leaving internal collaboration unconstrained:

1. **Free interior.** Team topology, peer discussion, task splitting, temporary helpers, and model choice or switching stay free inside the session: no fixed role roster, no mandatory message-board state machine, and no extra wrapper command.
2. **Skills as outcome contracts.** Each worker acting on a STORY artifact loads the relevant `SKILL.md` and its mapped convention sections as an outcome contract — honoring owned paths, the §2 evidence contract (`% src:` anchors and `\todo{...}`, never invented numbers), §3 status ownership, the §5 human-writing contract where applicable, and §7 provenance (`model_id` resolved in the writing worker's own session, never copied from the coordinator). Coordinator briefs propagate the resolved `involve=<level>`, reply and Markdown language, active `STORY_MAIN`, and confirmed `% degree_level` and `% dissertation_language`.
3. **Workspace policy.** Disjoint-file ownership in the main checkout is the default so `execs/run.sh`, `execs/scpts/lint.sh`, and `mates/` reads work directly across the thesis. An optional temporary isolated workspace may be used for cross-chapter refactors or speculative rewrites; accepted edits must be landed back into the main checkout and verified with `bash execs/run.sh` and `bash execs/scpts/lint.sh --no-build` before the temporary workspace is discarded.
4. **Hard gates and single-writer shared state.** Shared ledgers, entry-point wiring, and explicit-path Git commits (§7) stay single-writer under the coordinator: `notes/*` (`notes/story.md`, `notes/contributions.md`, `notes/publications.md`, `notes/outline.md`, `notes/claims.md`, `notes/notation.md`, `notes/style.md`, `notes/refs/refs_index.md`), the active entry point (`manus/main.tex` or `STORY_MAIN`), `manus/bibs/reference.bib`, `degree/`, `miles/<slug>/milestone.yml`, `tasks/*`, and `.story/memory/`. Workers report proposed ledger or task updates to the coordinator rather than writing shared records concurrently. `mates/` remains read-only to all agents (except `execs/scpts/import.sh` and `story-evid-curator`), `miles/*/feedback/` stays strictly immutable, and deposit readiness remains exclusive to `story-depo-packer` passing Deposit Gates 1–8.
5. **Blind verification, no authority escalation, and stall fuse.** Independent audits and mock examination (`story-clms-auditor`, `story-cite-auditor`, `story-exam-reviewer`, or independent verification passes) run in fresh context and never reuse drafting or editing discussion chatter. Multi-agent mode never expands authority: it does not grant the six explicit-only (`†`) skills, bypass `AGENTS.md` §1 ask-first choices or §7 confirmation points, authorize evidence import or deposit freeze, or default to `involve=low`; all mandatory author confirmations route through the coordinator. If a local peer loop fails to converge after 2–3 rounds on the same conflict, trip the stall fuse and escalate the concrete disagreement to the coordinator or author.

## 9. Skill roster

Skills marked † are explicit-only: they change thesis-wide structure, milestone handling, or institutional packaging and run only when the author explicitly names one or authorizes a `story-auto <goal>` goal run (§8, the one standing grant covering them). The generic `story` router never starts one on its own, and §11 says how each harness enforces this.

| Skill | Owns |
| --- | --- |
| `story-proj-adopt` † | Safe adoption of existing drafts |
| `story-evid-curator` | Evidence import, registration, integrity |
| `story-syns-coach` † | Thesis-level research arc and contribution framing |
| `story-outl-planner` † | Chapter architecture and briefs |
| `story-chap-drafter` | One chapter or front/back-matter file per run |
| `story-tabs-builder` | Evidence-backed tables |
| `story-figs-designer` | Evidence-backed figures and editable sources |
| `story-refs-curator` | Bibliography and reading notes |
| `story-copy-editor` | Authorial voice, natural scholarly prose, terminology, flow, and consistency |
| `story-clms-auditor` | Quantitative and claim traceability audit |
| `story-cite-auditor` | Citation-key and literature-assertion audit |
| `story-exam-reviewer` | Mock examiner or committee review |
| `story-revs-resolver` † | Feedback point ledger and dispositions |
| `story-defn-builder` † | Defense narrative and deck |
| `story-depo-packer` † | Deposit preflight, package, and freeze record |
| `story-flow-status` | Read-only status and next action |

## 10. Project memory

`.story/memory/` holds what a session learned that no repository file owns, one fact per file, and reaches later sessions as an index a session hook builds from the files' frontmatter. Evidence, claims, institutional requirements, publication reuse, feedback, and promises already have owners (§1, §2); memory is the residue, a navigation aid that is never evidence and yields to any repository file it contradicts. `AGENTS.md` §8 says when a memory is offered and when `INVOLVE=low` records one unasked. The types are `env`, a machine or TeX-toolchain fact and the one type that ages; `pref`, a standing author workflow preference; `insight`, a reusable project judgment; and `deadend`, an approach tried and rejected.

**Where it lives.** `.story/memory/<slug>.md` is versioned and travels with a clone; the STORY template ships only `.story/memory/.gitkeep`. The git-ignored `.story/memory/local/<slug>.md` holds a `machine:` scoped fact and any memory the author keeps off the repository, whatever its scope: the split follows where a fact travels, not where it holds.

**The file.** A frontmatter block between bare `---` lines, with lowercase English keys: `type`; `scope` (`global`, `machine:<name>`, `milestone:<slug>`, or `manus:<path>`); `summary`, required because it is the index line, stating what the fact *is* ("biber is missing here; the bibliography builds only with bibtex") rather than what it is about; `language`, `en` or `zh`, the language of the summary and body as §7 resolved it; `verified`, the system date it was last confirmed; `model_id` (§7); `source`, the originating artifact or `conversation`; and an optional `supersedes`. The body states the fact in one sentence, then why it matters and how to apply it. A memory takes no translated twin.

**The index.** Nothing is hand-written. The hook lists every readable `<slug>.md` file in both directories (skipping non-files and broken symlinks), newest `verified` first, the versioned store before `local/`, and nothing for an empty store:

    - <type> · <scope> · <verified> · [<slug>](<slug>.md) — <summary>

Frontmatter is read literally: an unclosed block or a CRLF file is not listed, values keep any quotes (a quoted `verified` date still ages and sorts as the date it quotes), a file without `summary` is listed by its first body line, and an `env` memory (by its type token, whatever the summary's language) whose `verified` date is more than 180 days old is marked stale; other types never age. Every copy of the hook prints the same lines as plain text with `--list` (§11). Open the file before relying on a line, and past roughly 60 memories retire rather than accumulate.

**Retiring.** Re-verified: set `verified` to today and `model_id` to the checking model. Superseded: write the new memory with `supersedes: <old-slug>` and delete the old file. Wrong: delete it. A deletion is confirmed with the author at every involve level (§7).

## 11. Harness adapters

This is the one section of this file that names a harness: everything above holds for all of them, and a manifest implements it without changing scope, authority, or artifact ownership.

### Invocation and tags

| Harness | Tag | Skill | Router | Goal run (§8) |
| --- | --- | --- | --- | --- |
| Antigravity | `agy` | `/story-<name>` | `/story`, a wrapper skill in `.agy/skills/` | `/story-auto`, the same |
| Claude Code | `claude` | `/story-<name>` | `/story` | `/story-auto` |
| Codex | `codex` | `$story-<name>` | `$story`, from the repository's `story` plugin | `$story-auto`, from the same plugin |
| Cursor | `cursor` | `/story-<name>` | `/story` | `/story-auto` |
| Devin | `devin` | `/story-<name>` | `/story`, a wrapper skill in `.devin/skills/` | `/story-auto`, the same |
| DeepSeek Harness (DSH) | `dsh` | `/skill:story-<name>` | `/story`, from `.dsh/commands/story` | `/story-auto`, from the same package |
| Kimi Code | `kimi` | `/skill:story-<name>` | `/story`, from `.kimi-code/plugins/story` | `/story-auto` (`/skill:story-auto`), from the same plugin |
| Pi | `pi` | `/story-<name>`, a prompt template | `/story` | `/story-auto`, a prompt template |
| Qwen Code | `qwen` | `/story-<name>` | `/story` | `/story-auto` |

- **Tags and ownership.** The tag is what `STORY_HARNESSES` and `execs/update.sh --harnesses` take; `kimi` owns `.kimi-code/`, and `agy` owns `.agy/` with `.agents/hooks.json` and `.agents/skills.json`. Antigravity and Devin have no skill tree of their own: both load `.agents/skills/` natively, and their `/story` and `/story-auto` wrappers sit outside it so no other harness loads them. Antigravity loads no command files, so `.agents/skills.json` registers `.agy/skills/`.
- **Explicit-only (`†`) enforcement.** The six `†` skills of §9 carry `allow_implicit_invocation: false` in Codex's `.codex/skills/<name>/agents/openai.yaml` (linked from `.agents/skills/<name>/agents/openai.yaml`) and `disable-model-invocation: true` in every other named tree's generated `SKILL.md`. Because Codex validates `.agents/skills/`, those neutral manifests cannot carry harness-private frontmatter keys:
  - Pi excludes `.agents/skills/` in `.pi/settings.json`;
  - Cursor also discovers `.agents/skills/`, so `.cursor/rules/skill-roots.mdc` enforces `†`, and `.cursor/rules/agent-instructions.mdc` mirrors `AGENTS.md` (both synced by `.github/scripts/port.sh`);
  - Devin reads `.agents/skills/`, so `.devin/skills/<†-skill>/SKILL.md` (`triggers: [user]`, generated by `port.sh`) shadows each `†` skill, `.devin/rules/skill-roots.md` pins `.agents/skills/`, and `.devin/config.json` disables imports of the Claude Code, Codex, and Cursor trees;
  - Antigravity enforces `disable-model-invocation: true` on `.agy/skills/story` and `.agy/skills/story-auto`, while its workspace discovery of `.agents/skills/` outranks `.agents/skills.json`, so `AGENTS.md` §7 explicitly lists all six `†` skills and requires explicit author invocation, explicit confirmation, or a user-typed `/story-auto <goal>` grant before running any of them.
- **Goal-run (`story-auto`) guard.** Claude Code's command and Antigravity's wrapper set `disable-model-invocation: true`, Codex's plugin sets `allow_implicit_invocation: false`, Kimi's plugin sets `disableModelInvocation: true`, and Devin's wrapper sets `triggers: [user]`; Cursor, DSH, Pi, and Qwen Code run commands only when typed. Codex and Kimi Code copy their plugins on install, so reinstall after plugin changes.
- **Harness-specific frontmatter.** Only Claude Code and Qwen Code read a skill's `argument-hint`; Pi reads it from `.pi/prompts/*.md`, and Devin sets it on its `/story` and `/story-auto` wrappers under `.devin/skills/`. Only Claude Code reads `effort:`, which its copy of `story-flow-status` sets (`effort: medium`).

### Hooks and model provenance

Shared hook logic lives in the canonical eight-script Bash 3.2 / POSIX awk core under `.agents/scripts/` (`json.awk`, `json.sh`, `shell_heredoc.sh`, `commit_guard.sh`, `bash_gate.sh`, `involve.sh`, `memory.sh`, `model_id.sh` — alongside `rekey.sh` and `refs.sh`) so every harness ships thin adapters without duplicating rules or requiring `jq` or Python; a hook that cannot load `.agents/scripts/` exits 1 naming `execs/update.sh` as the fix.

Each tree's `hooks/` directory (Pi: `.pi/extensions/story-hooks/`, Antigravity: `.agy/hooks/`) holds:

- `story_model_id.sh` (`model_id.sh`, provenance line read by §7);
- `story_memory.sh` (`memory.sh`, §10 index builder, short-circuiting empty stores and tolerating CRLF);
- `story_commit_guard.sh` (`commit_guard.sh`, wrapping `PreToolUse` in Antigravity, Claude Code, Codex, Devin, DSH, Kimi Code, and Qwen Code, `beforeShellExecution` in Cursor, and `tool_call` in Pi — handling wrapper flags such as `env -u`, `xargs -I`, `timeout -s`, `git commit -m <msg> <path>`, and O(1) batched `cat-file` size checks);
- `story_involve_gate.sh` (`involve.sh`, in Antigravity, Claude Code, Codex, Devin, and Qwen Code — normalizing both physical and logical project roots, rejecting `..` and protected paths, using cached reverse-chunk transcript scanning where transcripts are available, and recording prompt-level `involve=` in Devin via `story_involve_record.sh` on `UserPromptSubmit`);
- `story_bash_gate.sh` (`bash_gate.sh`, in Claude Code and Devin — sharing wrapper-flag parsing and rejecting automatic approval for writes to protected paths, root dotfiles/dotdirs, outside-project paths, destructive interpreter flags, and network uploads).

| Harness | Registered in | Provenance event → what it injects → when the id is read |
| --- | --- | --- |
| Antigravity | `.agents/hooks.json` | `SessionStart` → a `--resolve` command over `transcriptPath` (with concrete `modelName` fallback); `modelName` / session context / `unrecorded` when no transcript is named → as you write |
| Claude Code | `.claude/settings.json` | `SessionStart` → a `--resolve` command over the transcript, or the id when no transcript is named → as you write |
| Codex | `.codex/hooks.json`, active once approved with `/hooks` | `SessionStart` (all sources, `/clear` included) → the exact `session_model_id`, a `--resolve` command over the rollout, and the `--check` command → as you write, then after |
| Cursor | `.cursor/hooks.json` | `sessionStart` → the id → at session start |
| Devin | `.devin/hooks.v1.json` | `SessionStart` → a `model` field when one is carried, which the documented payload is not → at session start |
| DSH | `.dsh/hooks.json`, enabled by `bash .dsh/hooks/install.sh` (which verifies `./.dsh/hooks.json` explicitly) and the per-profile hooks bridge | `SessionStart` via the bridge → a `--resolve` command over the session log (`zstd` on PATH when it is compressed) → as you write |
| Kimi Code | the global `config.toml`, once per machine: `bash .kimi-code/hooks/install.sh` writes the entries `.kimi-code/hooks.example.toml` shows | `UserPromptSubmit` → `default_model` from `~/.kimi-code/config.toml` → from config, never the session |
| Pi | `.pi/extensions/story-hooks/index.ts`, once the project is trusted | `before_agent_start`, again after `model_select` → the live provider/model id → at the prompt that uses it |
| Qwen Code | `.qwen/settings.json` | as Claude Code (`--resolve` pre-allowed in `permissions.allow`) |

**Per-harness operational notes:**

- **Antigravity:** `.agents/hooks.json` commands run from `.agents/` via `sh`, so commands start `../.agy/hooks/`. `SessionStart` carries `modelName` and `transcriptPath` and fires for each `invoke_subagent` child conversation; `PreToolUse` handles both CLI (`write_file`/`edit_file` with `Path`, `{"decision":"auto_approve"}`) and IDE (`TargetFile`) tools, and `run_command` with top-level `cwd`. Verified live on `agy 1.6.3`: `invoke_subagent.Model` enforces a strict per-session enum accepting the four built-in tiers (`inherit`, `flash_lite`, `flash`, `pro`) plus enabled Gemini display names on personal Google Account Gemini sessions, while child `transcript.jsonl` `PLANNER_RESPONSE.model` records the concrete slug resolved verbatim by `story_model_id.sh --resolve`.
- **Claude Code, Codex, and Qwen Code:** Claude Code (`story_involve_level.sh`), Codex, and Qwen Code all resolve the session's latest typed `/story*`, `/swarm`, or `/teamwork` command's `involve=` token (including single-wrapper forms) from their transcript, falling back to `.env`. Codex resolves the project root from its hook script's own path and fires `story_model_id.sh` on every `SessionStart` (including `/clear`). Both `.claude/settings.json` and `.qwen/settings.json` pre-allow their `--resolve` command.
- **Devin:** payloads name no transcript, so `UserPromptSubmit` runs `story_involve_record.sh` to persist the latest typed `/story*`, `/swarm`, or `/teamwork` `involve=` token (falling back to `.env`), and Devin fires no `SubagentStart`; its commit guard blocks by exit code 2 regardless of the bash gate's answer.
- **Pi:** `.pi/extensions/story-hooks/index.ts` passes `ctx.cwd` to `story_commit_guard.sh` (60 s timeout, fail-closed on timeout or execution error) so worktree and subdirectory commits are evaluated in the right repository root. Pi also bundles `.pi/extensions/story-permission-gate.ts`, `.pi/extensions/story-questionnaire.ts`, `.pi/extensions/story-subagent/`, and three named agents under `.pi/agents/` (`story-auditor`, `story-collector`, `story-implementer`).
- **Kimi Code:** `/tmp` session markers isolate by `${UID}` and project-path hash, and `story_memory.sh` checks the marker before scanning (O(1) after turn 1). Because `UserPromptSubmit` does not fire when a skill is opened directly by slash command before any plain user message, neither the memory index nor the provenance line is injected in that turn — read `default_model` once before writing `unrecorded` (below), and run `bash .kimi-code/hooks/story_memory.sh --list` if memory context is needed.
- **Updates and freshness:** Antigravity, Claude Code, Cursor, Devin, and Qwen Code load registrations automatically; `execs/update.sh` preserves a thesis's own registration files and reports any missing STORY hook. An id read as you write cannot be stale; Cursor's and Kimi's can after a mid-session model switch, while Pi's latest line names the writing model.

Run a resolver from the project root exactly as the injected line quotes it — `bash .agy/hooks/story_model_id.sh --resolve <transcript_path> [session_model]`, `bash .claude/hooks/story_model_id.sh --resolve <transcript_path> [session_model]`, the same under `.codex/hooks/` and `.qwen/hooks/`, or `bash .dsh/hooks/story_model_id.sh --resolve [transcript_path]` — and copy its output. Claude Code and Codex resolvers read the runtime's per-turn record and keep the session-start id only when it names the same model (preserving suffixes such as `claude-opus-4-6[1m]`); Antigravity's reads the latest concrete `PLANNER_RESPONSE` model (skipping `auto`), Qwen Code's prints the transcript's id whenever present, and DSH's reads `DSH_SESSION_JSONL` when no path is given and takes no session model. A Claude Code delegate resolves its own transcript under `subagents/`, with no session model; Claude Code also states the model in its system prompt. For Kimi's slash-command fallback:

```bash
grep -E '^[[:space:]]*default_model[[:space:]]*=' "${KIMI_CODE_HOME:-$HOME/.kimi-code}/config.toml"
```

Codex supplies §7's post-write check: `bash .codex/hooks/story_model_id.sh --check <artifact> <rollout> <session_model>` compares the artifact's `model_id` with the output of `--resolve <rollout> <session_model>`, else `unrecorded`, and exits nonzero on a mismatch. `bash .claude/hooks/story_memory.sh --list`, or the same under any other tree's hook directory, prints the §10 index.

### Multi-agent adapters

All nine harnesses enforce the §8 delegation baseline and five multi-agent boundaries according to each runtime's native capabilities, without adding a third slash command or static workflow files:

- **Antigravity (`agy`):** Pick the lightest primitive for the job: single delegated tasks or blind audits use `invoke_subagent` (or `define_subagent` for custom read-only roles); large-batch schema-bound collection (such as batched literature reading or chapter claim/citation sweeps) or physically isolated blind verification inside a session may invoke `run_workflow(Script=...)` inline on demand (`parallel()`/`pipeline()` + JSON `schema`, without shipping static `.agy/workflows/*.py` files and never crossing an author confirmation point); collaborative peer sessions use `/swarm` or `/teamwork` under §8's boundaries. `invoke_subagent` defaults strictly to `Model: "inherit"` and honors explicit author requests for a concrete Gemini model (exact display name from the active session's `Model` enum on `agy 1.6.2+` personal Google Account Gemini sessions), falling back strictly to `inherit` with a one-line disclosure if unlisted (never guessing or silently downgrading); never pass the parent session's resolver command so each child resolves its own slug `model_id` via `SessionStart` `--resolve`. `run_workflow(Script=...)` stays on the four built-in tiers (`inherit`, `flash_lite`, `flash`, `pro`). In `/swarm`, disjoint files in the main checkout default to `workspace: "inherit"`, while cross-chapter refactors or speculative rewrites may use `workspace: "share"` or `"branch"` provided accepted edits are landed back into the main checkout and verified with `bash execs/run.sh` and `bash execs/scpts/lint.sh --no-build` before `kill` deletes the temporary workspace. `/swarm` workers run on the coordinator's model by default, support pinning via `swarm(action="models", all=true)` (accepting both slugs and display names, including non-Gemini models when listed), and switch via `swarm(action="model")` on quota/capacity limits or author request, each resolving its own `model_id` with `story_model_id.sh --resolve`. `.agents/scripts/involve.sh` and `json.sh` recognize standalone `/swarm` and `/teamwork` prompts and single-wrapper forms (such as `/swarm /story-auto ... involve=low`), resetting to `.env` when a later command omits `involve=` while keeping protected paths (`mates/`, `degree/`, `miles/*/feedback/`, root dotfiles/dotdirs) prompted at every level.
- **Claude Code (`claude`):** Native Agent Teams and parallel `Agent` dispatches follow §8's boundaries. Independent audits and `story-exam-reviewer` run in fresh `Agent` or `Explore` subagents without reusing drafting chat. `SubagentStart` supplies each delegate's own `story_model_id.sh` and `story_memory.sh` context (never pass the parent's `--resolve` command). Transcript `involve=` hooks (`involve.sh` / `json.sh`) also recognize `/swarm` and `/teamwork` alongside `/story*`.
- **Codex (`codex`):** Multi-agent sessions (`spawn_agent` and parallel subagents) follow §8's boundaries, with each worker resolving and verifying its own `model_id` against its own rollout. Transcript `involve=` scanning (`involve.sh` / `json.sh`) recognizes `$story*`, `/story*`, `/swarm`, and `/teamwork` (including single-wrapper forms) and resets to `.env` on a tokenless command.
- **Kimi Code (`kimi`):** `AgentSwarm` sessions follow §8's boundaries, isolating blind audits and mock examinations from drafting chatter, keeping shared ledgers and Git commits single-writer under the coordinator, and preserving every `†`, confirmation, and Deposit Gates 1–8 boundary.
- **Pi (`pi`):** Parallel execution uses the bundled `story_subagent` extension (`tasks[]` parallel fan-out and `chain[]` staged pipelines) paired with `.pi/agents/` (`story-auditor` read-only and context-isolated for blind audits/exams, `story-collector`, `story-implementer`), falling back to local sequential execution when extensions are untrusted.
- **Cursor (`cursor`), Devin (`devin`), DeepSeek Harness (`dsh`), and Qwen Code (`qwen`):** Implement §8's delegation baseline through single-layer subagent dispatch where supported, or sequential local execution otherwise. When a user runs multiple external agents against one thesis checkout, §8's single-writer ledger/commit rule, read-only `mates/` and immutable `miles/*/feedback/`, blind audit boundary, and zero authority escalation still bind. Devin (`UserPromptSubmit` `story_involve_record.sh`) and Qwen Code (transcript `story_involve_gate.sh`) also recognize `/swarm` and `/teamwork` prompts alongside `/story*` with the same `.env` reset semantics.
