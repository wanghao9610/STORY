<div align="center">
  <img src="docs/srcs/story-project-icon.png" alt="STORY project icon" width="128">
  <h1>STORY</h1>
  <p><strong>Systematic Toolchain for Organizing Research over Years</strong></p>
  <p><em>STAR takes the STAGE to tell a STORY.</em></p>
  <p><a href="https://wanghao9610.github.io/STORY/"><strong>Documentation site</strong></a></p>
</div>

**Language:** English | [简体中文](README.zh-CN.md)

STORY turns academic research and engineering work into one coherent, defensible, and deposit-ready bachelor's thesis (or undergraduate capstone design), master's thesis, or doctoral dissertation. It keeps the manuscript, research evidence, publication reuse, degree requirements, chapter plans, contribution and claim records, committee feedback, defense materials, corrections, and deposit history in predictable locations. Researchers and AI writing agents work from the same repository-owned instructions, so the thesis can be resumed across sessions and examined long after a particular chat has disappeared.

The central contract is provenance. Every quantitative or comparative statement in the thesis traces to a fingerprinted file under `mates/` or remains visibly unresolved as `\todo{...}`; every assertion about cited work is checked against a reading note or imported source; every degree contribution records its evidence, chapter, publication, and attribution boundaries. STORY therefore treats a thesis as a synthesis of research rather than a stack of papers pasted together.

