# HUST Thesis Template Adaptation (`hust` Branch)

This branch adapts [STORY](README.md) to the **Huazhong University of Science and Technology (华中科技大学, HUST)** graduate thesis LaTeX class (`hustthesis` v2, built into TeX Live 2025).

## Upstream Provenance & Licensing

- **Class**: `hustthesis` v2.0.0 (`2025-02-27`), distributed via CTAN and TeX Live 2025 (`\documentclass[type=doctor]{hustthesis}`).
- **Upstream**: <https://github.com/hust-latex/hustthesis> · <https://ctan.org/pkg/hustthesis>
- **License**: LPPL 1.3c. In accordance with LPPL 1.3c and STORY's CTAN/TeX Live policy, `hustthesis.cls`, `hustthesis-d.def`, `hustthesis-m.def`, `hust-title.pdf`, and `hustthesis.{bbx,cbx}` are **not vendored**; they are loaded directly from TeX Live (`tlmgr install hustthesis` if missing).
- **STORY adapter**: [manus/stys/story-hust.sty](manus/stys/story-hust.sty) bridges STORY's canonical `degree/profile.tex` and authoring layer ([manus/stys/story.sty](manus/stys/story.sty)) to `hustthesis` without modifying upstream class files.

## Supported Degree Levels

| Degree level | `hustthesis` class option | Notes |
| --- | --- | --- |
| Doctoral (博士学位论文, default) | `\documentclass[type=doctor]{hustthesis}` | Generates Chinese cover, doctoral defense committee page (`答辩委员会`), English cover, and originality/copyright declaration (`独创性声明` / `学位论文版权使用授权书`). |
| Master (硕士学位论文) | `\documentclass[type=master]{hustthesis}` | Generates Chinese cover, English cover, and originality/copyright declaration (omits doctoral committee page unless `\makecommittee` is called manually). |
| **Undergraduate (本科)** | **Not supported by `hustthesis` v2** | Upstream `hustthesis` v2 supports only Science & Engineering master's and doctoral theses in Chinese (v1.x undergraduate support was not carried over to the LaTeX3 v2 rewrite). For HUST undergraduate theses, use a dedicated undergraduate template or STORY's generic `main` branch. |

Note that `hustthesis` v2 uses key-value `type=doctor` / `type=master` (not bare `doctor` / `master`). Academic vs. professional degree track is set in `degree/profile.tex` via `degree = {academic}` or `degree = {professional}` inside `\storyunivsetup{...}`.

## Building, Fonts, and Class Options

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

- **Engine**: XeLaTeX (`% !TeX program = xelatex` and `% !LW recipe = XeLaTeX` in `manus/main.tex`; LuaLaTeX is also supported by upstream `hustthesis`).
- **Fonts**: `hustthesis` auto-detects the platform fontset (`win` on Windows, `macoffice` on macOS with Microsoft Word fonts, `mac` on macOS without Microsoft Word fonts, `fandol` on Linux). Override explicitly if needed:
  ```latex
  \documentclass[type=doctor,fontset=fandol]{hustthesis} % fandol | mac | macoffice | win
  ```
- **Other class options**: `anonymous=true` (blind-review mode hiding `author`, `student_id`, `supervisor`, `author_en`, `supervisor_en`), `draft=true` (draft mode; disallowed at deposit).
- **Missing glyph guard**: Upstream `hustthesis-{d,m}.def` places literal `□` (U+25A1) in the copyright authorization block, which is missing from TeX Gyre Termes under `fontset=fandol` and `fontset=mac`. `story-hust.sty` overrides the `decl/authsecr` component instance to use `hustthesis`'s own vector checkbox `\c__hust_emptybox_tl` (`\usym{2610}`), ensuring zero `Missing character:` warnings across every fontset.

## Bibliography Backend

