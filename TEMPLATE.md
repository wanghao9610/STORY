# Xi'an Jiaotong University (XJTU / 西安交通大学) Template Adaptation

This branch (`xjtu`) adapts [STORY](https://github.com/wanghao9610/STORY) to the Xi'an Jiaotong University graduate thesis LaTeX class (`XJTU-thesis`).

## Upstream Source & License

| Field | Value |
| --- | --- |
| Upstream repository | <https://github.com/obster-y/XJTU-thesis> |
| Pinned commit | `cc458b2` |
| Upstream version | `v1.2.4` (`2021/07/16`) |
| Upstream license | **LPPL-1.3c+** (`manus/stys/xjtuthesis/LICENSE`) |
| Compiler | **XeLaTeX** (`% !TeX program = xelatex`, `% !LW recipe = XeLaTeX`) |
| Default bibliography backend | **BibTeX** (`gbt7714` + vendored `gbt-7714-2015-numerical.bst`, GB/T 7714-2015) |

> **Note on university format updates:** The upstream `XJTU-thesis` README notes that XJTU Graduate School released updated Word guidelines in 2025 not yet reflected in `XJTU-thesis` v1.2.4. Confirm every active formatting rule with your school/Graduate School and record it in `degree/requirements.md` before deposit.

### LPPL-1.3c+ Verbatim Vendoring

To comply strictly with LPPL-1.3c+, `XJTU-thesis.cls` and all vendored upstream files under `manus/stys/xjtuthesis/` are stored **verbatim and unmodified**:

- `manus/stys/xjtuthesis/XJTU-thesis.cls`
- `manus/stys/xjtuthesis/LICENSE`
- `manus/stys/xjtuthesis/Materials/VI/XJTU.pdf` (verbatim bytes of upstream `Materials/VI/xjtu.pdf`, named `XJTU.pdf` so `XJTU-thesis.cls` line 985 resolves on case-sensitive Linux filesystems as well as macOS/Windows)
- `manus/stys/xjtuthesis/Materials/BiblographyStyles/gbt-7714-2015-numerical.bst`
- `manus/stys/xjtuthesis/Materials/BiblographyStyles/gbt-7714-2015-author-year.bst`

All STORY integration, path redirections, font hooks, and compatibility fixes live outside `manus/stys/xjtuthesis/`:

- `manus/stys/story-xjtu-pre.sty` — pre-class OpenType font hooks (`FandolSong`, `FandolHei`, `FandolKai`, `XITS`, `XITS Math`).
- `manus/stys/story-xjtu.sty` — main STORY–XJTU adapter (loaded right after `\documentclass[...]{XJTU-thesis}`).
- `manus/stys/xjtu-compat/Main_Miscellaneous/glossary.tex` — empty fallback stub so verbatim `XJTU-thesis.cls` line 1359 compiles without requiring a `manus/Main_Miscellaneous/` folder.

## Quick Start

```bash
bash execs/run.sh
bash execs/scpts/lint.sh --no-build
```

`execs/run.sh` detects `% !TeX program = xelatex` from `manus/main.tex`, sets `TEXINPUTS` / `BSTINPUTS` recursively over `manus/stys//`, and builds out-of-tree into `wkdrs/builds/main.pdf`.

## Switching Degree, Language, and Review Modes

Edit the `\documentclass[...]{XJTU-thesis}` options in `manus/main.tex`:

| Option | Effect |
| --- | --- |
| `doctor` (default) | Doctoral dissertation (`博士学位论文` / `Doctoral Dissertation`). |
| `master` | Master's thesis (`硕士学位论文` / `Master Thesis`). Replace `doctor` with `master`. |
| `bachelor` | Undergraduate thesis (`本科毕业设计（论文）`). Note: upstream `XJTU-thesis` v1.2.4 marks bachelor support as incomplete; `story-xjtu.sty` supplies the missing `\englishthesistypea` guard so it compiles cleanly, but verify layout rules in `degree/requirements.md`. |
| `english` | Switch class labels, headers, theorem environments, and STORY cross-references (`\chapref`, `\figref`, `\tabref`, `\eqnref`, `\parahead`, `\algref`) to English. Synchronize `% dissertation_language: en` in `degree/profile.tex`. |
| `blind` | Double-blind review: clears author/advisor/committee names, hides acknowledgement/decision/reviewer bodies, and clears PDF `Title`/`Author` metadata. |
| `plgck` | Plagiarism-check build: emits only abstract through appendices and switches `graphicx` to draft mode (omits figures). |
| `fancyemptypage` | Keep running headers and page numbers on blank even pages inserted before odd-starting sections. |

## Fonts

Without `-shell-escape`, `ifplatform` routes `XJTU-thesis.cls` to its cross-platform Fandol + XITS branch (`FandolSong`, `FandolHei`, `XITS`, `XITS Math`). To guarantee zero missing glyphs and 100% embedded non-Type-3 OpenType fonts across macOS, Linux, and Windows:

- `manus/stys/story-xjtu-pre.sty` maps `FandolSong`, `FandolHei`, `FandolKai`, `XITS`, and `XITS Math` directly to TeX Live's bundled `.otf` files (`FandolSong-Regular.otf`, `FandolHei-Regular.otf`, `FandolKai-Regular.otf`, `XITS-*.otf`, `XITSMath-Regular.otf`).
- `manus/stys/story-xjtu.sty` defines `\kaiti` using `FandolKai-Regular.otf` whenever the upstream Fandol branch leaves `\kaiti` undefined.

If you need system fonts (e.g., `Songti SC` / `Times New Roman` on macOS or `SimSun` / `SimHei` / `KaiTi` on Windows for rare CJK glyphs), override `\setCJKmainfont` / `\setmainfont` after `\usepackage{stys/story-xjtu}` in `manus/main.tex`.

## Bibliography Backend Switching

### Default: BibTeX + `gbt7714` (GB/T 7714-2015)

By default, `manus/main.tex` stubs `biblatex` before `\documentclass{XJTU-thesis}`, and `story-xjtu.sty` loads `gbt7714` (`natbib` + superscript citations `[1]` + vendored `gbt-7714-2015-numerical.bst`). This matches STORY's Day-1 build policy and works reliably on platforms where TeX Live's `biber` binary is unavailable or broken.

1. Add entries to `manus/bibs/reference.bib` and cite them with `\cite{...}` (or `\citet{...}`, `\citep{...}`).
2. Uncomment `\thesisbibliography` in `manus/main.tex` (optionally also uncomment `\addreferenceresource{bibs/reference}` if using multiple `.bib` files).
3. To switch to author-year or TeX Live's `gbt7714-numerical.bst`, set `bib-style = {gbt-7714-2015-author-year}` (or `{gbt7714-numerical}`) inside `\storyunivsetup{...}` in `degree/profile.tex`.

### Optional: Native `XJTU-thesis` `biblatex` + `biber`

To use `XJTU-thesis`'s native `biblatex` + `biber` (`style=gb7714-2015`, required for `\thesisachivements[auto]`):

1. Verify that `biber --version` succeeds on your machine.
2. Comment out the pre-class `\makeatletter ... \makeatother` `biblatex` stub in `manus/main.tex`.
3. Uncomment `\addreferenceresource{bibs/reference}` (and optionally `\addachivementresource{bibs/achievement}`) and `\thesisbibliography` in `manus/main.tex`.

`story-xjtu.sty` automatically detects when real `biblatex` is loaded (`\printbibliography` defined) and leaves `XJTU-thesis.cls`'s native `biblatex` configuration untouched.

## `degree/profile.tex` and `\storyunivsetup{...}`

`XJTU-thesis.cls` defines multi-argument commands (`\title{ZH}{EN}`, `\author{ZH}{EN}`, `\degree[A|P]{ZH}{EN}`, `\advisor{ZHName}{ZHTitle}{ENName}{ENTitle}`) that differ from STORY's 1-argument `degree/profile.tex` format. `\storyloadprofile{../degree/profile}` saves those class commands, temporarily installs 1-argument STORY capture macros, extracts raw EN/ZH token lists without expanding fragile commands (`\\`, `\&`, `\LaTeX`), restores the class commands, and invokes them together with `\storyunivsetup{...}`:

| `\storyunivsetup` key | Default | Purpose |
| --- | --- | --- |
| `degree-category` | `A` | `A` (`academic`) for academic degree (`学科名称：...`); `P` (`professional`) for professional degree (`类别（领域）：...`). |
| `advisor-title-zh`, `advisor-title-en` | *(empty)* | Advisor academic titles (e.g., `教授` and `Prof.`). Empty values omit stray spacing. |
| `subject-zh`, `subject-en` | *(falls back to `\department`)* | Official discipline / professional field name on the Chinese and English title pages. |
| `school-zh`, `school-en` | *(falls back to `\department`)* | School / faculty name (`\school`). |
| `submit-year`, `submit-month` | *(current year/month)* | Submission year and month passed to `\submitdate[YYYY][MM]`. |
| `thesis-type-zh`, `thesis-type-en` | `应用基础研究` / `Applied Basic Research` | Printed under keywords on Chinese/English abstracts. |
| `keywords-zh`, `keywords-en` | *(uses `fronts/abstract*.tex`)* | Optional centralized override for `\storykeywords[zh|en]{...}`. |
| `co-advisor-*`, `advisor-team-*` | *(empty)* | Optional associate advisor (`\advisorassociate`) or supervisor team (`\advisorteam`). |
| `defense-year`, `defense-month`, `defense-day`, `defense-location` | *(empty)* | Defense date and venue for `\thesiscommittes`. |
| `student-id`, `major-zh`, `major-en`, `admin-class-zh`, `admin-class-en` | *(empty)* | Reserved bachelor fields (`\stuid`, `\stumajor`, `\adminclass`). |
| `bib-style` | `gbt-7714-2015-numerical` | BibTeX `.bst` style in default BibTeX mode. |

Keep `% degree_level:` and `% dissertation_language:` empty until confirmed by the author, then fill both along with all standard STORY macros in `degree/profile.tex`.

## Manuscript Structure & STORY Path Mapping

- **Bilingual TOC & headings:** Standard `\chapter`, `\section`, `\subsection` work cleanly inside `\thesisbodybegin` .. `\thesisbodyend`. To populate both the Chinese TOC (`目录`) and English TOC (`CONTENTS`), use XJTU's `\xchapter{中文标题}{English Title}`, `\xsection{...}{...}`, and `\xsubsection{...}{...}`.
- **Redirected STORY files:** `story-xjtu.sty` redirects XJTU's hardcoded `Main_Miscellaneous/...` inputs to STORY paths:
  - `\thesisabstract` -> `manus/fronts/abstract-zh.tex` & `manus/fronts/abstract.tex`
  - `\thesisacknowledegment` (alias `\thesisacknowledgement`) -> `manus/fronts/acknowledgements-zh.tex`
  - `\thesisappendix{backs/a_supporting-material-zh}` -> `manus/backs/a_supporting-material-zh.tex`
  - `\thesisachivements` (alias `\thesisachievements`) -> `manus/backs/achievements.tex` (when created)
  - `\thesisdecision` -> `manus/backs/decision.tex` (when created)
  - `\thesisdeclarations` -> built into `XJTU-thesis.cls` (no separate declaration `.tex` file needed)
  - Aliases `\thesistableofcontents` (`\thesistableofcontens`) and `\thesiscommittees` (`\thesiscommittes`) are also provided.

## `execs/update.sh` Compatibility

All STORY-managed paths (`.agents/`, `.agy/`, `.claude/`, `.codex/`, `.cursor/`, `.devin/`, `.dsh/`, `.kimi-code/`, `.pi/`, `.qwen/`, `execs/`, `AGENTS.md`, `docs/mds/story-workflow/`) remain completely unmodified relative to upstream STORY `main`. Running `bash execs/update.sh` updates the STORY workflow and scripts without overwriting `manus/stys/xjtuthesis/`, `manus/stys/story-xjtu*.sty`, `manus/main.tex`, `degree/profile.tex`, or this `TEMPLATE.md`.
