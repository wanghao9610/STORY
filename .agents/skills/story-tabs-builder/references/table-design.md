# Thesis Table Design & LaTeX Craft

This reference defines the visual and LaTeX typesetting standards for STORY thesis tables (`manus/tabs/<owner>_<slug>.tex`). Load it on demand during `story-tabs-builder` authoring, restyling, and visual verification.

## Institutional Precedence (`degree/requirements.md`)

**`degree/requirements.md` strictly overrides every styling default in this guide.**

- Before selecting Banded vs. Open styling, read `degree/requirements.md` and `notes/style.md` `## Visual` (`table style (main)` and `table style (appendix)`).
- Many universities (especially Chinese graduate schools and strict institutional thesis formats) mandate monochrome **three-line tables (三线表 — top rule, header midrule, bottom rule, zero shading, zero vertical rules)**. Whenever `degree/requirements.md` requires monochrome three-line tables, **Open monochrome `booktabs` strictly wins** — never apply `\rowcolor` bands or colored in-cell bars.
- Every quantitative or comparative row still requires a `% src: mates/<path>#<anchor>` comment (conventions §2) and `\todo{...}` for missing values. Restyling a table may **never** change a single digit, unit, or rounding decision.

## Core Table Typography & Structure

1. **Thesis body typeface only:** Tables inherit the manuscript's body font — never introduce figure display typefaces. Establish hierarchy through bold, italic, small capitals, spacing, and alignment at a uniform type size throughout the table.
2. **Horizontal rules only:** Use `booktabs` (`\toprule`, `\midrule`, `\cmidrule`, `\bottomrule`) — heavier outer rules, thinner inner rules. Never use vertical rules (`|`) and never frame every cell.
3. **Comparison-first structure:** Place directly compared values adjacent to each other, align decimals/units consistently (stating units once in headers), group related rows cleanly, and separate summary/average rows from individual entries.
4. **Fit the thesis width structurally:** If a table is too wide for `\textwidth`, redesign columns, stack multi-line headers, abbreviate repeated words into headers, or rotate only if `degree/requirements.md` permits — **never** crush the whole table with `\resizebox` or `\scalebox`.
5. **Best & second-best emphasis:** Bold the best value (`\textbf{...}`) and optionally underline the second-best (`\underline{...}`) only when the rule is stated explicitly in the caption and computed from the same verified `mates/` evidence.
6. **Prohibited habits:** No middle-dot (`·`) separators, no icons, no decorative gradients, no rounded frames or drop shadows, no long prose paragraphs inside cells, and no dark heavy fills.

## Two Established Styles

### 1. Open Style (Mandatory for Monochrome 三线表 & Default for `manus/backs/` Appendices)

Pure `booktabs` with flush outer edges (`@{}`), zero color shading, and clean group headings:

```tex
\begin{table}[htbp]
  \tablestyle{6pt}{1.15}
  \caption{Summary of ablation results across evaluation splits. Best scores are in bold.}
  \label{tab:ablation-open}
  \begin{tabular}{@{}lrrr@{}}
    \toprule
    Variant & Acc. (\%) $\uparrow$ & F1 (\%) $\uparrow$ & Latency (ms) $\downarrow$ \\
    \midrule
    \multicolumn{4}{@{}l@{}}{\textbf{Dataset A}} \\
    \cmidrule(l{0pt}r{0pt}){1-4}
    Baseline & 81.2 & 79.4 & 14.2 \\ % src: mates/proj-a/results.csv#variant=base-a
    Proposed & \textbf{85.6} & \textbf{84.1} & \textbf{11.8} \\ % src: mates/proj-a/results.csv#variant=ours-a
    \addlinespace[3pt]
    \multicolumn{4}{@{}l@{}}{\textbf{Dataset B}} \\
    \cmidrule(l{0pt}r{0pt}){1-4}
    Baseline & 76.0 & 74.8 & 15.0 \\ % src: mates/proj-a/results.csv#variant=base-b
    Proposed & \textbf{80.3} & \textbf{79.2} & \textbf{12.1} \\ % src: mates/proj-a/results.csv#variant=ours-b
    \bottomrule
  \end{tabular}
\end{table}
```

- **Multi-page appendix tables (`manus/backs/[a-z]_*`):** Use `longtable` (loaded in the entry point when needed) with `\endfirsthead`, `\endhead`, `\endfoot`, and `\endlastfoot` so column headers repeat cleanly on continuation pages without splitting a table across floats manually.

### 2. Banded Style (Main Chapters When Permitted by `degree/requirements.md`)

Uses `story.sty`'s guarded `booktabs`, `colortbl`, `\tablestyle{sep}{stretch}`, fixed-width column types (`x{pt}` centered, `y{pt}` ragged-right, `z{pt}` ragged-left, `P{len}`, `Y`), and soft row highlights (`LightYellow`, `LightGreen`, `LightRed`, `LightCyan`, `LightBlue`, `LightIndigo`, `LightGray`) — or custom pale tints derived from `notes/style.md` `### Palette`.