1. **Default — BibTeX + `gbt7714` (`gbt7714-numerical`)**:
   - `manus/main.tex` skips `biblatex` pre-class (`\@namedef{ver@biblatex.sty}{...}`) and `story-hust.sty` automatically loads `gbt7714` with `\renewcommand{\bibsection}{\chapter**{\bibname}}` (matching HUST's unnumbered TOC-included bibliography chapter style).
   - Why default to BibTeX: works reliably across all TeX Live installations (including macOS Darwin 27 arm64 hosts where TeX Live 2025's universal `biber` binary fails on `lipo -extract_family`), produces clean GB/T 7714-2015 superscript numerical citations and EN+ZH entries, and ensures Day-1 builds with no `.bib` citations never fail on empty `biber` runs.
   - To enable once `manus/bibs/reference.bib` has entries and the thesis cites them, uncomment in `manus/main.tex`:
     ```latex
     \bibliographystyle{gbt7714-numerical}
     \bibliography{bibs/reference}
     ```
2. **Optional — Native `hustthesis` `biblatex` + `biber` (`style=hustthesis`)**:
   - On hosts with a working `biber` binary, comment out the `\makeatletter\@namedef{ver@biblatex.sty}...\makeatother` line at the top of `manus/main.tex`, keep `\bibliographystyle` / `\bibliography` commented, and uncomment `\addbibresource{bibs/reference.bib}` and `\printbibliography`.
   - When `biblatex` is active, `story-hust.sty` automatically skips `gbt7714` and suppresses empty Day-1 `.bcf` triggers whenever no `\addbibresource` has been declared.

## Metadata Mapping (`degree/profile.tex` -> `\hustsetup`)

`manus/main.tex` calls `\storyloadprofile{../degree/profile}`, which captures STORY's standard 1-argument fields without expanding fragile commands (`\\`, `\&`, `\LaTeX`, `\quad`), restores native commands, merges HUST-specific fields from `\storyunivsetup{...}`, and forwards them to `\hustsetup{info = {...}}`:

| STORY / `\storyunivsetup` field | `hustthesis` key | Behavior & fallback |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `info/title*`, `info/title` | Multi-line `\\` and fragile commands preserved verbatim; also sets PDF `pdftitle`. |
| `\author{\storylocalized{EN}{ZH}}` | `info/author*`, `info/author` | HUST convention: uppercase family name first in English (`ZHANG San`); sets PDF `pdfauthor`. |
| `\department{\storylocalized{EN}{ZH}}` | Fallback for `info/major*`, `info/major` | Used on cover (`学科专业` / `Major`) whenever `major` / `major*` in `\storyunivsetup` is empty. |
| `\degree{\storylocalized{EN}{ZH}}` | Fallback for `info/degree*` | Leading `Doctor of ` / `Master of ` is stripped automatically when `degree*` is empty so the English cover does not duplicate `Doctor of`. |
| `\advisor{\storylocalized{EN}{ZH}}` | `info/supervisor*`, `info/supervisor` | Combined with `supervisor-title` (`姓名\quad 职称`) / `supervisor-title*` (`Prof.~Name`) when set; overridden by explicit `supervisor` / `supervisor*`. |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `info/date` or direct ZH/EN date | ISO `YYYY-MM-DD` (here or in `date`) is formatted by `hustthesis` (`YYYY 年 MM 月 DD 日` / `Month, YYYY`); free-form bilingual dates (`May 2027` / `2027年5月`) are passed safely without triggering `hustthesis`'s ISO date parser error. |
| `\submissionstatement{}` | Native `hustthesis-{d,m}.def` | Keep empty; `hustthesis` prints HUST's official English submission statement automatically. |
| `degree` (alias `degree-type`) | `info/degree` | `academic` (学术型, default) or `professional` (专业型). |
| `degree*` (alias `degree-en`) | `info/degree*` | English discipline (e.g., `Engineering`, `Philosophy`, `Science`). |
| `major` / `major*` | `info/major` / `info/major*` | Confirmed Chinese & English major names. |
| `student-id`, `school-id`, `clc`, `secret` (alias `secret-level`) | `info/student-id`, `info/school-id`, `info/clc`, `info/secret` | Upper cover identifier lines; `school-id` defaults to HUST's `10487` when empty. |
| `committee` | `info/committee` | Comma-separated list of at least 3 rows (`姓名 & 职称 & 单位`, first row = chair); empty keeps `hustthesis`'s 7 blank rows. |
| `udc`, `keywords`, `keywords*` | Stored metadata / PDF `pdfkeywords` | `udc` is retained for institutional records (`hustthesis` v2 cover does not print UDC); `keywords` populates PDF `pdfkeywords` (abstract body keywords live in `manus/fronts/abstract*.tex`). |

## Manuscript Structure

- **Covers & declarations**: `\maketitle` automatically outputs the Chinese cover (with built-in `hust-title.pdf`), doctoral defense committee page (`type=doctor`), English cover, and originality + copyright authorization declarations. No separate `fronts/declaration*.tex` files are needed.
- **Front matter (`\frontmatter`)**: `manus/fronts/abstract-zh.tex` (`abstract` environment + `\keywords{...}`), `manus/fronts/abstract.tex` (`abstract*` environment + `\keywords*{...}`), and `\tableofcontents`. Replace English abstract keywords with comma-separated terms once confirmed.
- **Main matter (`\mainmatter`)**: Add confirmed chapters as `manus/chaps/<nn>_<slug>.tex`. All STORY authoring helpers from `stys/story.sty` (`\parahead`, `\chapref`, `\figref`, `\tabref`, `\eqnref`, `\appref`, `\algref`, `\cmark`, `\xmark`, `\tablestyle`, `x`/`y`/`z`/`P`/`Y` column types, `Light*` tints, `\todo`) work natively in Chinese mode.
- **Back matter (`\backmatter`) & Appendices (`\appendix`)**: Following `hustthesis` v2 conventions, `\backmatter` holds `manus/fronts/acknowledgements-zh.tex` (`acknowledgements` environment) and the bibliography, followed by `\appendix` with `manus/backs/a_supporting-material-zh.tex` (commented out until real supporting material is added).
