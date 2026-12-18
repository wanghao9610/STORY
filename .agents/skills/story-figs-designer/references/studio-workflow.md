# Figure Studio Workflow (`explore`, `refine`, `proof`, and `harmonize`)

Single-pass authoring remains the fast default for routine and back-matter plots. Load this reference on demand when the author invokes `story-figs-designer` in an explicit studio mode: `explore FIGURE`, `refine FIGURE`, `proof FIGURE`, or `harmonize FIGURE`.

All exploratory drafts, contact sheets, turn snapshots, and proofreading diffs live inside git-ignored **`wkdrs/figs_studio/<owner>_<slug>/`** so tracked `manus/figs/` and `manus/figs/srcs/` stay completely clean until the author approves promotion.

## Studio Directory Layout (`wkdrs/figs_studio/<owner>_<slug>/`)

```text
wkdrs/figs_studio/<owner>_<slug>/
├── studio.yml          # Figure ID, owner chapter path, width/height pt, floor pt, mode, mates/ list
├── author.md           # Verbatim dated author remarks (never paraphrased into rigid numeric rules)
├── given/              # Optional screenshots or sketches supplied by the author
├── 1/ ... 4/           # Isolated candidate folders (source, picture.pdf, picture.png, caption.tex, states/<turn>/)
├── sheet.png           # Neutral side-by-side contact sheet built via fig_render.pl grid
└── before-after.png    # Side-by-side comparison sheet after refine or proof corrections
```

**Standing author-feedback rules:**
- **Never steer or recommend a candidate** when showing `sheet.png`. Present each candidate neutrally with its number and a one-line factual description of what it shows; the author alone judges visual quality.
- **Record verbatim remarks** in `author.md` with date and candidate number. Never convert an author's remark on one picture into a general mechanical rule or numeric quota.
- **Praise is relative:** "good" means a direction to continue refining, not final acceptance. Once a direction is picked, refine it instead of starting unrelated new layouts.

## Mode 1: `explore FIGURE` (Parallel Multi-Candidate Exploration)

Best suited for **flagship thesis figures** (Ch. 1 research-arc/roadmap, doctoral cross-study synthesis, core method overview) and key chapter result figures.

1. **Prepare scoped context:** Measure target width via `fig_render.pl measure` (or read `notes/style.md` `## Visual`), create `wkdrs/figs_studio/<owner>_<slug>/studio.yml`, and extract the owning chapter's text with any existing draft of this float removed so candidates are not anchored to an old weak drawing.
2. **Fan out 2–4 isolated native subagents** (or execute sequentially in isolated candidate folders when the active host exposes no parallel subagent capability). Each candidate subagent writes **only** inside its assigned `wkdrs/figs_studio/<owner>_<slug>/<n>/` directory and receives:
   - The figure brief from `notes/outline.md`, relevant thesis framing from `notes/story.md`, `notes/notation.md`, `notes/style.md` `## Visual`, `author.md` (if present), and the fingerprinted `mates/` evidence files.
   - **For flagship figures:** assign distinct visual reference entries from `notes/style.md` `### Visual references` (`mates/manual/...`), one per candidate where available, to explore visibly different compositions at the same craft bar.
   - **For chapter result figures:** assign the Primary form to candidate `1` (and `3` if 4 candidates) and the Backup form to candidate `2` (and `4`) from `notes/style.md` `### Display plan`, with no reference images so the data drives composition.
   - Instruct each candidate to produce an editable source (`.html`, `.py`, or `.tex`), render `picture.pdf` + 3× `picture.png`, write a concise `caption.tex`, and pass `fig_check.pl` before finishing.
3. **Assemble neutral contact sheet:**
   ```bash
   perl .agents/skills/story-figs-designer/scripts/fig_render.pl grid \
     wkdrs/figs_studio/03_arch/sheet.png \
     1=wkdrs/figs_studio/03_arch/1/picture.png \
     2=wkdrs/figs_studio/03_arch/2/picture.png \
     3=wkdrs/figs_studio/03_arch/3/picture.png \
     4=wkdrs/figs_studio/03_arch/4/picture.png \
     --per-row 2
   ```