**Exact Banded LaTeX rules (prevents gaps and band overhang):**
1. Set `\setlength{\aboverulesep}{0pt}\setlength{\belowrulesep}{0pt}` **inside** the `table` environment so tinted rows meet `\toprule`, `\midrule`, and `\bottomrule` cleanly with zero white gaps.
2. **Omit `@{}` flush edge trims** when using `\rowcolor` (otherwise row tint overhangs the left/right edges).
3. Put explicit vertical struts — top strut `\rule{0pt}{1.12em}` and bottom strut `\rule[-0.42em]{0pt}{0pt}` — in **plain value cells** of header and rule-adjacent rows so rules never crowd ascenders or descenders. **Never** place struts inside `\multicolumn` (TeX skips them) or `m{...}` columns (shifts row baseline).
4. Restart the alternating pale band freshly under each group heading; multi-row entries that represent one logical result share a single band. Separate summary/average rows with a light rule and gentle highlight tint.

```tex
\begin{table}[htbp]
  \tablestyle{5pt}{1.18}
  \setlength{\aboverulesep}{0pt}
  \setlength{\belowrulesep}{0pt}
  \caption{Main comparison against baselines on Benchmark X (mean over five seeds). Best values are bold.}
  \label{tab:main-banded}
  \begin{tabular}{lrrr}
    \toprule
    \rowcolor{LightBlue}
    Method & Score $\uparrow$\rule{0pt}{1.12em}\rule[-0.42em]{0pt}{0pt} & Recall (\%) $\uparrow$ & Params (M) $\downarrow$ \\
    \midrule
    Baseline A & 0.742\rule{0pt}{1.05em} & 71.8 & 42.1 \\ % src: mates/proj-a/main.csv#method=base-a
    \rowcolor{LightGray}
    Baseline B & 0.768 & 74.3 & 48.0 \\ % src: mates/proj-a/main.csv#method=base-b
    \midrule
    \rowcolor{LightCyan}
    \textbf{Proposed} & \textbf{0.819}\rule{0pt}{1.05em}\rule[-0.42em]{0pt}{0pt} & \textbf{79.6} & \textbf{38.4} \\ % src: mates/proj-a/main.csv#method=ours
    \bottomrule
  \end{tabular}
\end{table}
```

## In-Cell Micro-Visuals (When Color Is Permitted)

When a table's main comparison benefits from instant visual scanning (and `degree/requirements.md` allows color):

- **Proportional inline bars:** Place adjacent `\textcolor{BarPrimary}{\rule{W}{H}}\textcolor{BarTrack}{\rule{W_rem}{H}}` segments in an `l` column using one shared full bar width across all rows and stating the scale (e.g., `0–100%`) in the column header. Bars **accompany** numeric values and never replace them.
- **Entity color chips:** To link table rows directly to the figure palette in `notes/style.md` `### Palette`, prefix the method name with a crisp chip of **`0.55em × 3pt`** (`\textcolor{OursColor}{\rule[0.15ex]{0.55em}{3pt}}\hspace{0.4em}`). Avoid thin single-point rules before row names, which read like list dashes.

## LaTeX Table Pitfall Checklist

Check every table against these common defects before finishing:

- **Stacked headers:** Stack multi-word column headers cleanly (e.g., via `\shortstack` or `tabular`) rather than hyphenating them; factor any repeated prefix word out of column cells into the header.
- **Hidden `\multicolumn` widening:** A `\multicolumn{1}{c}{...}` header wider than its underlying `p{...}` column silently widens the table and shrinks adjacent `tabularx` `X` columns — inspect the rendered PDF width.
- **Negative `\multirow`:** `\multirow[t]{-n}{*}{...}` centers a label cleanly across `n` banded rows (avoiding background-tint clipping over the label); a three-line cell inside two rows may emit a harmless overfull vbox.
- **Baseline shifts from struts:** Never place `\rule` struts inside an `m{...}` column — put them in the first ordinary `l`/`r`/`c` value cell.
- **TikZ symbols in cells:** TikZ bounding boxes exclude stroke widths; if placing small geometric markers in a cell, use filled shapes without strokes.
- **Float placement & blank lines:** Avoid `[p]` unless the table truly requires a dedicated page; when relocating a table float out of running text, remove extra blank lines that would split one paragraph in two.
- **Regeneration discipline:** If a table is generated from a script, keep layout adjustments (such as `\vspace` or `\tablestyle`) in the generator or maintain the `.tex` directly with cell-by-cell numeric parity checks against `mates/`.

## Visual Preview Verification (`fig_render.pl`)

Before marking a table `ready`, verify its exact rendered geometry and line breaks without mutating the manuscript:

```bash
# 1. Tight-cropped standalone table preview (3x PNG + exact pt PDF dimensions)
#    Pass --main manus/main-zh.tex for Chinese theses (uses XeLaTeX automatically)
perl .agents/skills/story-figs-designer/scripts/fig_render.pl table \
  manus/tabs/04_main-results.tex \
  wkdrs/figs_studio/04_main-results/table.pdf \
  --width 418.25 \
  --main manus/main.tex \
  --scale 3

# 2. Optional fast chapter-scoped on-page context preview
perl .agents/skills/story-figs-designer/scripts/fig_render.pl onpage \
  manus/tabs/04_main-results.tex \
  wkdrs/figs_studio/04_main-results/onpage.png \
  --label tab:main-results \
  --chapter manus/chaps/04_results.tex
```

Inspect the rendered PNG for overfull `\hbox` spills, header crowding, band/rule gaps, decimal alignment, and CJK line breaks, then run `bash execs/run.sh` and `bash execs/scpts/lint.sh --no-build`.
