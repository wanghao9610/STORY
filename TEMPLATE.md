# Nanjing University (`nju`) Thesis Template Adaptation

This branch adapts **STORY** to Nanjing University's LaTeX thesis class [`njuthesis`](https://github.com/nju-lug/NJUThesis) while keeping STORY's workflow skills, provenance ledgers, build/lint scripts, and authoring macros intact.

## Upstream Template & License

| Item | Details |
| --- | --- |
| Institution | Nanjing University (南京大学) |
| Document class | `njuthesis` (CTAN / TeX Live 2025 built-in, v1.4.2) |
| Visual identity package | `njuvisual` (CTAN / TeX Live 2025 built-in, v0.3.0 — renders NJU emblem and calligraphy name via TikZ) |
| Upstream repository | <https://github.com/nju-lug/NJUThesis> |
| License | LaTeX Project Public License (LPPL) 1.3c |
| Vendoring policy | **Not vendored.** `njuthesis.cls`, `njuthesis-*.def`, and `njuvisual.sty` are loaded directly from your TeX Live 2025 (or newer) installation to respect LPPL 1.3c and stay synchronized with `tlmgr`. |

## Quick Start

```bash
# 1. Build the thesis (auto-selects xelatex from % !TeX program = xelatex in manus/main.tex)
bash execs/run.sh

# 2. Lint the build and repository metadata
bash execs/scpts/lint.sh --no-build
```

The built PDF is written out-of-tree to `wkdrs/builds/main.pdf`. On a fresh clone (Day 1), `bash execs/run.sh` succeeds with zero errors and 100% embedded OpenType fonts, and `bash execs/scpts/lint.sh --no-build` exits `0` with only the expected unconfirmed-profile warnings (`degree_level`, `dissertation_language`, starter title-page placeholders, and `degree/requirements.md` rows).

## Degree, Mode, and Layout Switching (`manus/main.tex`)

Default class invocation in `manus/main.tex`:

```latex
\documentclass[type=doctor,decl-page=true,biblatex=false,fontset=fandol]{njuthesis}
```

Common options (all documented as commented examples in `manus/main.tex`):

- **Degree type (`type=...`):**
  - `type=doctor` (default) — doctoral dissertation (`njuthesis-graduate.def`)
  - `type=master` — master's thesis (`njuthesis-graduate.def`)
  - `type=bachelor` — undergraduate thesis (`njuthesis-undergraduate.def`)
  - `type=postdoc` — postdoctoral research report (`njuthesis-postdoctoral.def`)
  - Keep `% degree_level:` in `degree/profile.tex` (`bachelor` | `master` | `doctoral`) aligned with your confirmed degree level.
- **Academic vs. professional graduate degree (`degree=...`):**
  - `degree=academic` (default) — 学术学位
  - `degree=professional` — 专业学位 (set `major = {封面专业学位类别(领域), 摘要专业}` in `\storyunivsetup{...}` when the cover and abstract page labels differ)
- **Declaration pages (`decl-page=...`):**
  - `decl-page=true` (enabled by default) generates NJU's built-in originality declaration (`南京大学学位论文原创性声明` / undergraduate `诚信承诺书`) after the cover and, for graduate theses, appends `学位论文出版授权书` at the end of the document.
  - Set `decl-page=false` if you omit declaration pages or insert signed scans via `pdfpages`.
- **Blind review (`anonymous`):**
  - Add `anonymous` to `\documentclass[...]{njuthesis}` to mask author, supervisor, student ID, committee, declaration pages, and acknowledgement body.
  - Uncomment `\njusetup[anonymous-mode]{no-nju=true}` in `manus/main.tex` if your review also requires hiding the NJU emblem, university name, and school code `10284`.
- **National Library cover (`nl-cover=true`):**
  - Graduate-only option replacing the standard cover with the National Library cover (populate `confer-date`, `bottom-date`, and `supervisor-contact` in `\storyunivsetup{...}`).
- **Two-sided vs. single-sided (`twoside` | `oneside`):**
  - `njuthesis` defaults to `twoside` (matching print submission). Add `oneside` for a continuous electronic copy without blank verso pages.
