# USTC Thesis Template (`ustc` Branch)

This branch adapts **STORY** to the **University of Science and Technology of China (USTC / 中国科学技术大学)** LaTeX thesis template [`ustcthesis`](https://github.com/ustctug/ustcthesis).

## Upstream Source & License

| Field | Value |
| --- | --- |
| Upstream repository | <https://github.com/ustctug/ustcthesis> |
| Vendored version | `v5.1.1` |
| Vendored commit | `6e442dc` (`6e442dca24e755aee15d6daa13c10d2ff5067276`) |
| Upstream license | **LPPL-1.3c+** ([`manus/stys/ustcthesis/LICENSE`](manus/stys/ustcthesis/LICENSE)) |
| Engine | **XeLaTeX** (default via `% !TeX program = xelatex` in `manus/main.tex`; LuaLaTeX is also supported by `ustcthesis`) |

To stay strictly compliant with LPPL-1.3c+, every upstream file is vendored **verbatim** under `manus/stys/ustcthesis/` and left unmodified:

- `manus/stys/ustcthesis/ustcthesis.cls`
- `manus/stys/ustcthesis/LICENSE`
- `manus/stys/ustcthesis/ustcthesis-numeric.{bst,bbx,cbx}`
- `manus/stys/ustcthesis/ustcthesis-authoryear.{bst,bbx,cbx}`
- `manus/stys/ustcthesis/figures/{ustc-logo,ustc-name,ustc-name-stxingkai,ustc-title-page-heading}.pdf`

All STORY integration lives in [`manus/stys/story-ustc.sty`](manus/stys/story-ustc.sty), which:
1. Prevents `manus/stys/story.sty`'s `amssymb` load from clashing with `ustcthesis`'s `unicode-math` math-font setup (`ustcthesis.cls:3978`) while still allowing `math-font=cm|none` to load `amssymb` cleanly.
2. Seeds `\ifstory@chinese` from `ustcthesis`'s `language` setting before loading `stys/story` (because `ustcthesis` loads `ctexbook` with `scheme=plain`), keeping `\parahead`, `\chapref`–`\appref`, `\algref`, and `\storylocalized` aligned with Chinese or English mode.
3. Appends `stys/ustcthesis/` after `figs/srcs/` in `\graphicspath` so `figures/ustc-*.pdf` emblems always resolve.
4. Bridges `degree/profile.tex` via `\storyloadprofile{../degree/profile}` and `\storyunivsetup{...}` into `\ustcsetup{...}` without expanding fragile commands (`\\`, `\&`, `\LaTeX`).

## Switching Degree, Language, Output, Blind Review & Fonts

Edit the `\documentclass[...]{ustcthesis}` line in [`manus/main.tex`](manus/main.tex):

| Option | Values | Notes |
| --- | --- | --- |
| `degree` | `doctor` (default) \| `master` \| `bachelor` | Sync `% degree_level:` in `degree/profile.tex` (`doctoral` \| `master` \| `bachelor`). |
| `degree-type` | `academic` (default) \| `professional` \| `engineering` | Graduate academic vs. professional/engineering degrees. |
| `language` | `chinese` (default) \| `english` | Sync `% dissertation_language:` (`zh` \| `en`) in `degree/profile.tex`. For English theses, place `\input{fronts/abstract}` before `\input{fronts/abstract-zh}` if required. |
| `review` | `false` (default) \| `true` | Blind-review mode: redacts author, student ID, supervisors, and `acknowledgments` body. |
| `output` | `print` (default) \| `electronic` | `print` uses two-sided layout (`twoside`) with hidden link boxes; `electronic` uses `oneside` with colored links. |
| `fontset` | `auto` (default) \| `fandol` \| `mac` \| `windows` \| `ubuntu` \| `none` | `auto` detects Windows / macOS / Fandol automatically. Use `fontset=fandol` for fully portable TeX Live builds across Linux/CI. |
| `math-font` | `auto` (`xits`) \| `stix` \| `libertinus` \| `newcm` \| `cm` \| `lm` \| `newtx` \| `none` | Set as class option or inside `\storyunivsetup{...}`. |

Examples:

```tex
\documentclass[degree=master]{ustcthesis}
\documentclass[degree=bachelor]{ustcthesis}
\documentclass[degree=doctor,language=english]{ustcthesis}
\documentclass[degree=doctor,review=true]{ustcthesis}
\documentclass[degree=doctor,fontset=fandol]{ustcthesis}
```

## Bibliography Backend Switching

### Default: BibTeX + `natbib`

`manus/main.tex` defaults to BibTeX + `natbib` with USTC's numeric GB/T 7714 style (`ustcthesis-numeric`), matching upstream `ustcthesis`'s default and remaining portable on systems where TeX Live's `biber` binary is unavailable:

```tex
\usepackage[sort]{natbib}
\bibliographystyle{ustcthesis-numeric}
\addbibresource{bibs/reference.bib}
```

- For **author-year** BibTeX citations, switch to `\usepackage{natbib}` and `\bibliographystyle{ustcthesis-authoryear}`.
- Once `manus/bibs/reference.bib` has at least one entry cited in the thesis, uncomment `\printbibliography` in `manus/main.tex`.

### Optional: `biblatex` + `biber`

To use `biblatex` + `biber` instead, comment out the `natbib` and `\bibliographystyle` lines in `manus/main.tex` and uncomment one of:

```tex
\usepackage[style=ustcthesis-numeric]{biblatex}
% \usepackage[style=ustcthesis-numeric,inline=true]{biblatex}
% \usepackage[style=ustcthesis-authoryear]{biblatex}
```

Keep `\addbibresource{bibs/reference.bib}` and uncomment `\printbibliography` in the document body.

## `degree/profile.tex` Fields

`degree/profile.tex` remains STORY's single source of truth for workflow metadata and title-page fields. Keep the `% key: value` headers (`% degree_level:` and `% dissertation_language:` start empty until confirmed with the author).

### Standard STORY Macros Mapped Automatically

| STORY macro in `degree/profile.tex` | Mapped `ustcthesis` key(s) | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `title*` (EN), `title` (ZH) | Supports `\\` line breaks, `\&`, `\LaTeX` safely. |
| `\author{\storylocalized{EN}{ZH}}` | `author*` (EN), `author` (ZH) | Plain text populates both unless overridden. |
| `\advisor{\storylocalized{EN}{ZH}}` | `supervisor*` (EN), `supervisor` (ZH) | Separate multiple supervisors with commas (`,`). |
| `\department{\storylocalized{EN}{ZH}}` | `department*` (EN), `department` (ZH) | School or department name. |
| `\graduationdate{...}` | `date` | Forwarded automatically when formatted as ISO `YYYY-MM-DD` or `YYYY年M月D日`; otherwise `ustcthesis` uses today's date unless `date` is set in `\storyunivsetup`. |
| `\university{...}`, `\degree{...}`, `\submissionstatement{}`, `\committee{}`, `\copyrightyear{...}` | Stored for STORY lint/workflow | `ustcthesis` renders the official USTC header and degree wording from class options (`degree`, `degree-type`). |

### USTC-Specific Fields (`\storyunivsetup{...}`)

Set USTC-specific metadata in the `\storyunivsetup{...}` block at the bottom of `degree/profile.tex` (keys placed here also override any mapped field above):

- `student-id`: student ID (e.g., `PB11001000`, `BA20001000`)
- `discipline` / `discipline*`: Chinese / English discipline & major (`学科专业`)
- `research-direction` / `research-direction*`: research direction (`研究方向`, graduate)
- `clc`, `udc`: CLC (`中图分类号`) and UDC classification numbers (graduate)
- `secret-level`, `secret-year`: `open` (default), `control`, `confidential`, `classified`, `most-confidential`, plus optional retention years
- `date`: explicit submission date in ISO `YYYY-MM-DD` format
- `practice-supervisor` / `practice-supervisor*`: practice supervisor(s) for professional/engineering degrees
- `keywords` / `keywords*`: Chinese / English comma-separated keywords (or set locally inside `manus/fronts/abstract-zh.tex` and `manus/fronts/abstract.tex`)
- `math-font`, `math-style`: math font (`auto`, `xits`, `stix`, `libertinus`, `newcm`, `cm`, `lm`, `newtx`, `none`) and symbol style (`TeX`, `ISO`, `GB`)

## Native Front & Back Matter

- `\maketitle`: graduate cover + Chinese title page + English title page (`degree=doctor|master`), or bachelor inner title page (`degree=bachelor`; uncomment `\makecover` if printing the bachelor outer cover).
- `\declarationoforiginality`: originality & authorization statement (supports `[file=path/to/signed.pdf]`).
- `\declarationofaiusage[purpose=none]`: optional AI-tool usage declaration (commented in `manus/main.tex`; graduate degrees).
- `manus/fronts/abstract-zh.tex` (`abstract`) and `manus/fronts/abstract.tex` (`abstract*`): Chinese and English abstracts with keywords.
- `manus/fronts/acknowledgements-zh.tex` (`acknowledgments`): placed in `\backmatter` for graduate theses (or before `\tableofcontents` in `\frontmatter` for bachelor theses if required).
- Optional native `ustcthesis` environments available as needed: `innovations` (doctoral innovation statement), `notation` (list of symbols/acronyms), `achievements` / `achievements*` (research achievements list).

## Build, Lint & `execs/update.sh` Compatibility

- **Build**: `bash execs/run.sh` (auto-detects `xelatex` from `% !TeX program = xelatex`, outputs to `wkdrs/builds/main.pdf`, and sets recursive `TEXINPUTS`/`BSTINPUTS` over `manus/stys//`).
- **Lint**: `bash execs/scpts/lint.sh` (or `bash execs/scpts/lint.sh --no-build`).
- **Updating STORY**: `execs/update.sh` syncs only agent harnesses, skills, hooks, `docs/mds/story-workflow/`, and `execs/` from upstream STORY `main`. It never modifies `manus/`, `degree/`, or `TEMPLATE.md`, and `manus/stys/story.sty` is kept identical to `main`, so running `bash execs/update.sh` preserves the USTC template cleanly.
