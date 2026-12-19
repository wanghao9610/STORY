# UCAS Thesis Template (`ucas` Branch)

This branch adapts [STORY](https://github.com/wanghao9610/STORY) to the **University of Chinese Academy of Sciences (中国科学院大学)** thesis template [`ucasthesis`](https://github.com/mohuangrui/ucasthesis), using XeLaTeX, cross-platform TeX Live fonts (`fontset=fandol` + XITS), and BibTeX (`Biblio/gbt7714-numerical`, GB/T 7714-2015) by default.

## Upstream Source & Licensing

Upstream files are vendored **verbatim** under `manus/stys/ucasthesis/` from [`mohuangrui/ucasthesis`](https://github.com/mohuangrui/ucasthesis) at commit **`aec46ba`** (`ucasthesis.cls` `2014/10/01 v1.0`, `artratex.sty` `2014/10/01 v1.0`). Upstream has **no top-level `LICENSE` file**; licenses are declared in the per-file headers preserved verbatim in `manus/stys/ucasthesis/`:

| Vendored Path | Upstream License Header | Attribution |
| --- | --- | --- |
| `manus/stys/ucasthesis/Style/ucasthesis.cls` | **GPL-3.0-or-later** | `Copyright (C) Huangrui Mo <huangrui.mo@gmail.com>` |
| `manus/stys/ucasthesis/Style/ucasthesis.cfg` | **GPL-3.0-or-later** | `Copyright (C) Huangrui Mo <huangrui.mo@gmail.com>` |
| `manus/stys/ucasthesis/Style/artratex.sty` | **GPL-3.0-or-later** | `Copyright (C) Huangrui Mo <huangrui.mo@gmail.com>` |
| `manus/stys/ucasthesis/Img/ucas_logo.pdf` | Institutional emblem from `mohuangrui/ucasthesis` | Vector UCAS logo (see upstream README, issue #42) |
| `manus/stys/ucasthesis/Biblio/gbt7714-{numerical,author-year}.bst` | **LPPL-1.3c+** | `Copyright (C) 2016-2020 by Zeping Lee` (`gbt7714-bibtex-style` v2.0.2) |
| `manus/stys/ucasthesis/Biblio/gb7714-2015{,ay}.{bbx,cbx}` | **LPPL-1.3c+** | Maintained by `huzhenzhen` (`biblatex-gb7714-2015` v1.0v) |

All STORY integration logic lives in `manus/stys/story-ucas.sty` and `manus/main.tex` without modifying any vendored upstream file (`Style/artracom.sty` is intentionally omitted to avoid unnecessary chemistry package dependencies).

## Quick Build & Verification

```bash
bash execs/run.sh                    # Builds wkdrs/builds/main.pdf via XeLaTeX
bash execs/scpts/lint.sh             # Rebuilds and runs STORY lint checks
bash execs/scpts/lint.sh --no-build  # Lints the existing build without recompiling
```

`execs/run.sh` (and `.vscode/settings.json`) automatically export recursive `TEXINPUTS` and `BSTINPUTS` covering `manus/stys//`, so `ucasthesis.cls`, `Style/ucasthesis.cfg`, `artratex.sty`, `Biblio/gbt7714-*.bst`, and `Img/ucas_logo.pdf` resolve cleanly out of the box.

## Configuration Switches

### Degree Level (`degree-mode` / `\DEGREE`)

Unlike most Chinese thesis classes, **`ucasthesis` does not select the degree level via a `\documentclass` option**. Instead, `ucasthesis.cls` inspects `\DEGREE{...}` inside `\AtEndPreamble` against four exact English keywords to switch Chinese cover labels, English cover thesis type, and cover layout:

| `degree-mode` in `degree/profile.tex` | Chinese Cover Title | English Thesis Type | Cover Layout |
| --- | --- | --- | --- |
| `Doctor` *(default)* | 博士学位论文 | `dissertation` | `\maketitle@xpdc` / `\MAKETITLE@xpdc` |
| `Master` | 硕士学位论文 | `thesis` | `\maketitle@xpdc` / `\MAKETITLE@xpdc` |
| `Bachelor` | 学士学位论文 | `thesis` | `\maketitle@xpdc` / `\MAKETITLE@xpdc` |
| `Postdoctor` | 博士后研究工作报告 | `report` | `\maketitle@pdc` / `\MAKETITLE@pdc` |

Configure `degree-mode` inside `\storyunivsetup{...}` at the bottom of `degree/profile.tex` (default `{Doctor}`, so Day-1 placeholder `\degree{\storylocalized{Degree Name}{学位名称}}` never breaks UCAS's `\DEGREE` check). When switching to `Postdoctor`, uncomment the postdoctor fields (`schoollogo-opts = {}`, `schoollogo = {中国科学院大学}`, `classid`, `udc`, `orderid`, `subject`, `organization`, `completedate`, `submitdate`, `studydatefrom`, `studydateto`) in `degree/profile.tex`.

### Layout & Language (`manus/main.tex`)

Change the `\documentclass[...]{ucasthesis}` options in `manus/main.tex`:

- `twoside` *(default)* — double-sided eprint (symmetric margins, blank verso pages)
- `oneside` — single-sided eprint (no blank verso pages)
- `print` — double-sided print layout (asymmetric binding margin + hidden link colors)
- `draftversion` — prints `Draft Version (<date>)` on the cover verso
- `scheme=plain` — English / international student mode (sets `\ifstory@chinese` to false so `story.sty`'s `\chapref`, `\figref`, `\tabref`, `\eqnref`, `\algref`, and `\parahead` render in English; if omitting `fronts/abstract-zh`, move `\setcounter{page}{1}\pagenumbering{Roman}` into `fronts/abstract.tex` and set `% dissertation_language: en` in `degree/profile.tex`)

### Fonts

`manus/main.tex` defaults to `fontset=fandol` (TeX Live's bundled Fandol Song/Hei/Kai/Fang) together with `artratex.sty`'s `XITS` + `XITSMath` (`unicode-math`), which compiles identically across macOS and Linux with 100% embedded outline fonts. To switch CJK fonts in `\documentclass[...]{ucasthesis}`:

- `fontset=fandol` *(default, cross-platform TeX Live)*
- `fontset=mac` *(macOS: Songti SC / Heiti SC / Kaiti SC / STFangsong)*
- `fontset=windows` *(Windows: SimSun / SimHei / KaiTi / FangSong)*
- `fontset=adobe` *(Adobe Song/Hei/Kai/Fang OpenType fonts)*

### Bibliography (`bibtex` default vs. `biber`)

`manus/stys/story-ucas.sty` loads `artratex` with `bibtex,numbers,color,math,xlink` before `stys/story` and defers `\bibliographystyle` emission until `\bibliography{...}` is actually invoked, so Day-1 builds never fail on an empty bibliography.

Once you add `manus/bibs/reference.bib` and cite entries in your chapters, uncomment the bibliography block in `\backmatter` of `manus/main.tex`:

```latex
\intotoc*{\cleardoublepage}{\bibname}
\artxifstreq{\artxbib}{bibtex}{%
  \bibliography{bibs/reference}%
}{%
  \printbibliography%
}
```

- **BibTeX (default, GB/T 7714-2015):**
  - `\usepackage[bibtex,numbers,color,xlink]{stys/story-ucas}` — numbered `[1]` (`Biblio/gbt7714-numerical.bst`)
  - `\usepackage[bibtex,super,color,xlink]{stys/story-ucas}` — superscript numbered (`Biblio/gbt7714-numerical.bst`)
  - `\usepackage[bibtex,authoryear,color,xlink]{stys/story-ucas}` — author-year (`Biblio/gbt7714-author-year.bst`)
- **BibLaTeX + Biber (optional switch):**
  Replace `bibtex` with `biber` and register your `.bib` file in the preamble of `manus/main.tex` (`story-ucas.sty` automatically skips `artratex.sty`'s missing sample `Biblio/ref.bib`):
  ```latex
  \usepackage[biber,numbers,color,xlink]{stys/story-ucas}
  \addbibresource{bibs/reference.bib}
  ```
- **Extra `artratex` options:** Pass `list` (`listings` + `algorithm`/`algpseudocode`), `colorlinks` (omit `xlink` to enable blue citation/URL links), `lscape`, `tikz`, `geometry`, or `xhf` to `\usepackage[...]{stys/story-ucas}`.

## `degree/profile.tex` Field Mapping

`\storyloadprofile{../degree/profile}` captures STORY's canonical fields without expanding fragile commands (`\\`, `\&`, `\LaTeX`), restores UCAS native macros, and forwards values to UCAS's lowercase (ZH) and UPPERCASE (EN) commands:

| Source in `degree/profile.tex` | Target in `ucasthesis` | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `\title[mark]{ZH}`, `\TITLE[mark]{EN}` | Line breaks `\\` are kept on covers and stripped from running-header marks |
| `\author{\storylocalized{EN}{ZH}}` | `\author{ZH}`, `\AUTHOR{EN}` | Also sets PDF `Author` metadata via `artratex` |
| `\university{\storylocalized{EN}{ZH}}` | `\school{ZH}`, `\SCHOOL{EN}` | Pre-filled with UCAS (`中国科学院大学`) |
| `\department{\storylocalized{EN}{ZH}}` | `\institute{ZH}`, `\INSTITUTE{EN}` | Supports multi-line `\\` via `\ucaslntotab` (avoid raw ASCII `,` in ZH) |
| `\submissionstatement{}` | Stored in STORY metadata | Kept active for `lint.sh`; UCAS generates the English cover statement from `\DEGREE`/`\DEGREETYPE`/`\MAJOR` |
| `\degree{\storylocalized{EN}{ZH}}` | `\degree{ZH}` | ZH printed after `\degreetype`; EN cover degree level comes from `degree-mode`, not `\degree` |
| `\advisor{\storylocalized{EN}{ZH}}` | `\advisor{ZH}`, `\ADVISOR{EN}` | Supports multi-line `\\` in ZH; override via `advisor`/`advisor*` for title+affiliation or `Supervisor: ...` |
| `\committee{...}` | Stored in STORY metadata | Kept for STORY workflow ledgers (UCAS covers do not print committee lists) |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `\date{ZH}`, `\DATE{EN}` | E.g. `2027~年~6~月` / `June, 2027` |
| `\copyrightyear{...}` | Stored in STORY metadata | Checked by `lint.sh --deposit` (four-digit year required for deposit) |
| `\storyunivsetup{degree-mode = ...}` | `\DEGREE{...}` | `Doctor` *(default)* \| `Master` \| `Bachelor` \| `Postdoctor` |
| `\storyunivsetup{degreetype / degreetype*}` | `\degreetype` / `\DEGREETYPE` | E.g. `工学` / `Engineering`; leave `degreetype` empty if `\degree` already includes it |
| `\storyunivsetup{major / major*}` | `\major` / `\MAJOR` | Discipline / major on Chinese & English covers |
| `\storyunivsetup{confidential = ...}` | `\confidential` | Leave empty for public theses (printed only when non-empty) |
| `\storyunivsetup{schoollogo / schoollogo-opts}` | `\schoollogo[opts]{logo}` | Defaults to `[scale=0.095]{ucas_logo}`; clear `schoollogo-opts` for text logo |
| `\storyunivsetup{keywords / keywords*}` | `\storyucaskeywords` / `\storyucaskeywordsen` | Typeset by `\keywords{...}` / `\KEYWORDS{...}` in `fronts/abstract*.tex` and set as `pdfkeywords` |

## Front & Back Matter Files

- `manus/fronts/abstract-zh.tex` — Chinese abstract (`\intobmk\chapter*{摘\quad 要}`, resets Roman front-matter page numbering, ends with `\keywords{\storyucaskeywords}`)
- `manus/fronts/abstract.tex` — English abstract (`\intobmk\chapter*{Abstract}`, ends with `\KEYWORDS{\storyucaskeywordsen}`)
- `manus/fronts/acknowledgements-zh.tex` — Acknowledgements (`\chapter[致谢]{致\quad 谢}\chaptermark{致\quad 谢}`, placed in `\backmatter`, commented until drafted)
- `manus/backs/a_supporting-material-zh.tex` — Starter appendix (commented in `manus/main.tex` until real supporting material is added)

## `execs/update.sh` Compatibility

`bash execs/update.sh` synchronizes only STORY-managed workflow and harness files (`.agents/`, harness directories, `execs/`, `AGENTS.md`, `docs/mds/story-workflow/`) from upstream `main` and **never** overwrites `manus/`, `degree/`, `TEMPLATE.md`, `README.md`, or `README.zh-CN.md`. You can pull upstream STORY workflow improvements at any time without disturbing the UCAS template layer.