- **Faster cover compilation (optional):**
  - By default `njuthesis` loads `njuvisual` to draw the NJU emblem and calligraphy name via TikZ (zero external image files required). To use local vector/raster assets instead, set `\njusetup[image]{nju-emblem={<file>}, nju-name={<file>}}`.

## Font Configuration

`manus/main.tex` defaults to `fontset=fandol` (Fandol Song/Hei/Kai/Fang + TeX Gyre Termes/Heros/Cursor + XITS Math via `unicode-math`) so builds are reproducible across macOS, Linux, Windows, and CI with zero system-font dependencies and 100% embedded OpenType fonts.

Override `fontset=` (or fine-grained `cjk-font=`, `latin-font=`, `math-font=`) in `\documentclass[...]{njuthesis}` when desired:

- `fontset=fandol` — default cross-platform TeX Live fonts (macOS / Linux / Windows)
- `fontset=mac` — macOS system CJK fonts (Songti SC / Heiti SC / Kaiti SC / STFangsong)
- `fontset=macoffice` — Microsoft Office for Mac fonts (SimSun / SimHei / KaiTi / FangSong / Times New Roman)
- `fontset=win` — Windows system fonts (SimSun / SimHei / KaiTi / FangSong / Times New Roman)
- `cjk-font=noto` | `source` | `founder` — Noto / Source Han / Founder CJK sets
- `font-path={<dir>}` — optional directory containing `STZHONGS.TTF` (华文中宋, used on the graduate cover type line; when absent, `njuthesis` falls back cleanly to Songti with an informational warning)

## Bibliography Backend Switching

### Default: BibTeX + `gbt7714` (`biblatex=false`)

`manus/main.tex` defaults to `biblatex=false`. When `biblatex=false` is active, `manus/stys/story-nju.sty` automatically loads `gbt7714` (built into TeX Live 2025) and aligns `\bibsection` with `\njuchapter{\bibname}` (centered unnumbered chapter, TOC entry, PDF bookmark, and running header). This keeps Day-1 builds free of empty-bibliography errors and avoids TeX Live 2025's macOS universal-`biber` `lipo` failure.

Once `manus/bibs/reference.bib` has entries and the manuscript cites them (`\cite{...}`), uncomment these two lines in `manus/main.tex`:

```latex
\bibliographystyle{gbt7714-numerical}   % GB/T 7714-2015 顺序编码制（著者-出版年制可改为 gbt7714-author-year）
\bibliography{bibs/reference}
```

### Optional: Native `njuthesis` `biblatex` + `biber`

`njuthesis` natively integrates `biblatex` + `biber` (`biblatex-gb7714-2015`) and provides `\njupaperlist` for annotated publication lists. To switch to it (requires a working `biber` binary on your machine):

1. Remove `biblatex=false` from `\documentclass[...]{njuthesis}` in `manus/main.tex` (`story-nju.sty` then skips loading `gbt7714`).
2. Keep `\bibliographystyle` and `\bibliography` commented out.
3. Uncomment `\addbibresource{bibs/reference.bib}` (and optionally `\njusetup[bib]{style=numeric|author-year}`) in the preamble and `\printbibliography` in `\backmatter`.

## Metadata Mapping (`degree/profile.tex` & `stys/story-nju.sty`)

`degree/profile.tex` remains the single source of truth for both STORY's deterministic linter (`execs/scpts/lint.sh`) and `njuthesis`'s cover, abstract headers, declaration table, and PDF metadata. `manus/main.tex` loads it via `\storyloadprofile{../degree/profile}`, which extracts the raw English and Chinese token lists from `\storylocalized{EN}{ZH}` **without expanding fragile commands** (`\\`, `\&`, `\LaTeX`, etc.), restores native LaTeX commands, and forwards all fields via `\njusetup[info]{...}`.

### Standard STORY Fields

