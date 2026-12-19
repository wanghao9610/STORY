# Tsinghua University Thesis Template (`thuthesis`)

This STORY branch adapts the generic STORY thesis framework to **Tsinghua University (清华大学)** using the official `thuthesis` LaTeX class built into TeX Live.

## Upstream Template & License

- **Upstream repository:** <https://github.com/tuna/thuthesis> (CTAN: <https://ctan.org/pkg/thuthesis>)
- **Verified version:** `thuthesis` v7.5.2 (`2024/07/01`, shipped in TeX Live 2025)
- **License:** [LaTeX Project Public License (LPPL) v1.3c or later](https://www.latex-project.org/lppl/lppl-1-3c/)
- **Non-vendoring policy:** `manus/main.tex` loads the system TeX Live `thuthesis` class directly (`\documentclass[...]{thuthesis}`). Upstream `.cls`, `.bst`, `.bbx`, `.cbx`, and emblem files are **not** vendored in this repository in compliance with LPPL 1.3c. Keep `thuthesis` up to date via `tlmgr update thuthesis` or official releases from CTAN / GitHub Releases / TUNA Mirrors.

## Branch Layout

| Path | Role |
| --- | --- |
| `manus/main.tex` | XeLaTeX entry point (`% !TeX program = xelatex`), default `degree=doctor,fontset=fandol` |
| `manus/stys/story-thu.sty` | Bridge package: guards `unicode-math`/`newtxmath` vs `amssymb`, syncs `thuthesis` language with `story.sty`, and forwards `degree/profile.tex` fields to `\thusetup` |
| `manus/stys/story.sty` | STORY authoring layer (`\todo`, `\parahead`, `\cmark`/`\xmark`, `\chapref`/`\figref`/`\tabref`/`\eqnref`/`\appref`/`\algref`, `\tablestyle`, `x`/`y`/`z`/`Y`/`P` columns, `Light*` tints) |
| `degree/profile.tex` | Canonical STORY degree profile plus Tsinghua-specific `\storyunivsetup{...}` block |
| `manus/fronts/abstract-zh.tex` | Native `thuthesis` `abstract` environment (Chinese abstract) |
| `manus/fronts/abstract.tex` | Native `thuthesis` `abstract*` environment (English abstract) |
| `manus/fronts/acknowledgements-zh.tex` | Native `thuthesis` `acknowledgements` environment |
| `manus/backs/a_supporting-material-zh.tex` | Optional appendix starter (kept commented in `manus/main.tex` until real content is added) |

Cover pages (`\maketitle`), the thesis authorization page (`\copyrightpage`), and the originality statement (`\statement`) are generated natively by `thuthesis` in `manus/main.tex`. Signed scans can replace the generated pages via `\copyrightpage[file=scan-copyright.pdf]` and `\statement[file=scan-statement.pdf]`.

## Configuration Switches (`manus/main.tex`)

### Degree Level & Type

Change the `\documentclass[...]{thuthesis}` options in `manus/main.tex` and keep `% degree_level:` in `degree/profile.tex` synchronized (`doctoral` | `master` | `bachelor`):

- **Doctoral dissertation (default):** `\documentclass[degree=doctor,fontset=fandol]{thuthesis}`
- **Master's thesis:** `\documentclass[degree=master,fontset=fandol]{thuthesis}`
- **Bachelor's thesis (综合论文训练):** `\documentclass[degree=bachelor,fontset=fandol]{thuthesis}`
  - Per Tsinghua undergraduate formatting rules (`thuthesis.pdf`), move `\listoffigures` and `\listoftables` after `\mainmatter` (before references), move `\appendix` after `\statement`, and use `\bibliographystyle{thuthesis-bachelor}`.
- **Postdoctoral report:** `\documentclass[degree=postdoc,fontset=fandol]{thuthesis}` (uncomment the postdoc fields `clc`, `udc`, `id`, `discipline-level-1`, `discipline-level-2`, `start-date`, `end-date` in `degree/profile.tex`).
- **Professional degree:** add `degree-type=professional` (or set `degree-type = professional` in `\storyunivsetup`), comment out `discipline` / `discipline*`, and uncomment `professional-field` / `professional-field*`.
- **Electronic vs. print layout:** `output=print` (default) inserts blank even pages for double-sided printing; set `output=electronic` as a class option or inside `\storyunivsetup` to omit blank pages for digital submission.

### Main Language

- **Chinese (default):** `language=chinese` (omit or pass explicitly); set `% dissertation_language: zh` in `degree/profile.tex`.
- **English:** `\documentclass[degree=doctor,language=english,fontset=fandol]{thuthesis}`; set `% dissertation_language: en` in `degree/profile.tex`. `story-thu.sty` automatically switches `\chapref`, `\figref`, `\tabref`, `\eqnref`, `\appref`, `\algref`, and `\parahead` to English.

### Fonts (`fontset`)

- **Cross-platform default:** `fontset=fandol` uses TeX Live's built-in OpenType fonts (`FandolSong`, `FandolHei`, `FandolFang`, `FandolKai`, TeX Gyre Termes/Heros/Cursor, and XITS Math) so builds succeed with 100% embedded fonts on both macOS and Linux without proprietary fonts.
- **Platform / final-submission fonts:** switch to `fontset=windows` (recommended by upstream `thuthesis` for final Tsinghua submission when Windows SimSun/SimHei/KaiTi/FangSong + Times New Roman are available), `fontset=mac`, `fontset=ubuntu`, or `fontset=auto`.

### Bibliography Backend

- **Default — BibTeX + `natbib` (recommended):**
  - `manus/main.tex` loads `\usepackage[sort]{natbib}`.
  - Once `manus/bibs/reference.bib` has entries and the thesis cites them, uncomment `\bibliographystyle{thuthesis-numeric}` (or `thuthesis-author-year` / `thuthesis-bachelor`) and `\bibliography{bibs/reference}` in `\backmatter`.
- **Alternative — `biblatex` + `biber`:**
  - Comment out `\usepackage[sort]{natbib}`, `\bibliographystyle{...}`, and `\bibliography{...}`.
  - Uncomment `\usepackage[backend=biber,style=thuthesis-numeric]{biblatex}` (or `style=thuthesis-author-year` / `style=gb7714-2015`), `\addbibresource{bibs/reference.bib}`, and `\printbibliography`.
  - Note: requires a working `biber` binary on your platform.

## `degree/profile.tex` Fields

`manus/main.tex` calls `\storyloadprofile{../degree/profile}`, which parses STORY's standard 1-arg macros (splitting `\storylocalized{EN}{ZH}` without expanding fragile commands like `\\`, `\&`, or `\LaTeX`) and forwards them together with `\storyunivsetup{...}` to `\thusetup{...}`:

| STORY macro / key | Forwarded `thuthesis` key(s) | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `title` (ZH), `title*` (EN) | Supports manual line breaks `\\`, `\&`, `\LaTeX` |
| `\author{\storylocalized{EN}{ZH}}` | `author` (ZH), `author*` (EN) | Bilingual cover author names |
| `\university{...}` | Captured by bridge | `thuthesis` prints Tsinghua University natively |
| `\department{\storylocalized{EN}{ZH}}` | `department` (ZH) | Department / school full name on Chinese cover |
| `\submissionstatement{}` | Captured by bridge | Empty by default; `thuthesis` generates the official statement |
| `\degree{\storylocalized{EN}{ZH}}` | `degree-category` (ZH), `degree-category*` (EN) | e.g., `Doctor of Philosophy` / `工学博士` |
| `\advisor{\storylocalized{EN}{ZH}}` | `supervisor` (ZH), `supervisor*` (EN) | Chinese format supports `姓名, 职称` (comma-separated) |
| `\committee{}` | Captured by bridge | For the full defense committee page, use `thuthesis`'s `committee` environment |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `date` (`YYYY-MM-DD`) | Automatically parses `YYYY-MM-DD`, `YYYY-MM`, `YYYY年M月[D日]`, or `Month YYYY`; ignores starter placeholders safely (falls back to today's date) |
| `\copyrightyear{...}` | Captured by bridge | Checked by `lint.sh --deposit` (`\copyrightyear{NNNN}`) |
| `\storyunivsetup{...}` | Direct `\thusetup` passthrough | `degree-type`, `discipline`/`discipline*`, `professional-field`/`professional-field*`, `associate-supervisor`/`co-supervisor`, `keywords-zh`/`keywords-en` (aliased to `keywords`/`keywords*`), `date`, `student-id` (proposal only), `secret-level`/`secret-year`, `output`, `include-spine`, and postdoc keys (`clc`, `udc`, `id`, `discipline-level-1`/`2`, `start-date`/`end-date`) |

## Build, Lint & `execs/update.sh` Compatibility

```bash
bash execs/run.sh              # Builds wkdrs/builds/main.pdf via XeLaTeX (auto-detected)
bash execs/scpts/lint.sh       # Runs build + STORY checks (0 hard failures on Day 1)
```

- **`execs/update.sh` compatibility:** `execs/update.sh` syncs only STORY-managed workflow files (`.agents/`, harness trees, `execs/`, `AGENTS.md`, `docs/mds/story-workflow/`) and never overwrites `manus/`, `degree/`, or `TEMPLATE.md`. You can safely run `bash execs/update.sh` to pull upstream STORY workflow improvements without disturbing this Tsinghua University template setup.