STORY has two layers: this repository is the **template**; one degree thesis = one **instance**, created by cloning the template or installing its skeleton into an existing thesis repository with `execs/update.sh --adopt`. An instance may import any number of [STAR](https://github.com/wanghao9610/STAR) research repositories, [STAGE](https://github.com/wanghao9610/STAGE) paper repositories, other STORY theses, and manually registered sources. The pairing is optional—STORY also works as a standalone thesis repository.

## Contents

- [Contents](#contents)
- [STAR · STAGE · STORY](#star--stage--story)
- [What STORY provides](#what-story-provides)
- [Project structure](#project-structure)
- [Thesis template](#thesis-template)
  - [English and Simplified Chinese](#english-and-simplified-chinese)
  - [Degree profile and institutional formats](#degree-profile-and-institutional-formats)
  - [University template branches](#university-template-branches)
- [Quick start](#quick-start)
  - [1. Create the thesis repository](#1-create-the-thesis-repository)
  - [1b. Or adopt a thesis repository that already exists](#1b-or-adopt-a-thesis-repository-that-already-exists)
  - [2. Configure the local runtime and degree profile](#2-configure-the-local-runtime-and-degree-profile)
  - [3. Path A: import existing research](#3-path-a-import-existing-research)
  - [4. Path B: register standalone evidence](#4-path-b-register-standalone-evidence)
  - [5. Build and lint](#5-build-and-lint)
  - [6. Start the thesis workflow](#6-start-the-thesis-workflow)
- [Writing workflow](#writing-workflow)
- [The path from research to deposit](#the-path-from-research-to-deposit)
- [Evidence, attribution, and the claim ledger](#evidence-attribution-and-the-claim-ledger)
- [Degree milestones](#degree-milestones)
- [Agent harnesses](#agent-harnesses)
  - [Hooks and permissions](#hooks-and-permissions)
- [Project memory](#project-memory)
- [Updating STORY skills and workflow docs](#updating-story-skills-and-workflow-docs)
- [Project conventions](#project-conventions)
- [Adapting STORY to a thesis](#adapting-story-to-a-thesis)
- [Requirements](#requirements)
- [Change log](#change-log)
- [Citation](#citation)
- [License](#license)

## STAR · STAGE · STORY

The three projects cover successive scales of a researcher's work. Use any one independently, or connect them through fingerprinted evidence.

| Project | Scope | Links |
| --- | --- | --- |
| **STAR** — Systematic Toolchain for AI Research | Runs one research project from idea through reproducible experiments and paper-ready evidence. | [Website](https://wanghao9610.github.io/STAR/) · [GitHub](https://github.com/wanghao9610/STAR) |
| **STAGE** — Systematic Toolchain for Authoring, Guiding, and Editing | Turns one research contribution into a traceable paper, review cycle, and submission package. | [Website](https://wanghao9610.github.io/STAGE/) · [GitHub](https://github.com/wanghao9610/STAGE) |
| **STORY** — Systematic Toolchain for Organizing Research over Years | Shapes academic research or capstone design work into a defensible bachelor's thesis (or undergraduate capstone design), master's thesis, or doctoral dissertation, defense, and deposit. | **Current project** · [Website](https://wanghao9610.github.io/STORY/) · [GitHub](https://github.com/wanghao9610/STORY) |

The handoff is one-way and auditable: STAR produces research records and results; STAGE turns a contribution into a paper and its review history; STORY snapshots the relevant artifacts as read-only evidence and synthesizes them at degree scale. Fix an upstream value at its source, then re-import it—never edit the snapshot in place.

## What STORY provides

- **A complete thesis workspace** for front matter, chapters, appendices, figures, tables, bibliography, institutional records, milestones, and durable open work.
- **A generic, buildable LaTeX template — plus 13 pre-adapted university branches**: `main` supports English and Simplified Chinese bachelor's theses (including undergraduate capstone designs), master's theses, and doctoral dissertations with the reusable class, authoring macros, and bibliography style separated from thesis content; 13 dedicated university branches ([University template branches](#university-template-branches)) adapt the manuscript layer to institutional LaTeX classes while sharing the exact same STORY workflow.
- **A fingerprinted evidence layer** under `mates/`, importing selected artifacts from multiple STAR, STAGE, STORY, or structured generic repositories while preserving source paths, commits, import dates, and SHA-256 fingerprints.
- **A thesis-level source of truth** under `notes/`: the central argument, research arc, contribution map, publication/reuse map, chapter architecture, notation, style, reading notes, and claim ledger are created on demand by their owning workflows.
- **Degree-aware standards**: `degree/profile.tex` selects `bachelor` (academic research or engineering/capstone design), `master`, or `doctoral`; level-specific synthesis, examination, and defense expectations stay disabled while that fact is unknown, while Deposit Gates 1–8 and the evidence/attribution bar remain uniform across all three levels.
- **Institutional facts kept separate from guesses**: official requirements, title-page wording, committee records, templates, limits, approvals, and deadlines enter only from author-confirmed sources under `degree/` and `miles/`.
- **The full thesis lifecycle through sixteen skills**: adoption, evidence curation, synthesis, outlining, chapter drafting, figures, tables, references, copy editing, audits, mock examination, feedback resolution, defense, deposit, and status reporting.
- **Deterministic build, checks, and mechanical helpers**: `execs/run.sh` builds out of tree; `lint.sh` checks references, todos, degree-profile consistency, page limits, formatting, and (`--deposit`) all deterministic deposit gates; `fmt.sh` keeps English prose at one sentence per line and verifies anchor-only equivalence (`--check-equiv`); `import.sh` tracks drift (`--diff`), integrity (`--check`), manual registration (`--register`), and claim impact (`--impact`); `.agents/scripts/{rekey,refs}.sh` automate chapter/asset rekeying and citation syncing.
- **One workflow across nine agent harnesses**: Antigravity, Codex, Claude Code, Cursor, Devin, DeepSeek Harness, Kimi Code, Pi, and Qwen Code share the same neutral skills and request router.
- **Project-owned memory** under `.story/memory/` for durable session knowledge that no evidence, degree, note, milestone, or task file already owns.
- **Replies and notes in English or Simplified Chinese**: `STORY_LANG` sets the language a run replies and writes in, and this README and the skills guide also ship in Simplified Chinese, while paths, IDs, states, commands, and machine-readable fields remain stable in English.

See [Writing workflow](#writing-workflow) for each skill's responsibility and output. The [STORY Workflow Skills Guide](docs/mds/story-workflow/writing-workflow-skills.md) gives the compact pipeline; the [Writing Workflow Conventions](docs/mds/story-workflow/writing-workflow-conventions.md) define the evidence, degree, milestone, language, and verification contracts every skill follows.

## Project structure

```text
STORY/
├── manus/                         # Thesis source
│   ├── main.tex                   # English entry point
│   ├── main-zh.tex                # Buildable Simplified Chinese starter
│   ├── fronts/                    # Abstract, acknowledgements, declarations
│   ├── chaps/                     # Numbered chapters: <nn>_<slug>.tex
│   ├── backs/                     # Appendices and other back matter: <letter>_<slug>.tex
│   ├── figs/                      # Figure files <owner>_<slug>.tex; figs/srcs/ holds PDFs & editable sources (.html/.py/...)
│   ├── tabs/                      # Evidence-backed LaTeX tables: <owner>_<slug>.tex
│   ├── bibs/                      # reference.bib (created on first use)
│   └── stys/                      # story.cls, story.sty, story.bst
├── mates/                         # Imported evidence snapshots—read-only
│   ├── <source-slug>/             # One namespaced source repository
│   ├── manual/                    # Manually supplied research artifacts
│   └── MANIFEST.md                # Provenance and SHA-256 ledger
├── degree/                        # Author-confirmed institutional facts
│   ├── profile.tex                # Degree level, language, title-page metadata
│   ├── requirements.md            # Sourced degree and deposit checklist
│   └── committee.md               # Confirmed supervision and committee record
├── notes/                         # Thesis narrative and writing metadata
│   ├── story.md                   # Central argument and degree research arc
│   ├── contributions.md           # Contribution → evidence/publication/chapter
│   ├── publications.md            # Authorship, reuse, permissions, overlap
│   ├── outline.md                 # Chapter briefs and visual plans
│   ├── claims.md                  # Claim ledger
│   ├── notation.md                # Thesis-wide notation
│   ├── style.md                   # Measurable prose conventions & ## Visual design system (co-owned)
│   └── refs/                      # Reading notes and reference index
├── miles/                         # Proposal, reviews, examination, defense, deposit
│   └── <slug>/                    # milestone.yml, feedback/, simulations/, response/, materials/, template/, RECORD_*.md
├── tasks/                         # Durable unresolved work and feedback promises
├── wkdrs/                         # Builds, regenerable reports, and ephemeral figs_studio/; gitignored
├── execs/
│   ├── run.sh                     # Thesis build entry point
│   ├── update.sh                  # Sync upstream workflow files; --adopt installs the skeleton
│   └── scpts/                     # import.sh, lint.sh, fmt.sh, inputs.sh
├── docs/                          # Project documentation
│   ├── index.html                 # Documentation entry point for GitHub Pages (→ htmls/story.html)
│   ├── exmps/                     # Self-documenting bilingual LaTeX example theses + prebuilt EN/ZH PDFs
│   ├── htmls/                     # Landing pages: story.html + story_zh.html
│   ├── mds/story-workflow/        # Conventions + skills guide (upstream-managed)
│   └── srcs/                      # Documentation images and other static assets
├── .story/memory/                 # Project memory; local/ is git-ignored
├── .agents/                       # Neutral skills (+ references/ & 7 Perl helpers), /story, /story-auto, 8-core scripts/ + rekey/refs
├── .codex/                        # Codex hooks, manifests, and $story / $story-auto plugin
├── .claude/ .cursor/ .dsh/        # Harness-specific entry points and hooks
├── .kimi-code/ .pi/ .qwen/        # Harness-specific entry points and hooks
├── .agy/ .devin/                  # Antigravity and Devin wrappers and hooks; both read .agents/skills
├── .env.example                   # Local configuration example
├── AGENTS.md                      # Shared rules for AI writing agents
└── README.md
```

The abbreviated directory names follow STAR and STAGE:

| Directory | Stands for | Contents |
| --- | --- | --- |
| `manus/` | Manuscript | The thesis's LaTeX sources |
| `fronts/` | Front matter | Abstract, acknowledgements, declarations, and other preliminary material |
| `chaps/` | Chapters | One `<nn>_<slug>.tex` file per thesis chapter, keyed in outline order |
| `backs/` | Back matter | Appendices and other material after the main chapters, `<letter>_<slug>.tex` |
| `figs/` | Figures | Figure files `<owner>_<slug>.tex`, with rendered graphics and editable sources (PDF, HTML/SVG, `.py`, PPTX, …) under `srcs/` |
| `tabs/` | Tables | Evidence-backed tables `<owner>_<slug>.tex` |
| `bibs/` | Bibliographies | The thesis bibliography |
| `stys/` | Styles | Reusable class, package, and bibliography style |
| `mates/` | Materials | Fingerprinted, read-only evidence snapshots |
| `miles/` | Milestones | One directory per proposal, review, defense, correction round, or deposit attempt |
| `execs/` | Executions | Build and update entry points; `scpts/` holds utilities |
| `wkdrs/` | Work directories | Builds and ephemeral reports, never durable project state |
| `exmps/` | Examples | Self-documenting bilingual LaTeX thesis examples and prebuilt PDFs |
| `mds/` | Markdowns | Markdown documentation grouped by topic |
| `srcs/` | Static sources | Documentation images and editable visual sources |

Files under `chaps/`, `backs/`, `figs/`, `figs/srcs/`, and `tabs/` are named `<key>_<slug>.<ext>`: one underscore, then a lowercase slug whose words are joined by `-`, a Chinese twin ending in `-zh`. A chapter's key is its two-digit number and an appendix's a letter, while a figure file, its graphic or source, or a table takes `<owner>`, the key of the one chapter or appendix that includes it (`00` for front matter, or `0` in a thesis that keeps one-digit chapter keys), with no number of its own; `fronts/` stays unprefixed. With these names a directory lists in the same order in git and the terminal as in VS Code, Overleaf, and Finder, and `lint.sh` warns on a name off the scheme ([§5 of the conventions](docs/mds/story-workflow/writing-workflow-conventions.md#manuscript-file-names)).

Three rules matter more than the directory names. `mates/` is read-only except through `execs/scpts/import.sh` and `story-evid-curator`; `wkdrs/` is regenerable, so durable outcomes belong in `notes/`, `miles/`, or `tasks/`; and a fresh clone intentionally contains only `notes/.gitkeep` and `notes/refs/.gitkeep`. The workflow that owns a `notes/*.md` artifact creates it on first use—absence means “not initialized,” not “missing from the template.”

## Thesis template

The template separates reusable typesetting from author-owned content and institutional facts:

| Layer | File | Owns |
| --- | --- | --- |
| Thesis entry point | `manus/main.tex` or `manus/main-zh.tex` | Front/chapter/back order, thesis-wide macros, bibliography activation |
| The look | `manus/stys/story.cls` | Minimalist all-serif editorial book layout, page geometry, monograph cover, running headers, headings, captions, algorithms, localization, hyperlinks, citations |
| The authoring layer | `manus/stys/story.sty` | `\todo`, monochrome `\cmark`/`\xmark`, bilingual reference helpers, guarded table macros (`\tablestyle`, `x`/`y`/`z`/`P`/`Y`, `Light*` tints), `\graphicspath`, and institutional-swap fallbacks |
| Bibliography style | `manus/stys/story.bst` | How bibliography entries are typeset |
| Degree facts | `degree/profile.tex` | Degree level, thesis language, official title-page fields, confirmed page limit |

Project-specific commands such as `\newcommand{\method}{...}` belong in the entry point, not in `story.cls` or `story.sty`. The separation makes an institutional-format adaptation reviewable; an instance owns its entire `manus/` tree, and `execs/update.sh` never replaces it.

**`story.cls` (v0.8) — options and editorial typography.** The class accepts normal `book` options (`10pt|11pt|12pt`, `oneside|twoside`, `openany|openright`, `letterpaper`, `b5paper`, and `geometry` `paper=` options) plus `draft|final`, `en|english|zh|chinese`, `cjk`, `fontset=<name>` (default `yinshui` where `ctex` ships it, else `fandol`), `zihao=<value>` passthrough in Chinese mode, `nobib|biblatex` (skip `natbib`), and `authoryear|numbers`. The default is English final mode on A4 paper with `oneside`, `openany`, `margin=2.5cm`, and `bindingoffset=0.6cm`; body typography defaults to `11pt` with `1.25` leading in English and `zihao=-4` (overridable via `zihao=`) with `1.38` leading in Chinese. It pairs a minimalist all-serif editorial stack — `XCharter` + `newtxmath` (under pdfLaTeX) + `zi4`/`Inconsolatazi4` (falling back automatically to `lmodern`/`cmvtt` when absent) — with `ctexbook`/`ctex` CJK fonts (`yinshui` on current TeX Live, which no longer includes `fandol`, and `fandol` on older releases; overridable via `fontset=`) in `zh` and `en+cjk` modes. Under XeLaTeX or LuaLaTeX, `cjk` loads `ctex` with `scheme=plain` so an English thesis can typeset Chinese text without altering English headings or layout; under pdfLaTeX, `cjk` stops with an error asking for `% !TeX program = xelatex`; with `zh` it has no effect.

**Monograph layout, headers, captions, and algorithms.** Body text, headings, and the cover stay in pure editorial ink; optional `\thesiscolor{black|blue|green}` (default `black`) colors hyperlinks and citations only. `\maketitle` sets a centered minimalist monograph cover with optional `\thesislogo[height]{file}` and `\shorttitle{...}` (used in running headers, falling back to `\title`). Running headers use `fancyhdr` with a single top hairline (`oneside`: short title left and chapter right; `twoside`: chapter on even pages and section on odd pages; clean folio-only `plain` chapter openers with no header rule), paired with minimalist eyebrow chapter openers (`titlesec` in English, native `\ctexset` in Chinese). `caption`/`subcaption` uses a bar label separator (`|`) with top-placed table captions; `algorithm`/`algpseudocode` numbers algorithms by chapter with `<algorithm>.<line>` line labels and bilingual `\algref` (`Algorithm` / `算法`). The class also populates PDF `pdftitle`/`pdfauthor` metadata at `\begin{document}` (honoring explicit `\hypersetup` overrides), formats Chinese `cleveref` cross-references (`第...章`, `第 ... 节`, `算法 ...`, Chinese conjunctions `和`/`、`/`至`), and respects `\if@openright` in front-matter environments.

**`story.sty` (v0.5), `story.bst`, and starters.** `manus/stys/story.sty` provides `\todo{...}`, monochrome `pifont` `\cmark`/`\xmark` (three-line-table safe, with graceful fallback), `\parahead`/`\headbf`, bilingual `\chapref`/`\figref`/`\tabref`/`\eqnref`/`\appref`/`\algref`, guarded table macros (`\tablestyle`, `x`/`y`/`z`/`P`/`Y` column types, `Light*` tints), `\graphicspath{{figs/srcs/}}`, and `\providecommand` fallbacks for `degree/profile.tex` metadata macros plus `\thesiscolor`, `\thesislogo`, and `\shorttitle` — alongside package guards so swapping `story.cls` for an institutional class or compiling a `beamer` defense deck never breaks. `manus/stys/story.bst` retains URLs on `@misc` entries lacking `eprint` while rendering deduplicated `eprint` identifiers across `@misc`, `@unpublished`, and `@article`. The English entry point uses `\documentclass[oneside]{stys/story}` and the Chinese starter uses `\documentclass[oneside,zh]{stys/story}` with `% !TeX program = xelatex`; both include commented examples for font-size/`twoside,openright` options and `\thesiscolor`/`\shorttitle`/`\thesislogo`, leave the empty Appendix A `\input` commented out until real supporting material is added (so a fresh starter does not fail Deposit Gate 7), and `manus/main-zh.tex` includes commented examples for switching `fontset=` or enabling `biblatex` + `biber` + `gb7714-2015` with `nobib`.

**Template examples.** Self-documenting bilingual example theses live in [`docs/exmps/main.tex`](docs/exmps/main.tex) (English, `pdflatex`) and [`docs/exmps/main-zh.tex`](docs/exmps/main-zh.tex) (Simplified Chinese with dual abstracts, `xelatex`), sharing one [`docs/exmps/profile.tex`](docs/exmps/profile.tex) and the same modular layout (`fronts/`, `chaps/`, `backs/`, `figs/`, `tabs/`, `bibs/`, resolving `manus/stys/` via `execs/run.sh` and `docs/exmps/.latexmkrc`) to showcase the monograph cover, eyebrow chapter openers, equations, chapter-numbered algorithms, localized vector figures, banded main and open appendix tables, bibliography formatting, and a demonstration `\todo{}` marker. Prebuilt PDFs are checked in for both editions — [English PDF](docs/exmps/story-en.pdf) ([web preview](https://wanghao9610.github.io/STORY/exmps/story-en.pdf)) and [Simplified Chinese PDF](docs/exmps/story-zh.pdf) ([web preview](https://wanghao9610.github.io/STORY/exmps/story-zh.pdf)) — and you can rebuild either locally in default `oneside` or `twoside,openright` layout with `execs/run.sh`:

```bash
# Default oneside layout (English via pdflatex, Simplified Chinese via xelatex)
bash execs/run.sh --main docs/exmps/main.tex --outdir wkdrs/builds/exmps_en
bash execs/run.sh --main docs/exmps/main-zh.tex --outdir wkdrs/builds/exmps_zh

# Double-sided print layout (twoside,openright — without editing main.tex / main-zh.tex)
bash execs/run.sh --main docs/exmps/main.tex --outdir wkdrs/builds/exmps_en_twoside \
  -usepretex='\PassOptionsToClass{twoside,openright}{stys/story}'
bash execs/run.sh --main docs/exmps/main-zh.tex --outdir wkdrs/builds/exmps_zh_twoside \
  -usepretex='\PassOptionsToClass{twoside,openright}{stys/story}'
```

### English and Simplified Chinese

`manus/main.tex` and `manus/main-zh.tex` share `story.cls`, `story.sty`, and one `degree/profile.tex`. Title-page fields use `\storylocalized{English}{中文}`, so each entry point selects the appropriate form without duplicating institutional metadata.

To try the Chinese starter locally:

```dotenv
STORY_MAIN=manus/main-zh.tex
LATEX_ENGINE=
```

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

When `LATEX_ENGINE` is empty, `run.sh` honors the entry point's TeX-program directive and therefore selects XeLaTeX for `main-zh.tex`; an explicit engine may be `pdflatex`, `xelatex`, or `lualatex`. Before making Chinese the canonical thesis language, confirm the institutional rule and set `% dissertation_language: zh` in `degree/profile.tex`. The class localizes the structure; it never translates thesis content or invents degree metadata.

When `degree/requirements.md` requires abstracts in both languages, each abstract names its language: `\begin{storyabstract}[en]` and `\storykeywords[en]{...}` in `fronts/abstract.tex`, `[zh]` in `fronts/abstract-zh.tex`. The argument defaults to the class language and sets the heading, the table-of-contents entry, and the keyword label: `Abstract` and `Keywords:` for `en`, `摘要` and `关键词：` for `zh`. `main-zh.tex` carries a commented `% \input{fronts/abstract}` for an English abstract, which needs nothing more. `main.tex` carries a commented `% \input{fronts/abstract-zh}`; a Chinese abstract there also needs the `cjk` class option and XeLaTeX, so load the class as `\documentclass[oneside,cjk]{stys/story}` and change the first two lines to `% !TeX program = xelatex` and `% !LW recipe = XeLaTeX`. Built under XeLaTeX without `cjk`, Chinese text comes out blank while the build still succeeds, so lint warns when the build log reports missing characters.

### Degree profile and institutional formats

Set exactly one author-confirmed degree mode in `degree/profile.tex`:

```tex
% degree_level: bachelor
% or: degree_level: master
% or: degree_level: doctoral
```

The level is deliberately not an `.env` option: it is a durable institutional fact. Missing stays unknown. An invalid value, and wording in the `\degree` field that conflicts with the selected level (checked 3-way across bachelor's, master's, and doctoral wording), fail lint; the title is not checked, so an approved title may use a subject word such as “Bachelor”, “Master”, or “Doctor”. `% dissertation_language` takes `en` or `zh`: lint warns while it is empty and fails on any other value. STORY applies only the selected level's contribution expectations — covering both academic research theses and engineering/capstone designs at the bachelor's level (`% thesis_type:` accepts common terms such as `monograph`, `publication-based`, `hybrid`, `research-thesis`, or `capstone-design`) — and only those milestones the institution actually requires. Deposit Gates 1–8 and the evidence, citation, and attribution bar remain uniform across all three levels, while `notes/publications.md` accepts a dated confirmed-absence line when no publication is in scope and `degree/committee.md` keeps only the program-required roles (including advisor-only or advisor + reviewer when applicable).

The bundled class is intentionally generic. Official university templates, title-page wording, margins, front-matter order, page limits, deadlines, submission portals, embargo choices, and approval rules must come from official material confirmed by the author. Record the canonical profile in `degree/profile.tex`, the sourced checklist in `degree/requirements.md`, and milestone-specific rules in `miles/<slug>/milestone.yml`. The title page's submission statement, printed above the degree name, is one of those profile fields: set `\submissionstatement{...}` to the official template's exact wording, or to `\submissionstatement{}` when the template prints none, which drops the line. Until then the title page prints the placeholder `Submission Statement` (`提交说明` in Chinese), which lint reports with the other title-page placeholders; lint also warns when a profile has no `\submissionstatement` line at all. Keep an official template you were given, unchanged, under `miles/<slug>/template/`, which `fmt.sh` never reformats; a class the thesis actually builds with belongs in `manus/stys/`. Do not silently rewrite STORY's generic source tree from memory.

### University template branches

The `main` branch provides the generic, university-neutral bilingual template (`story.cls`). In addition, STORY currently maintains **13 pre-adapted university template branches**. Each university branch keeps STORY's workflow skills, agent harnesses, hooks, provenance ledgers, and `execs/` scripts identical to `main`, adapting only the manuscript layer (`manus/`), `degree/profile.tex`, a branch-specific `TEMPLATE.md` guide, and `latexmkrc` where needed. All 13 branches declare `% !TeX program = xelatex` and compile out of the box with `bash execs/run.sh`.

| Branch | University | Upstream template | Packaging | Supported degrees | Notes |
| --- | --- | --- | --- | --- | --- |
| [`fdu`](https://github.com/wanghao9610/STORY/tree/fdu) | Fudan University (复旦大学) | [`fduthesis`](https://github.com/stone-zeng/fduthesis) | TeX Live built-in | Doctoral (default), Master's, Bachelor's | Supports `fduthesis-en` for English theses |
| [`hit`](https://github.com/wanghao9610/STORY/tree/hit) | Harbin Institute of Technology (哈尔滨工业大学) | [`hithesis`](https://github.com/dustincys/hithesis) | TeX Live built-in | Doctoral (default), Master's, Bachelor's | Bachelor's requires copying 2 cover EPS files from TeX Live (see `TEMPLATE.md`) |
| [`hust`](https://github.com/wanghao9610/STORY/tree/hust) | Huazhong University of Science and Technology (华中科技大学) | [`hustthesis`](https://github.com/hust-latex/hustthesis) v2 | TeX Live built-in | Doctoral (default), Master's | Graduate only (upstream v2 has no undergraduate template) |
| [`nju`](https://github.com/wanghao9610/STORY/tree/nju) | Nanjing University (南京大学) | [`njuthesis`](https://github.com/nju-lug/NJUThesis) | TeX Live built-in | Doctoral (default), Master's, Bachelor's, Postdoctoral | Requires `njuthesis` and `njuvisual` in TeX Live |
| [`pku`](https://github.com/wanghao9610/STORY/tree/pku) | Peking University (北京大学) | [`pkuthss`](https://github.com/CasperVector/pkuthss) | TeX Live built-in | Doctoral (default), Master's | Graduate only (upstream `pkuthss` has no undergraduate template) |
| [`sjtu`](https://github.com/wanghao9610/STORY/tree/sjtu) | Shanghai Jiao Tong University (上海交通大学) | [`sjtuthesis`](https://github.com/sjtug/SJTUThesis) (`sjtutex`) | TeX Live built-in | Doctoral (default), Master's, Bachelor's | Requires `sjtutex` in TeX Live; supports Chinese and English |
| [`sysu`](https://github.com/wanghao9610/STORY/tree/sysu) | Sun Yat-sen University (中山大学) | [`sysuthesis`](https://github.com/SYSU-SCC/sysu-thesis) v2.1.1 | Vendored (`manus/stys/sysuthesis/`) | Doctoral (default), Master's, Bachelor's | Supports Chinese and English; GPL-3.0-or-later / LPPL-1.3c+ |
| [`thu`](https://github.com/wanghao9610/STORY/tree/thu) | Tsinghua University (清华大学) | [`thuthesis`](https://github.com/tuna/thuthesis) | TeX Live built-in | Doctoral (default), Master's, Bachelor's, Postdoctoral | Supports Chinese and English |
| [`ucas`](https://github.com/wanghao9610/STORY/tree/ucas) | University of Chinese Academy of Sciences (中国科学院大学) | [`ucasthesis`](https://github.com/mohuangrui/ucasthesis) | Vendored (`manus/stys/ucasthesis/`) | Doctoral (default), Master's, Bachelor's, Postdoctoral | Switch degree via `degree-mode` in `degree/profile.tex` |
| [`ustc`](https://github.com/wanghao9610/STORY/tree/ustc) | University of Science and Technology of China (中国科学技术大学) | [`ustcthesis`](https://github.com/ustctug/ustcthesis) v5.1.1 | Vendored (`manus/stys/ustcthesis/`) | Doctoral (default), Master's, Bachelor's | Supports Chinese, English, and blind review |
| [`whu`](https://github.com/wanghao9610/STORY/tree/whu) | Wuhan University (武汉大学) | [`whu-thesis`](https://github.com/whutug/whu-thesis) v2.4.0 | Vendored (`manus/stys/whuthesis/`) | Doctoral (default), Master's, Bachelor's | Supports academic and professional graduate tracks |
| [`xjtu`](https://github.com/wanghao9610/STORY/tree/xjtu) | Xi'an Jiaotong University (西安交通大学) | [`XJTU-thesis`](https://github.com/obster-y/XJTU-thesis) v1.2.4 | Vendored (`manus/stys/xjtuthesis/`) | Doctoral (default), Master's, Bachelor's* | *Upstream bachelor support is incomplete; confirm active rules in `TEMPLATE.md` |
| [`zju`](https://github.com/wanghao9610/STORY/tree/zju) | Zhejiang University (浙江大学) | [`zjuthesis`](https://github.com/TheNetAdmin/zjuthesis) v10.0.1 | Vendored (`manus/stys/zjuthesis/`) | Doctoral (default), Master's, Bachelor's | Supports Chinese, English, capstone design, and blind review |

**Clone a university branch directly (recommended for a new thesis).** Replace `<branch>` with any branch name from the table above (for example, `thu`, `pku`, `sjtu`, or `zju`), then detach the copy into your own thesis repository:

```bash
git clone -b <branch> --single-branch https://github.com/wanghao9610/STORY
cd STORY
rm -rf .git
rm -rf .github        # Upstream maintainer CI; remove unless maintaining a STORY fork.
cd ..
mv STORY YOUR_THESIS_NAME
cd YOUR_THESIS_NAME
git init
git add .
git commit -m "First commit."
```

On GitHub, you can also browse any branch directly from the branch selector dropdown, or click **Use this template** with **Include all branches** checked and then switch to your university branch locally with `git switch <branch>`.

**Switch branches in an existing STORY clone (before detaching `.git`).** If you already cloned STORY on `main` and want to switch to a university branch — or switch between universities — use:

```bash
# Switch to a university branch when all remote branches are already fetched
git switch <branch>            # e.g. git switch thu  (or: git checkout thu)

# If the branch is not yet fetched locally (e.g. after --single-branch)
git fetch origin <branch>:<branch>
git switch <branch>

# Switch back to the generic university-neutral template
git switch main
```

**After switching: configure, build, and keep workflow up to date.**

- **Read `TEMPLATE.md` on the branch:** Every university branch ships a root `TEMPLATE.md` documenting degree-level switches (all 13 default to doctoral; keep `% degree_level:` in `degree/profile.tex` synchronized), language/blind-review/font/bibliography options, university-specific `\storyunivsetup{...}` fields, and TeX Live prerequisites. The 7 TeX Live built-in branches require their class package installed (`scheme-full` or `tlmgr install <package>`); the 6 vendored branches bundle the upstream template under `manus/stys/`.
- **Build and lint:** Run `bash execs/run.sh` and `bash execs/scpts/lint.sh` as usual; XeLaTeX is selected automatically from `% !TeX program = xelatex` in `manus/main.tex`.
- **Receive future STORY workflow updates safely:** Even after starting a thesis from a university branch, running `bash execs/update.sh` pulls workflow, skill, hook, and script updates from `main` without ever overwriting `manus/`, `degree/`, or `TEMPLATE.md`. (By contrast, `execs/update.sh --adopt` installs the workflow skeleton into an *already existing* thesis repository while preserving its existing LaTeX template; to start fresh with one of the university templates above, clone or switch to that university branch.)
- **Verify active institutional rules:** Upstream community LaTeX templates may lag behind recent university formatting revisions. Confirm every active requirement from official university documents in `degree/requirements.md` before deposit.

## Quick start

### 1. Create the thesis repository

Use this repository as a GitHub template, or clone it and detach the copy—one degree thesis, one repository:

```bash
git clone https://github.com/wanghao9610/STORY
cd STORY
rm -rf .git
rm -rf .github        # Upstream maintainer CI; it checks STORY's generated harness mirrors.
cd ..
mv STORY YOUR_THESIS_NAME
cd YOUR_THESIS_NAME
git init
git add .
git commit -m "First commit."
```

To start from one of the 13 pre-adapted university templates instead of the generic `main` branch, pass `-b <branch>` to `git clone` (for example, `git clone -b thu --single-branch https://github.com/wanghao9610/STORY`) or check **Include all branches** when using **Use this template**; see [University template branches](#university-template-branches) for the full list and branch-switching commands.

If you use GitHub's **Use this template** action, the new repository already has its own Git history; remove `.github/` unless you intend to maintain a fork of STORY itself. The upstream workflow checks STORY's shared skill source, six generated skill trees, harness integrations, and documentation, not the contents of an individual thesis.

### 1b. Or adopt a thesis repository that already exists

If a draft is already underway—an Overleaf export, a working LaTeX tree, years of chapters, or results already in the text—install the STORY skeleton into that repository instead of moving it into a fresh clone. Run at the existing repository root:

```bash
curl -fsSL https://raw.githubusercontent.com/wanghao9610/STORY/main/execs/update.sh -o /tmp/story-update.sh
bash /tmp/story-update.sh --adopt
```

Adoption never overwrites an existing path: it copies only absent files and reports what it keeps. Add `--harnesses claude`—or a comma-separated set of `agy` (Antigravity), `claude`, `codex`, `cursor`, `devin`, `dsh`, `kimi`, `pi`, and `qwen`—to install only the agent trees you use. Then invoke `story-proj-adopt`; it inventories the draft, asks you to confirm the degree level before mapping level-specific material, has you commit first and records that commit, asks before the file map or entry point changes, copies the original sources rather than moving them, records existing unsourced statements as audit work, and verifies the resulting build. It does not fill `degree/requirements.md` or the rest of the profile: you do. A draft built on an institutional class keeps that class in `manus/stys/`; lint checks the `zh` class option against `% dissertation_language` only when the entry point loads STORY's class, and for any other class it logs that the language option is not checked, without a warning.

### 2. Configure the local runtime and degree profile

Copy the local configuration:

```bash
cp .env.example .env
```

```dotenv
# Optional default evidence repository; --source imports additional repositories.
RESEARCH_HOME=

# Default thesis entry point, relative to the repository root.
STORY_MAIN=manus/main.tex

# pdflatex | xelatex | lualatex; empty honors the entry point, then uses pdflatex.
LATEX_ENGINE=

# Upstream template and harness trees maintained by execs/update.sh.
STORY_REPOSITORY=https://github.com/wanghao9610/STORY.git
STORY_HARNESSES=all

# Workflow interaction and Markdown/reply language.
INVOLVE=medium
STORY_LANG=

# Optional headless Chrome binary and custom figure font folder (.ttf/.otf).
CHROME=
FIG_FONTS_DIR=
```

`.env` is ignored by Git:

- **`CHROME` and `FIG_FONTS_DIR`:** Optional overrides for `story-figs-designer`'s `fig_render.pl` (`CHROME` overrides Chrome/Chromium auto-detection for HTML/SVG vector PDF rendering and contact sheets; `FIG_FONTS_DIR` supplies custom `.ttf`/`.otf` fonts injected via pure-Perl `@font-face` without placing a `fonts/` directory inside `manus/figs/srcs/`).

- **`STORY_MAIN` and `LATEX_ENGINE`:** `STORY_MAIN` selects the default entry point for build and lint (`--main` overrides it for one command). Leaving `LATEX_ENGINE` empty honors the entry point's `% !TeX program` line (and when `--main` selects a non-default entry such as a defense deck, that file's `% !TeX program` takes precedence over `.env` `LATEX_ENGINE`; `--engine` overrides both).
- **`INVOLVE=low|medium|high`:** Controls how much unresolved judgment a skill asks about within authorization you already gave (`low` takes the recommended safe option and states it; `medium` asks as documented; `high` asks each consequential choice individually). Existing approval stays valid for its scope, and status, audit, or review requests never start a writing skill afterward. No level skips a confirmation point ([conventions §7](docs/mds/story-workflow/writing-workflow-conventions.md#7-interaction-language-and-provenance)) or an `AGENTS.md` §1 ask-first choice (thesis-wide argument, chapter boundaries, attribution, publication reuse, or a degree requirement).
- **Per-run `involve=<level>` and hooks:** An `involve=<level>` token overrides `.env` for that run; in Claude Code, Antigravity, Codex, and Qwen Code, permission hooks also read the latest typed `/story*`, `/swarm`, or `/teamwork` token (including single-wrapper forms like `/swarm /story-auto ...`) from the session transcript, while Devin records it via `UserPromptSubmit` (`story_involve_record.sh`), resetting to `.env` when a later command omits `involve=`. At `low`, hooks auto-allow safe in-project edits (and, in Claude Code and Devin, safe shell commands), while writes into `mates/`, `degree/`, `miles/*/feedback/`, `.env`, `.git/`, root dot-directories, or outside the repo root keep the prompt at every level ([Hooks and permissions](#hooks-and-permissions)).
- **`STORY_LANG=en|zh`:** Controls replies and newly written Markdown unless overridden in dialogue; empty follows the language of your own prose, and existing files are never silently translated. Committee- and institution-facing text follows the milestone or `degree/requirements.md` language, else the manuscript language.

Next, populate `degree/profile.tex`, `degree/requirements.md`, and `degree/committee.md` only from official, author-confirmed records (both `% degree_level:` and `% dissertation_language:` ship empty until confirmed). You can edit them directly or state the confirmed facts and their sources in conversation so `/story` or an upstream skill records them after you confirm the exact edits. Unknown values stay empty; never infer a degree level from a title or degree name.

### 3. Path A: import existing research

Import each source under a stable slug:

```bash
bash execs/scpts/import.sh --source ../my-star-project --slug project-a
bash execs/scpts/import.sh --source ../my-stage-paper --slug paper-a
bash execs/scpts/import.sh --source ../earlier-story --slug prior-thesis
```

`import.sh` recognizes STAR, STAGE, STORY, and structured generic repositories; it copies writing-relevant artifacts (including data/tables/figures/digests) atomically under `mates/<slug>/`, records source type, source path (stored portably as `$RESEARCH_HOME/<rel>` when under `RESEARCH_HOME`), source commit, SHA-256 fingerprint, import date, and coverage in `mates/MANIFEST.md`, and prints a per-file `added` / `updated` / `unchanged` refresh summary while preserving any curated `covers:` or author-confirmed `pinned: <commit>` lines. If `--source` is omitted, it uses `RESEARCH_HOME`. Inspect drift, verify integrity, register manual artifacts, or trace claim impact:

```bash
bash execs/scpts/import.sh --diff --source ../my-star-project --slug project-a
bash execs/scpts/import.sh --check
bash execs/scpts/import.sh --impact mates/project-a/wkdrs/results/results.md
```

- `--diff` reports `stale` (source changed), `new upstream` (not yet snapshotted), and `removed upstream` (source gone), exiting `2` on `stale` or `new upstream`, `0` otherwise, and `1` on error.
- `--check` verifies every SHA-256 in `mates/MANIFEST.md` (`ok`/`tampered`/`missing`/`unregistered`), separates local tampering from upstream staleness, and reports author-confirmed `- pinned: <commit>` records as `pinned (upstream diverged)` when upstream advances.
- `--register --path <file>...` atomically registers manual artifacts into `mates/manual/` and `mates/MANIFEST.md`, `--impact <mates-path>...` lists every `notes/claims.md` row and `manus/` `% src:` anchor referencing those files, and `--force` explicitly refreshes a locally modified snapshot when intended.
- Imported evidence flows one way: correct an error upstream and re-import it, never edit a snapshot in place.

### 4. Path B: register standalone evidence

If the thesis has no STAR or STAGE source repository, keep supplied results, reports, tables, or other research artifacts at their source path and invoke `story-evid-curator register path=<file>`; one run can register a batch. The curator records their origin, owner, date, and coverage before copying them into `mates/manual/` and fingerprinting them in `mates/MANIFEST.md`. A file without a manifest entry is not evidence. A corrected artifact becomes a new registered record; it is never silently edited in place.

Both paths can be mixed. Multiple research projects, published papers, collaboration records, and manual evidence drops may feed the same thesis as long as each source is namespaced and its authorship boundary remains explicit.

### 5. Build and lint

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
bash execs/scpts/fmt.sh --check
```

- **`execs/run.sh`** invokes `latexmk` out of tree under `wkdrs/builds/` (or a git-ignored `.build/` beside an entry point outside `manus/`, such as a defense deck), adds recursive `TEXINPUTS`/`BSTINPUTS` for `stys//`, supports `--main`, `--outdir`, and `--engine`, and prints the PDF path and page count when `pdfinfo` is available.
- **`execs/scpts/lint.sh`** builds by default (`--no-build` reuses the last build; `--outdir` overrides the build dir; `--deposit` runs the full deterministic Deposit Gate preflight). Every run ends with a `Result:` line:
  - **Hard failures:** failed build, undefined or multiply-defined labels/citations, BibTeX/Biber errors, visible `\todo` markers (read as TeX reads lines, skipping verbatim environments and unwired `retired` chapters), unreadable/UTF-16/UTF-32 `.tex` files or broken symlinks under `manus/`, unreadable `degree/profile.tex`, invalid or conflicting degree metadata, invalid `milestone.yml` or ledger status tokens, tampered/missing/unregistered `mates/` entries, and exceeding a confirmed `max_pages` limit (from the active non-supervision `milestone.yml`, else `degree/profile.tex`).
  - **Warnings:** title-page placeholders, unset or mismatched `dissertation_language` under STORY's class, unset `degree_level`, unresolved rows in `degree/requirements.md`, unwired or misordered chapter `\input`s, file names off §5, stale PDF (active input newer than PDF), overfull boxes, missing characters, formatting drift (English), and advisory prose-pattern clusters (checked in UTF-8 even under `LC_ALL=C`; never proof of AI authorship).
- **Normal warnings on a fresh clone (Day 1):** On a brand-new clone, `bash execs/scpts/lint.sh` exits `0` (`Result: pass with ... warning(s)`). Four warnings are expected until you confirm institutional facts: unset `degree_level`, unset `dissertation_language`, starter title-page placeholders in `degree/profile.tex`, and 18 unresolved rows in `degree/requirements.md`. During drafting, red lint from `\todo{...}` markers is also expected and blocks only deposit, not drafting.
- **`execs/scpts/fmt.sh`** uses `.latexindent.yaml` to keep English prose at one sentence per line without changing typeset text: it preserves `verbatim`/`Verbatim`/`lstlisting`/`minted`/`alltt` blocks byte for byte, protects hand-split CJK paragraphs, skips `manus/stys/`, `manus/figs/srcs/`, and `miles/*/template/`, and refuses any rewrite that changes typeset text (exit `2`, leaving the file untouched). Use `fmt.sh --check-equiv <orig> <new>` to verify comment/anchor-only edits (such as `story-chap-drafter trace`), and break Chinese prose one sentence per line by hand.

### 6. Start the thesis workflow

The repository structure and scripts work without an AI harness. When using the workflow skills, start from the state that describes the thesis:

| Current state | Start with |
| --- | --- |
| Existing draft or Overleaf export | `story-proj-adopt` |
| Fresh repository with source research ready | `story-evid-curator` |
| Evidence registered, thesis argument still unclear | `story-syns-coach` |
| Argument and contributions confirmed, chapters not planned | `story-outl-planner` |
| Unsure what is initialized or blocked | `story-flow-status` |

The exact command prefix depends on the harness: `$story-*` in Codex, `/story-*` in Antigravity, Claude Code, Cursor, Devin, Pi, and Qwen Code, and `/skill:story-*` in DSH and Kimi Code. The generic `$story` or `/story` router accepts a plain-language request and selects one workflow; the six thesis-wide or milestone skills marked † are never started by the generic router on its own (it asks for explicit confirmation, gives the exact command, and waits). Typing `/story-auto <goal>` (`$story-auto` in Codex) is the explicit goal-run grant authorizing a multi-step run to start all sixteen skills needed for the stated goal — including the six † skills — while keeping every confirmation point, `AGENTS.md` §1 ask-first choice, and safety boundary intact.

## Writing workflow

The sixteen skills form a pipeline, not a rigid sequence. Use the smallest skill that owns the artifact in question. Every skill first loads the shared workflow conventions.
After every skill finishes, its report closes with exactly one `Next action:` handoff: the owning skill and concrete target or command for the earliest remaining gate in the pipeline order of [§8 of the conventions (Completion handoff)](docs/mds/story-workflow/writing-workflow-conventions.md#completion-handoff), an author action when only the author can clear it, or `Next action: none — the requested workflow is complete.` The handoff recommends what to do next; it does not silently start another skill.

<div align="center">
  <img src="docs/srcs/story-writing-workflow.png" alt="STORY thesis workflow: fifteen skills in the order they run in plus one that reads across them, what each one writes, and how the drafting loop and the correction loop close" width="100%">
</div>

| Skill | Use it when | Primary output |
| --- | --- | --- |
| `story-proj-adopt` † | An existing thesis or Overleaf export must enter STORY safely | `notes/adopt.md`, copied and mapped sources, unsourced-claim backlog |
| `story-evid-curator` | Evidence must be imported, registered, refreshed, or integrity-checked | `mates/`, `mates/MANIFEST.md` |
| `story-syns-coach` † | The thesis problem, central argument, questions, research arc, or contributions need confirmation | `notes/story.md`, `contributions.md`, `publications.md`, `claims.md` |
| `story-outl-planner` † | The confirmed thesis story must become a chapter architecture | `notes/outline.md` with chapter briefs, `notation.md`, scaffolds for chapters that have no file |
| `story-chap-drafter` | One chapter, or one front- or back-matter file, needs evidence-bound drafting or revision in the author's scholarly voice; `trace` adds missing source anchors without redrafting | One `manus/chaps/`, `manus/fronts/`, or `manus/backs/` file and synchronized ledgers |
| `story-tabs-builder` | One result, comparison, mapping, or synthesis table is needed | One `manus/tabs/<owner>_<slug>.tex` file (`references/table-design.md`, `degree/requirements.md` precedence, `% src:` per quantitative row, optional `fig_render.pl table` preview) |
| `story-figs-designer` | A visual system (`plan`) or traceable figure (`explore`/`refine`/`proof`/`harmonize`) is needed | `manus/figs/<owner>_<slug>.tex`, editable sources (`.html`/`.py`/TikZ/…) + `.map.md` under `figs/srcs/`, `notes/style.md` `## Visual`, `fig_render.pl`/`fig_check.pl`/`audit_figs.pl` |
| `story-refs-curator` | A source must be added, verified, read, deduplicated, or positioned | Bibliography entries and `notes/refs/` reading notes |
| `story-copy-editor` | Authorial voice, formulaic prose, terminology, transitions, repetition, or notation need polishing in one chapter, one front- or back-matter file, or the whole thesis (`full`) | Manuscript edits, report, advisory `tasks/prose.md`, or `notes/style.md` |
| `story-clms-auditor` | Numbers, comparisons, and degree-contribution claims need traceability checks, or a number looks wrong | Claim and contribution statuses, a regenerable report, lines in `tasks/audits.md` |
| `story-cite-auditor` | Citation keys, literature assertions, and bibliography hygiene need checking | Citation report and lines in `tasks/audits.md` |
| `story-exam-reviewer` | A degree-appropriate mock examiner or committee review is needed | `miles/<slug>/simulations/SIM_EXAM_<date>.md`, or `wkdrs/reports/SIM_EXAM_<date>.md` when no milestone is named or active |
| `story-revs-resolver` † | Supervisor, committee, examiner, defense, correction, or deposit feedback, or an official outcome, arrived | Point ledger, responses, promises in `tasks/<slug>_promises.md`, an outcome's RECORD |
| `story-defn-builder` † | An applicable pre-defense or defense narrative and deck are needed | Defense plan and editable deck sources under `miles/<slug>/materials/` |
| `story-depo-packer` † | A named deposit milestone is ready for preflight and freeze | Gate report, deposit bundle, a RECORD with checksums and the source commit, optional local freeze tag |
| `story-flow-status` | The next action is unclear | Read-only status report and exactly one next action |

The slugs abbreviate: `proj` project, `evid` evidence, `syns` synthesis, `outl` outline, `chap` chapter, `tabs` tables, `figs` figures, `refs` references, `clms` claims, `cite` citations, `exam` examination, `revs` reviews, `defn` defense, `depo` deposit, `flow` workflow.

The six skills marked † control thesis-wide argument, chapter boundaries, institutional milestones, or finalization. The generic `/story` router never starts one on its own: it asks for explicit confirmation, gives the exact command, and waits. Typing `/story-auto <goal>` is the author's explicit grant authorizing a goal run to start any of the sixteen skills needed for that goal — including these six, each dispatched via a subagent with a decisions-record entry and per-target Q&A ledger — while every confirmation point and `AGENTS.md` §1 ask-first choice still asks and waits. This boundary keeps an agent from silently changing the thesis's central claim, structure, response position, defense, or deposit state.

Chapter drafting, copy-editing, mock examination, and lint share the [human-writing contract](docs/mds/story-workflow/writing-workflow-conventions.md#human-writing-contract) in §5 of the workflow conventions. It adapts Humanizer patterns to academic prose while preserving evidence, qualifications, terminology, and author-confirmed voice; it does not classify authorship from isolated words or punctuation.

## The path from research to deposit

The common path is:

1. **Establish the instance** — clone STORY or run `update.sh --adopt`; confirm `degree/profile.tex` from official records.
2. **Curate evidence** — import each STAR, STAGE, STORY, or generic repository and register manual artifacts; every evidence file receives a fingerprint.
3. **Shape the thesis** — `story-syns-coach` turns the research history into one degree-level problem, central argument, research arc, questions, contributions, publication/reuse map, and proposed claims.
4. **Plan the chapters** — once the author finalizes the story, `story-outl-planner` maps every chapter, drafted ones included, to its purpose, questions, contributions, claims, evidence, visuals, dependencies, and exit condition.
5. **Build the literature base** — `story-refs-curator` verifies bibliographic identity, reads claim-bearing sources, and creates checkable notes under `notes/refs/`.
6. **Draft one chapter at a time** — `story-chap-drafter` writes from the confirmed brief and evidence; `story-tabs-builder` (with `references/table-design.md` and `degree/requirements.md` precedence) and `story-figs-designer` (with `plan` → `notes/style.md` `## Visual`, portable HTML/SVG or Matplotlib `plot-kit.md`, optional `explore`/`refine`/`proof`/`harmonize` studio in `wkdrs/figs_studio/`, and `fig_check.pl` PDF/font/overlap/`strays` gating) create traceable visuals. Claim, notation, and outline records change in the same edit.
7. **Polish without moving the facts** — `story-copy-editor` removes clustered formulaic prose and harmonizes terminology, authorial voice, transitions, and cross-chapter synthesis while proving protected-content conservation with `check_conservation.pl` and measuring EN/ZH style dials and `Never`/notation compliance via `style_metrics.pl`.
8. **Audit** — `story-clms-auditor` traces numbers and contribution claims; `story-cite-auditor` checks citation keys, bib hygiene, and literature assertions (`cite_check.pl scan` + `.agents/scripts/refs.sh --scan`). Failures become open lines in `tasks/audits.md` (ticked only by their owning auditor on a passing rerun), and whole-thesis audit freshness binds deterministically to `inputs_sha256` snapshots (`audit_inputs.pl` / `cite_check.pl` over `wkdrs/reports/{CLAIMS,CITES}_*.md`).
9. **Examine and revise** — `story-exam-reviewer` simulates the applicable degree-level examination; received feedback remains immutable under `feedback/`; `story-revs-resolver` maintains the working point ledger `response/ledger.md` (`R001`+) and formal `response/reply_<date>.md`, records an official outcome, and asks before opening a correction milestone.
10. **Prepare the defense** — when the confirmed program requires it, `story-defn-builder` creates the narrative, question bank, and editable deck from verified claims and confirmed timing and format rules, verifying redrawn presentation figures with `fig_check.pl --floor 14 --sources` and visual pacing with `fig_render.pl pages`.
11. **Pack and freeze the deposit** — `story-depo-packer` preflights every deterministic gate with `bash execs/scpts/lint.sh --deposit` (including Gate 5 `inputs_sha256` checks via `audit_inputs.pl` and `cite_check.pl` and Gate 1 embedded/zero-Type 3 `pdffonts` checks) plus upgraded `audit_figs.pl` (hard figure PDF/font/overlap/`strays` gate), optional `fig_render.pl pages` spot-checks, and the qualitative checks of [§6 of the conventions (Deposit gates)](docs/mds/story-workflow/writing-workflow-conventions.md#deposit-gates), before producing the local bundle and a checksummed RECORD. It never commits, uploads, or submits on the author's behalf, and tags the recorded commit only when you confirm.

`story-flow-status` can be run at any point. Its collector (`scan.sh`, compact by default with `--verbose` for raw dumps) reports the degree profile, evidence integrity (`ok`, `tampered`, `missing`, `unregistered`), ledger status counts, citation/reading-note coverage, whole-thesis claims and citations `inputs_sha256` freshness (`audit_inputs.pl` and `cite_check.pl`), committee confirmation, active milestone and `response/ledger.md` dispositions, blocking vs advisory tasks, visible `\todo` count, build freshness, and full `lint.sh --no-build` diagnostics, then recommends exactly one next action.

## Evidence, attribution, and the claim ledger

Three ledgers keep the thesis defensible:

**A. Evidence flows one way.** A file becomes evidence only when `mates/MANIFEST.md` records a matching fingerprint and provenance:

```markdown
## project-a/wkdrs/results/results.md
- source-type: star
- source: /path/to/project-a/wkdrs/results/results.md
- source-commit: 3f2a91c
- sha256: 8a31...
- imported: 2026-08-23
- covers: imported thesis evidence
```

Every quantitative or comparative sentence in `manus/` then has either a nearby source anchor or a claim-ledger evidence link:

```tex
% src: mates/project-a/wkdrs/results/results.md#main-comparison
The proposed method improves the confirmed metric by ... .
```

If support is missing, write `\todo{...}`. Remembered, interpolated, or plausible-looking values are not a third option.

**B. The claim ledger is the hub.** `notes/claims.md` uses `ID | Claim | Contribution | Stated in | Evidence | Status | Notes`. Claim IDs are stable (`C001`, `C002`, …); their lifecycle is `proposed` → `drafted` → `verified`, with `unsourced`, `weakened`, and `retired` preserving failures and decisions instead of erasing history. The synthesis proposes claims, chapters state them, audits verify them, and reviews attack the same rows.

**C. Attribution is separate from evidence.** `notes/contributions.md` maps degree contributions (`D001`, `D002`, …) to research questions, claims, evidence, publications, chapters, and attribution. `notes/publications.md` separately records complete authorship, the candidate's contribution, reused material, overlap, and permission or policy status. A publication is not automatically a degree contribution, and fingerprinted evidence never licenses STORY to imply sole authorship of collaborative work.

Assertions about cited work follow the same boundary: metadata verification proves which paper it is; content verification means the source itself was read and `notes/refs/` supports the assertion. Public availability never implies reuse permission.

## Degree milestones

Each applicable proposal, review, midterm review, annual review, pre-defense, external examination, defense, correction round, deposit, or institution-specific event gets one `miles/<slug>/` directory. STORY never creates a milestone merely because another institution or degree level uses it.

```text
miles/<slug>/
├── milestone.yml          # Confirmed kind, status, due date, source, and limits
├── feedback/              # Received comments, preserved unchanged
├── simulations/           # Generated mock reviews (story-exam-reviewer)
├── response/              # Working point ledger (ledger.md, R001+) & formal reply_<date>.md
├── materials/             # Applicable proposal, examination, or defense artifacts
├── template/              # Official template as supplied, never reformatted
└── RECORD_<date>.md        # Frozen outcome; required before status: completed
```

`milestone.yml` accepts `proposal`, `review`, `midterm-review`, `annual-review`, `pre-defense`, `external-examination`, `defense`, `correction`, `deposit`, `supervision`, or `other`, with status `planned`, `active`, `blocked`, `completed`, or `cancelled`. `supervision` is the standing `miles/supervision/` record for informal supervisor or coauthor feedback: it is never the active milestone, needs no RECORD, and gates only its own promises. Dates, page limits, official names, and requirements sources remain empty until confirmed.

Received feedback is never edited in place. A response records each point as `accepted`, `completed`, `planned`, `disagreed`, or `needs-author`, and promised changes also become checkboxes under `tasks/`. A deposit is ready only when `story-depo-packer` reports every gate of [§6 of the conventions (Deposit gates)](docs/mds/story-workflow/writing-workflow-conventions.md#deposit-gates) as passing.

## Agent harnesses

The harness trees share one source of truth. Neutral skills live under `.agents/skills/`; the shared request roster lives under `.agents/commands/story.md` and the goal-run procedure beside it in `story-auto.md`; each harness owns only the frontmatter, prompts, hooks, settings, and command adapters its runtime requires.

| Harness | Skill entry | Project setup |
| --- | --- | --- |
| Antigravity | `/story-*` from `.agents/skills/`; generic `/story` and `/story-auto` wrapper skills (`AGENTS.md` §7 enforces the 6 `†` skills) | `.agents/hooks.json` and `.agents/skills.json` load automatically |
| Codex | `$story-*`; generic `$story` and `$story-auto` plugin | Approve `.codex/hooks.json` with `/hooks`; install the plugin below |
| Claude Code | `/story-*`; generic `/story` and `/story-auto` | `.claude/settings.json` loads automatically |
| Cursor | `/story-*`; generic `/story` and `/story-auto` | `.cursor/hooks.json` and rules load automatically |
| Devin | `/story-*` from `.agents/skills/`; generic `/story` and `/story-auto` wrapper skills | `.devin/hooks.v1.json`, `.devin/config.json` and rules load automatically |
| DeepSeek Harness | `/skill:story-*`; generic `/story` and `/story-auto` | Install `.dsh/commands/story`; run `bash .dsh/hooks/install.sh` once per machine |
| Kimi Code | `/skill:story-*`; generic `/story` and `/story-auto` | Install `.kimi-code/plugins/story`; run `bash .kimi-code/hooks/install.sh` once per machine |
| Pi | `/story-*` prompts; generic `/story` and `/story-auto` | Trust the project so `.pi/extensions/` can load |
| Qwen Code | `/story-*`; generic `/story` and `/story-auto` | `.qwen/settings.json` loads automatically |

Install the repository-local Codex router once from the repository root, then start a new session:

```bash
codex plugin marketplace add .
codex plugin add story@story
```

For Kimi Code, run in its prompt from the repository root; `/new` may replace `/reload`:

```text
/plugins install ./.kimi-code/plugins/story
/reload
```

For DSH, install the command bundle into each profile and restart that profile:

```bash
dsh plugin --profile YOUR_PROFILE add ./.dsh/commands/story
dsh --profile YOUR_PROFILE --dump-config
```

Use `$story` or `/story` with no request for thesis status, or pass a plain-language request such as `audit the claims in chapter 3`. All wrappers route from the same roster.

Use `/story-auto <goal>` (`$story-auto` in Codex; `/skill:story-auto` is Kimi Code's explicit spelling) when you want the agent to keep going toward a goal, such as `/story-auto chapter 3 drafted and audited involve=low`. Typing it is your explicit grant authorizing the run to start `story-flow-status` and whichever of all sixteen skills the goal needs — including the six explicit-only (`†`) skills, each announced on one line, dispatched via one subagent reading that skill's harness-owned `SKILL.md` in full with the resolved `involve=` token, logged as `what matched -> what ran -> what it wrote` in the decisions record, and tracked with a per-target Q&A ledger across multi-turn dialogue restarts — until the goal's check passes, while enforcing four guards: an upfront `git status --porcelain` dirty-ledger snapshot (refusing to overwrite pre-existing uncommitted shared ledgers or targets), a read-only/audit/review goal guard (never starting a writing successor for a read-only, audit, or review goal), `inputs_sha256` / `MANIFEST.md` freshness skips, and sibling-float batching before `story-chap-drafter` plus a 2-start repeat cap per `(skill, target, mode, trigger)`. It stops and hands back the author action at any gate only you can clear (or any out-of-grant action). Confirmation points and the ask-first choices of `AGENTS.md` §1 still come to you at every involve level (stopping and reporting verbatim in headless runs). Each started write skill keeps its own explicit-path commit step (never touching pre-existing dirty files); `story-auto` itself never commits, pushes, uploads, submits, tags, imports or refreshes evidence into `mates/`, invents institutional/degree facts (`degree/`, `milestone.yml`), writes or edits received feedback under `miles/*/feedback/`, declares a deposit ready outside `story-depo-packer` passing `lint.sh --deposit`, or waits for green lint. Its level is the `involve=` token you type, else `INVOLVE` in `.env`. The rule is [§8 of the workflow conventions (Goal runs)](docs/mds/story-workflow/writing-workflow-conventions.md#goal-runs); every harness reads the same procedure, `.agents/commands/story-auto.md`. Codex and Kimi Code copy the plugin when it is installed, so an existing install picks up `/story-auto`, and any later change to the plugin, only once you install it again. In Codex, run `codex plugin remove story@story`, then `codex plugin add story@story`, and start a new session; in Kimi Code, repeat the plugin install above.

STORY also integrates passively with native multi-agent modes — Antigravity `/swarm`, `/teamwork`, and on-demand inline `run_workflow`, Claude Code Agent Teams, Codex multi-agent, Kimi Code `AgentSwarm`, Pi `story_subagent` (`tasks[]`/`chain[]`), and single-layer subagents in Cursor, Devin, DSH, and Qwen Code — with no third slash command. Eight parallel-friendly skills (`story-chap-drafter`, `story-tabs-builder`, `story-figs-designer`, `story-refs-curator`, `story-copy-editor`, `story-clms-auditor`, `story-cite-auditor`, `story-exam-reviewer`) and `/story-auto` can fan out over disjoint chapters, floats, literature batches, or read-only audit scopes while leaving internal team topology free and holding five hard boundaries ([conventions §8](docs/mds/story-workflow/writing-workflow-conventions.md#delegation-and-collaborative-multi-agent-sessions) and [§11](docs/mds/story-workflow/writing-workflow-conventions.md#multi-agent-adapters)): skills act as outcome contracts, disjoint files in the main checkout are the default (any isolated workspace is landed and verified via `run.sh` + `lint.sh` before cleanup), shared ledgers (`notes/*`, active entry point, `reference.bib`, `degree/`, `milestone.yml`, `tasks/*`, `.story/memory/`) and Git commits stay single-writer under the coordinator with `mates/` read-only and `miles/*/feedback/` immutable, audits and mock examinations stay blind to drafting chatter, and multi-agent mode never escalates authority over `†` skills, confirmation points, or Deposit Gates 1–8. On Antigravity (`agy 1.6.2+`), `invoke_subagent` keeps `Model: "inherit"` as its strict default and honors explicit author requests for an enabled Gemini model from the active `Model` enum (falling back strictly to `inherit` if unlisted, with each child resolving its own slug `model_id` via `SessionStart` `--resolve`); `run_workflow` stays on the four built-in tiers (`inherit`, `flash_lite`, `flash`, `pro`), while `/swarm` supports worker model pinning via `swarm(action="models", all=true)`.

Claude Code runs `story-flow-status` with `model: sonnet`, `effort: medium`, `context: fork`, and `background: false`: its generated `.claude/skills/story-flow-status/SKILL.md` carries those fields because a read-only status scan needs less reasoning depth than drafting. No other skill, and no other harness, carries a model or effort setting; which model runs a skill, and how deeply it reasons, is your harness's choice.

Maintainers of STORY itself edit neutral content under `.agents/skills/` and `.agents/commands/`, then run `bash .github/scripts/port.sh --write`; thesis instances normally receive those files through `execs/update.sh` instead.

### Hooks and permissions

All nine harnesses share the canonical eight-script Bash 3.2 / POSIX awk core under `.agents/scripts/` (`json.awk`, `json.sh`, `shell_heredoc.sh`, `commit_guard.sh`, `bash_gate.sh`, `involve.sh`, `memory.sh`, `model_id.sh` — zero `jq` and zero Python) through thin per-harness adapters:

- **Session start and subagent hooks (all 9 harnesses):** One states the model id for memory provenance ([conventions §7](docs/mds/story-workflow/writing-workflow-conventions.md#7-interaction-language-and-provenance); per-harness adapters in [§11](docs/mds/story-workflow/writing-workflow-conventions.md#11-harness-adapters)), and the other injects the [project memory](#project-memory) index built from `.story/memory/` frontmatter (tolerating CRLF). Claude Code also fires both on `SubagentStart`, and Pi additionally bundles `.pi/extensions/story-permission-gate.ts`, `.pi/extensions/story-questionnaire.ts`, `.pi/extensions/story-subagent/`, and three named agents under `.pi/agents/` (`story-auditor`, `story-collector`, `story-implementer`). Neither Pi's core nor STORY ships a plan mode: install Pi's own `examples/extensions/plan-mode` or a similar extension if you want one.
- **`story_commit_guard.sh` (all 9 harnesses, every involve level):** Unwraps wrapper commands and their option arguments (`env`, `xargs`, `timeout`, `nice`, `sudo`, etc., including quoted assignments) and declines blanket or forced staging (`:/.`, `:/*`, `./*`), history rewrites, forced branch operations (`branch -D`/`-f`/`-M`/`-C`), blanket discards of uncommitted work, forced pushes (`+refspec`), deleting a remote branch or tag (`push -d`, `--delete`, `--prune`, or `:dst`), moving or deleting a tag (`update-ref` on `refs/tags/` or `--stdin`), and commits whose staged files or `git commit -m ... <path>` arguments exceed 10 MB (checked in O(1) via `git cat-file --batch-check`). Runs on `PreToolUse` in Antigravity, Claude Code, Codex, Devin, DSH, Kimi Code, and Qwen Code, `beforeShellExecution` in Cursor, and `tool_call` in Pi (fail-closed on timeout/error, passing `ctx.cwd`).
- **`story_involve_gate.sh` (Antigravity, Claude Code, Codex, Devin, Qwen Code):** At `INVOLVE=low`, auto-allows safe edits inside the repository (normalizing both logical and symlink-resolved physical roots; covering Antigravity CLI and IDE file tools) while keeping the prompt for `mates/`, `degree/`, `miles/*/feedback/`, root dotfiles/dot-directories, and paths climbing out through `..`. Claude Code, Antigravity, Codex, and Qwen Code read the latest typed `/story*`, `/swarm`, or `/teamwork` `involve=` token (including single-wrapper forms like `/swarm /story-auto ...`) from the session transcript (cached reverse-chunk scan), falling back to `.env`; Devin records the latest typed token via `UserPromptSubmit` (`story_involve_record.sh`), falling back to `.env`. In Claude Code, a dispatched skill's token can raise the level but never lower it. Type a bare STORY, `/swarm`, or `/teamwork` command without `involve=` (such as `/story-flow-status`) to return to `.env`. Cursor, DSH, Kimi Code, and Pi have no edit prompt hook.
- **`story_bash_gate.sh` (Claude Code and Devin):** At `INVOLVE=low`, auto-allows safe shell commands while keeping the prompt on red lines: deletion, `sudo`, disk/device writes, package installs (`tlmgr` included), process/service/kernel/cron control, destructive `find`, `git push`/`clean`/`stash drop|clear`/whole-tree `restore|checkout`, forced `mv`/`cp`, outward transfers (`gh`, `scp`/`sftp`/`ftp`, `rclone`, remote `rsync`, or any `curl`/`wget` upload including `-d`/`--data*`/POST/PUT/PATCH), inline interpreter writes (`-c`/`-e`), `'./*'` blanket pathspecs, and writes/redirections/moves targeting `mates/` (except `bash execs/scpts/import.sh`), `degree/`, `miles/*/feedback/`, `.env`, `.git/`, root dot-directories (`.claude/`, `.devin/`, `.agents/`, `.story/`, etc.), or paths outside the repository root. Read-only inspection (`cat`, `grep`, `sed -n`) stays allowed; `story-evid-curator` still asks before copying into `mates/manual/`.

The gates inspect only the paths and commands written on the command line, so they are a floor, not a proof; the conventions still forbid bypassing protected records.

Claude Code ships three allow rules in `.claude/settings.json` (model-id resolver plus `story-flow-status`'s `scan.sh`). `execs/update.sh` keeps an existing `settings.json` and reports any missing hook or resolver rule; merge them by hand if needed:

```json
"permissions": {
  "allow": [
    "Bash(bash .claude/hooks/story_model_id.sh --resolve:*)",
    "Bash(bash .claude/skills/story-flow-status/scripts/scan.sh)",
    "Bash(bash .claude/skills/story-flow-status/scripts/scan.sh:*)"
  ]
}
```

A kept `.claude/settings.json` also needs `story_bash_gate.sh` beside `story_commit_guard.sh` in the `Bash` entry under `hooks.PreToolUse`; deny outranks allow. Qwen Code's `.qwen/settings.json` similarly pre-allows `scan.sh` and `story_model_id.sh --resolve *`. Elsewhere, approve the collector once when asked.

## Project memory

What a session learns that no repository file owns—a machine-specific TeX limitation, a standing author preference, a reusable project judgment, or a framing already tried and rejected—may live under `.story/memory/`. Each fact lives in its own file; a session hook builds a one-line-per-fact index from those files' frontmatter and puts it in front of the agent at every session start, in all nine harnesses (`--list` on any copy prints it, for example `bash .claude/hooks/story_memory.sh --list`).

Four types keep the store legible: `env`, `pref`, `insight`, and `deadend`. `.story/memory/local/`, git-ignored like `.env`, holds what is true only of this machine and anything you would rather keep off the repository; every other memory is versioned and travels with a clone. An `env` fact older than 180 days is marked stale. A memory is never evidence and cannot override a file that already owns the fact: values belong to `mates/`, claims to `notes/claims.md`, institutional requirements to `degree/`, publication reuse to `notes/publications.md`, feedback to `miles/`, and promises to `tasks/`.

The agent offers before recording memory; `INVOLVE=low` changes that to record-and-tell. The file format (including the required one-line `summary`), the index line, and retirement rules are in [§10 (project memory)](docs/mds/story-workflow/writing-workflow-conventions.md#10-project-memory) of the workflow conventions; a memory's `model_id` follows the provenance rule in [§7](docs/mds/story-workflow/writing-workflow-conventions.md#7-interaction-language-and-provenance).

## Updating STORY skills and workflow docs

An instance can sync later STORY workflow releases without changing its manuscript, evidence, degree records, notes, milestones, tasks, memory store, Git branch, or remotes:

```bash
bash execs/update.sh
```

The updater manages shared agent instructions, neutral skills (with their `references/` and seven zero-Python core Perl 5 helpers), `.agents/scripts/` (the 8-script hook core, `rekey.sh`, `refs.sh`), the `/story` router and `/story-auto` procedure, selected harness entry trees, Pi extensions/agents, hooks, Codex manifests, router packages, workflow conventions, and every script under `execs/`. It preserves matching symlinks without churn and re-execs itself automatically in one run whenever `execs/update.sh` itself changes upstream. Harness registration files, project configs, and the four writing root configs (`latexmkrc`, `.latexindent.yaml`, `.editorconfig`, `.vscode/settings.json`) are installed when missing on both ordinary updates and `--adopt`, kept on ordinary updates, and overwritten only when `--force` is supplied; both `--diff` and updates inspect kept configs via structural JSON AST checks (`.agents/scripts/json.sh`) and report missing hooks, outdated paths/matchers (such as `.codex/hooks.json` `SessionStart` matchers or `.devin/hooks.v1.json` `UserPromptSubmit`), or missing allow rules. `.gitignore`, `.env.example`, `degree/`, and `manus/` are installed solely via `--adopt` when absent and never overwritten on updates; instance-owned thesis state stays outside the update set.

The general forms are:

```text
bash execs/update.sh [--diff|--dry-run] [--ref REF | REF] [--harnesses LIST] [--skill NAME] [--force] [--prune-retired]
bash execs/update.sh [--ref REF | REF] [--harnesses LIST] --adopt
```

Common examples:

```bash
bash execs/update.sh --diff
bash execs/update.sh TAG_OR_BRANCH
bash execs/update.sh --harnesses claude,pi
bash execs/update.sh --skill story-chap-drafter
bash execs/update.sh --skill story-flow-status
bash execs/update.sh --prune-retired
```

- `--diff` (alias `--dry-run`) previews without writing and exits `2` when an update is available, `0` when everything matches, and `1` on error.
- `REF` (or `--ref <branch|tag|sha>`) pins the update to a branch, tag, or commit SHA.
- `--harnesses` selects any comma-separated set of `agy`, `claude`, `codex`, `cursor`, `devin`, `dsh`, `kimi`, `pi`, and `qwen`; `all` is the default and `none` updates shared paths only.
- `--skill` updates only one skill across the neutral source, selected harness trees, Codex manifest, Pi prompt, and any shared runtime scripts it requires.
- `--force` permits managed local changes and kept harness configurations to be overwritten without widening the path set.
- `--prune-retired` removes known retired STORY artifacts absent from the target upstream ref (such as superseded `*_core.sh` / `*_common.sh` / `*_index.sh` hook libraries and retired workflow specs); without it, retired paths are reported without deleting them.
- `--adopt` copies absent skeleton files into an existing Git repository and never overwrites an existing path; it cannot be combined with `--force`.

The source is `STORY_REPOSITORY`, resolved from the environment, then `.env`, then the official GitHub repository. By default an update deletes nothing: files that exist only locally stay untouched, and retired upstream artifacts are listed until you pass `--prune-retired`. Commit current work before updating, preview with `--diff` when unsure, and check [`CHANGELOG.md`](CHANGELOG.md) for any manual sync steps affecting non-synced or kept files (`manus/`, `degree/`, `.gitignore`, or kept writing root configs unless refreshed with `--force`). `bash execs/update.sh --help` is the authoritative flag reference.

## Project conventions

1. Record the canonical degree level and manuscript language in `degree/profile.tex`, not `.env`; unknown institutional facts remain empty.
2. Keep thesis prose in the language selected by the degree profile. Keep structural paths, keys, IDs, and statuses in English.
3. Treat `notes/story.md` as the thesis-level argument, `notes/outline.md` as chapter ownership, and `notes/claims.md` as the claim ledger. Update them in the same change as the manuscript facts they govern.
4. Put every quantitative or comparative manuscript statement behind a nearby `% src:` anchor or claim-ledger evidence link. Use `\todo{...}` when evidence is missing.
5. Never edit imported evidence in place. Correct it at the source and re-import it, or register a corrected manual artifact as a new record.
6. Record publication authorship, candidate contribution, reuse, overlap, permission, and policy separately from evidence traceability.
7. Keep received feedback unchanged. Put interpretations, dispositions, promises, and completion evidence beside it, not inside it.
8. Build only with `bash execs/run.sh`; keep generated outputs under `wkdrs/`; run lint whenever citations, claims, metadata, page limits, milestones, or finalization state may have changed.
9. Use one sentence per line in manuscript sources so a diff shows the sentence that changed rather than the paragraph around it.
10. Make the smallest workflow own each change. A chapter drafting request does not silently alter evidence, degree requirements, thesis-wide argument, or received feedback.
11. Write skills commit once per verified step using explicit-path staging (`git add -- <paths>`, never `git add -A`, never pre-existing dirty files or `wkdrs/`, never `git push`); `story-flow-status`, `story-evid-curator`, `story-proj-adopt`, and `story-depo-packer` never commit.

The complete collaboration rules are in [`AGENTS.md`](AGENTS.md); the authoritative workflow rules are in the [Writing Workflow Conventions](docs/mds/story-workflow/writing-workflow-conventions.md). Both are English only; a run in Chinese follows them and replies in Chinese.

## Adapting STORY to a thesis

When starting a real thesis instance:

- Replace the placeholders in `degree/profile.tex` only with official, author-confirmed values and complete the sourced checklists under `degree/`.
- Choose one canonical entry point and make `STORY_MAIN`, `% dissertation_language`, and the thesis sources agree.
- Import each research or paper repository under a stable slug; register manual artifacts rather than dropping untracked evidence into the manuscript.
- Run `story-syns-coach` before committing to chapter boundaries. A publication-based structure, synthesis chapter, defense, or milestone applies only when the confirmed degree and institution require it.
- Keep reusable class/package files separate from project-specific macros and any official institutional template.
- Set `STORY_HARNESSES` to the tools the project actually uses so later updates do not reinstall unwanted harness trees.
- Replace the generic README and documentation landing page with the thesis's identity if the instance will be public, while keeping `docs/mds/story-workflow/` available for the workflow.
- Remove upstream maintainer CI from the instance unless it intentionally remains a STORY fork.

The skeleton is meant to carry the thesis's provenance and decisions, not dictate its scholarly argument or institutional format.

## Requirements

- Git 2.25+, Bash 3.2+, and system core Perl 5 (standard modules only; zero CPAN and zero Python dependencies for the seven deterministic skill helpers: `audit_inputs.pl`, `cite_check.pl`, `check_conservation.pl`, `style_metrics.pl`, `audit_figs.pl`, `fig_render.pl`, `fig_check.pl`)
- A reasonably complete TeX Live (2022+) or MacTeX installation with `latexmk` (`story.cls` uses `fancyhdr`, `titlesec`, `caption`, `enumitem`, `algorithm`/`algpseudocode`, `cleveref`, and `natbib`; optional `XCharter`, `newtxmath`, `zi4`, `pifont`, `nicematrix`, and `siunitx` degrade gracefully when absent)
- `latexindent` for manuscript formatting
- CTeX plus XeLaTeX or LuaLaTeX for the Simplified Chinese template and for a Chinese abstract under the `cjk` option
- Poppler CLI tools (`pdfinfo`, `pdffonts`, `pdftotext`, `pdftoppm`) for page counts, deposit font/Type 3 checks, `fig_check.pl` PDF/overlap/`strays` verification, and 3× PNG previews (absent Poppler degrades cleanly with explicit notes)
- Optional headless Chrome or Chromium (`CHROME=` in `.env`) for `fig_render.pl html`, `grid`, and `pages` vector rendering and contact sheets
- `texcount` for optional word counts
- `curl` for adoption and upstream updates
- `shasum` or `sha256sum` for evidence fingerprints

Individual agent harnesses may add their own runtime requirements; DSH's local router installation, for example, requires `pnpm` on `PATH`.

## Change log

See [`CHANGELOG.md`](CHANGELOG.md) for dated release notes and manual sync guidance for existing theses (`bash execs/update.sh` follows `main`).

## Citation

If you find STORY useful in your thesis or research, please cite:

```bibtex
@misc{story2026,
  title = {{STORY}: Systematic Toolchain for Organizing Research over Years},
  author = {Hao Wang},
  howpublished = {\url{https://github.com/wanghao9610/STORY}},
  year = {2026}
}
```

## License

See [LICENSE](LICENSE) (MIT). Third-party exception: `manus/stys/story.bst` is adapted from Patrick W. Daly's `plainnat.bst` and is redistributed under the LaTeX Project Public License (LPPL), version 1 or later; see its file header for details.