4. **Show and record:** Present `sheet.png` and individual candidate PNGs neutrally, ask which candidate (if any) to refine, and append the author's verbatim response to `author.md`.

## Mode 2: `refine FIGURE` (Structured Iterative Refinement)

Before every refinement pass on a candidate `<n>`, copy its current source, `picture.pdf`, `picture.png`, and `caption.tex` into `wkdrs/figs_studio/<owner>_<slug>/<n>/states/<turn>/`. To roll back to an earlier turn (`--back <k>`), restore `states/<k>/` into `<n>/` before applying new instructions.

Choose the sub-pattern matching the author's feedback:

1. **Targeted edit (specific author request):** Apply only the requested adjustments (and any image placed in `given/`), preserve layout and verified values, re-render, run `fig_check.pl`, and assemble `before-after.png` via `fig_render.pl grid Before=<prev.png> After=<new.png>`.
2. **3-way parallel elevation (direction approved, wants higher craft):** Launch 3 parallel subagents taking over the picked candidate (keeping its content and core structure) with three distinct improvement lenses:
   - **Elevation A — Colour:** richer tonal depth, cleaner figure/ground contrast, harmonious primary/secondary hierarchy.
   - **Elevation B — Layers & structure:** clearer grouping, quiet grounds, fine dividers, tighter visual flow and alignment.
   - **Elevation C — Density & detail:** more informative underlying data detail, tighter margins, crisp arrow/callout micro-polish.
   Assemble a 4-way contact sheet (`Current` + `A` + `B` + `C`) with `fig_render.pl grid` and let the author choose without bias.
3. **4-way `--colours` palette re-skin (layout approved, colors rejected):** Launch 4 parallel subagents designing 4 visibly distinct complete color schemes (grounds, headers, primary data, secondary data, accents, and ink together) while keeping layout, content, and typefaces fixed. **Hard rule:** never swap semantic entity colors already locked in the thesis's flagship figure (entity A and entity B keep consistent identities). Present all 4 in a 2×2 `sheet.png`.
4. **`propose` (author wants concrete suggestions before drawing):** Inspect the current 3× PNG region by region and return **at most 6 concrete refinements**, stating for each: *(1) region, (2) current state, (3) proposed replacement*. Draw nothing until the author selects which proposals to apply.

If the author remains dissatisfied after a full refinement round because of chart type, span, or message rather than execution, return to `story-figs-designer plan` to revise the figure's entry in `notes/style.md` `### Display plan` instead of over-polishing a mismatched form.

## Mode 3: `proof FIGURE` (Cold-Context Blind Proofread + Deterministic Gate)

Run `proof` once on the picked candidate before promoting it into `manus/`:

1. **Blind visual & factual subagent:** Launch one fresh subagent with **zero drafting or refinement chat history**. Supply ONLY:
   - The candidate's 3× `picture.png` and printed size (`W × H pt`),
   - Its `caption.tex`,
   - The owning chapter's scoped prose + `notes/notation.md`,
   - The fingerprinted `mates/` evidence files backing the figure.
   Prompt it to report **factual and technical faults only** in two categories — *(1) Against thesis & evidence* (wrong number, swapped baseline, reversed arrow, inconsistent notation/symbol, unsupported comparison) and *(2) On the sheet* (clipped, overlapping, or illegible text, mismatched heading, duplicate name for one concept) — quoting the exact location and source passage, with zero aesthetic opinions or redesign advice.
2. **Deterministic PDF & `strays` gate (in parallel):**
   ```bash
   perl .agents/skills/story-figs-designer/scripts/fig_check.pl \
     wkdrs/figs_studio/<owner>_<slug>/<n>/picture.pdf \
     --width <W> --floor <MIN_PT> \
     --sources <mates-files...> wkdrs/figs_studio/<owner>_<slug>/<n>/caption.tex
   ```
   (Pass `--no-strays` only for purely conceptual/non-data figures that have zero `mates/` numeric anchors.)