| STORY macro in `degree/profile.tex` | Mapped `njuthesis` `info` key(s) | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `title*`, `title` | Supports manual `\\` line breaks on cover; stripped automatically on abstract/PDF metadata. |
| `\author{\storylocalized{EN}{ZH}}` | `author*`, `author` | Populates cover, abstract headers, and PDF `Author`. |
| `\university{...}` | *(captured; built-in NJU identity)* | Pre-filled as `\storylocalized{Nanjing University}{南京大学}`. |
| `\department{\storylocalized{EN}{ZH}}` | `department*`, `department` | Used on English cover, undergraduate cover, and graduate authorization table. |
| `\submissionstatement{}` | *(captured; built-in NJU cover text)* | Kept empty (`\submissionstatement{}`) so `lint.sh` sees it active without a placeholder warning. |
| `\degree{\storylocalized{EN}{ZH}}` | `degree*`, `degree` | Populates English cover degree name and NL cover degree level; must match `% degree_level:`. |
| `\advisor{\storylocalized{EN}{ZH}}` | `supervisor*`, `supervisor` | Chinese `\advisor` is paired with `supervisor-title` from `\storyunivsetup{...}` into `supervisor = {姓名, 职称}` unless it already contains a comma or `supervisor` is overridden explicitly. |
| `\committee{}` | *(captured)* | NJU separates committee chair and reviewers via `chairman` and `reviewer` in `\storyunivsetup{...}`. |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `submit-date` | ISO `YYYY-MM-DD` dates pass through `njuthesis`'s native bilingual date formatter; non-ISO strings (e.g. `\storylocalized{May 2027}{2027年5月}`) populate cover dates directly without triggering `njuthesis`'s hyphen-delimited parser. Explicit `submit-date` in `\storyunivsetup{...}` always takes precedence. |
| `\copyrightyear{...}` | *(captured)* | Keep `\the\year` while drafting; set a confirmed four-digit year before Deposit Gate 7. |

### NJU-Specific Fields in `\storyunivsetup{...}`

Appended at the bottom of `degree/profile.tex` (and also callable later in `manus/main.tex`):

- `student-id`, `grade`, `major`, `major*`, `field`, `field*`
- `supervisor-title` (bridge convenience key combined with Chinese `\advisor`), `supervisor`, `supervisor*`, `supervisor-ii`, `supervisor-ii*`
- `keywords`, `keywords*` (comma-separated lists rendered automatically at the end of `abstract` and `abstract*` in `manus/fronts/abstract-zh.tex` and `manus/fronts/abstract.tex`)
- `clc`, `udc`, `secret-level`, `school-code` (defaults to `10284`)
- `submit-date`, `defend-date`, `confer-date`, `bottom-date` (ISO `YYYY-MM-DD`, or empty `{}` for blank underlined date lines)
- `chairman`, `reviewer` (comma-separated list), `email`, `supervisor-contact`
- Scoped `njuthesis` keys containing `/` (e.g. `abstract/title-style = natural`, `math/style = ISO`, `anonymous-mode/no-nju = true`) are forwarded automatically to `\njusetup{...}`.

## Authoring Layer Compatibility

`manus/stys/story-nju.sty` loads `manus/stys/story.sty` cleanly alongside `njuthesis`:

- `manus/stys/story.sty` guards `amssymb` when `unicode-math` is active, preventing `njuthesis`'s `unicode-math` conflict warnings.
- All STORY authoring macros work seamlessly: `\todo`, `\parahead`, `\headbf`, `\cmark`/`\xmark`, `\chapref`/`\figref`/`\tabref`/`\eqnref`/`\appref` (backed by `njuthesis`'s Chinese `cleveref` setup), `\algref`, `\tablestyle`, column types `x`/`y`/`z`/`Y`/`P`, `Light*` row tints, and `\graphicspath{{figs/srcs/}}`.
- Front-matter starters use native `njuthesis` environments (`abstract`, `abstract*`, `acknowledgement`) while retaining STORY's placeholder strings checked by Deposit Gate 7.

## Compatibility with `execs/update.sh`

This branch does not modify any STORY-managed workflow, harness, or script files (`.agents/`, `.agy/`, `.claude/`, `.codex/`, `.cursor/`, `.devin/`, `.dsh/`, `.kimi-code/`, `.pi/`, `.qwen/`, `execs/`, `AGENTS.md`, `docs/mds/story-workflow/`). Running `bash execs/update.sh` against upstream STORY `main` updates skills, hooks, and scripts cleanly while leaving `manus/`, `degree/`, and `TEMPLATE.md` untouched.