3. **Minimal surgical correction:** Confirm every reported fault against `mates/` and the chapter text, fix confirmed faults with the smallest possible change (never changing sheet dimensions or redesigning layout), re-run `fig_check.pl` until exit `0`, and build `before-after.png` via `fig_render.pl grid` whenever the figure changed.

## Mode 4: STORY `harmonize FIGURE` (Adapted Published-Paper Figures)

Adapts an existing figure from a published or submitted paper (imported under `mates/<paper-slug>/`) into the thesis's unified visual system, notation, and updated evidence.

### Mandatory Pre-Checks (Hard Gates)

1. **Publication clearance (`notes/publications.md`, conventions §3 & §4):** Verify the source paper has a row with `Status: cleared`. If the row is absent, `candidate`, `in-scope`, or `excluded`, **stop immediately and route to `story-syns-coach`** — never adapt an un-cleared published figure.
2. **Chapter inclusion mode (`notes/outline.md`, conventions §5):** Read the owning chapter's `## Chapter briefs` `Inclusion:` field. If the chapter is **`as-published`**, **stop and leave the published figure untouched** (an `as-published` chapter preserves confirmed published artifacts verbatim). Only `adapt` chapters may harmonize figures.

### Harmonization Sub-Modes

- **`--carry` (composition preserved, content & craft refreshed):** Copy the source paper's figure reference into `wkdrs/figs_studio/<owner>_<slug>/given/`, keep its proven visual arrangement, rebuild as clean editable source (`.html` or `.py`), update every symbol/term to `notes/notation.md`, refresh every number from fingerprinted `mates/` data (anchoring in `<owner>_<slug>.map.md`), and align typefaces, type floor (`degree/requirements.md` / `9pt`), and palette with `notes/style.md` `## Visual`.
- **`--colours` (palette harmonization):** Re-skin an existing editable figure source to the thesis palette lock in `notes/style.md` `### Palette` (directly or via a 4-way `--colours` candidate grid), leaving geometry and verified data untouched.

Always run `proof` (`fig_check.pl` + cold-context check) before promoting a harmonized figure, and include any required reuse/adaptation attribution note per `notes/publications.md` in the caption or chapter handover.

## Promotion ("Install") into Tracked Manuscript

Only after the author approves a candidate and `fig_check.pl` passes (zero hard exit-2 blockers):

1. Copy **only** the winning editable source (`<owner>_<slug>.{html,py,tex,svg,drawio}` or `<owner>_<slug>/`), optional `role: illustrative-only` `<owner>_<slug>.assets/`, final vector `<owner>_<slug>.pdf`, updated `<owner>_<slug>.map.md`, and `.render.yml` into `manus/figs/srcs/`. Never copy `wkdrs/figs_studio/` scratch PNGs, rejected candidates, or `states/`.
2. Write or update `manus/figs/<owner>_<slug>.tex` (`figure` environment, caption from `caption.tex`, `\label{fig:...}`, `\includegraphics[width=\linewidth]{figs/srcs/<owner>_<slug>}`) and ensure `\input{figs/<owner>_<slug>}` stands in the owning manuscript file (plus `\listoffigures` on first figure unless excluded by `degree/requirements.md`).
3. Optional fast chapter-scoped visual check without mutating `manus/`:
   ```bash
   perl .agents/skills/story-figs-designer/scripts/fig_render.pl onpage \
     manus/figs/srcs/<owner>_<slug>.pdf \
     wkdrs/figs_studio/<owner>_<slug>/onpage.png \
     --label fig:<slug> \
     --chapter manus/chaps/<nn>_<slug>.tex
   ```
4. **Prose handover (strict ownership boundary):** Never edit chapter body prose in `manus/chaps/` or `manus/backs/`. If promoting the new figure affects panel references, terminology, or figure descriptions in body prose, log each affected sentence as an unchecked checkbox in `tasks/prose.md` (or the relevant non-audit `tasks/` file) routed to `story-chap-drafter`.
5. Update `notes/outline.md`, `notes/claims.md`, `notes/notation.md`, and `notes/style.md` `## Visual` (if palette/plan updated), run `audit_figs.pl` + `execs/run.sh` + `execs/scpts/lint.sh --no-build`, and commit only the explicit tracked paths per conventions §7.
