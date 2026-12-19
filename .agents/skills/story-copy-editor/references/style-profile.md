# Style Profile — thesis prose dials, samples, and deterministic metrics

`notes/style.md` records the author's prose preferences once so that drafting (`story-chap-drafter`) and copy-editing (`story-copy-editor`) keep a consistent voice across every chapter of the thesis. This file holds the closed dial vocabulary, the three ways to create or revise `notes/style.md`, the deterministic measurement recipe (`style_metrics.pl`) and conservation gate (`check_conservation.pl`), and thesis starting presets.

Read this file on demand when running `story-copy-editor style` or measuring style dials during a copy-editing pass.

## The one hard rule

**A dial changes how a sentence reads and never what the thesis claims.** Under the human-writing contract (conventions §5), a style profile outranks nothing: evidence and source anchors (§2), claim/contribution/publication records (§3, §4), canonical notation (`notes/notation.md`), and confirmed degree/institutional rules (`degree/profile.tex`, `degree/requirements.md`) all win over `notes/style.md`. A profile that would require changing a number, dropping an evidence-required qualifier, replacing a canonical term, or inventing support for a `\todo{...}` is left unapplied and reported.

## Language scope (`% dissertation_language`)

`notes/style.md` records `manuscript_language: en | zh`, mirroring `% dissertation_language` in `degree/profile.tex` (which wins on conflict). Structural headings, dial names, and closed dial literals stay English so `style_metrics.pl` reads them cleanly; `Notes`, `Prefer / Avoid`, and `## Never` entries may target English or Chinese prose to match the dissertation language.

- For **English dissertations (`en`)**, `style_metrics.pl` computes all measurable dials (`sentence length`, `sentence rhythm` dispersion diagnostics, `voice`, `transitions`, `hedging`, `enumeration`, `math density`) and scans `## Never` + `notes/notation.md` terminology canon.
- For **Chinese dissertations (`zh`)**, `style_metrics.pl` detects `% dissertation_language: zh` (or `--lang zh`), skips English-only word-length / pronoun / hedge counters cleanly as `not applicable (zh)`, and still checks language-independent structure (`enumeration`, `math density`) plus literal `## Never` phrases and canonical terminology from `notes/notation.md`. Break Chinese prose one sentence per line by hand (`fmt.sh` preserves CJK paragraphs).

## The dial vocabulary

Closed list for `## Dials`. Anything these nine dials cannot express belongs in `## Prefer / Avoid`, `## Never`, or free-text `Notes` (including thesis-specific practices such as acronym policy, chapter-opening pattern, cross-chapter signposting, punctuation practice, citation style, and preserved quirks).

| Dial | Settings | What it governs | Measured by (`style_metrics.pl`) |
| --- | --- | --- | --- |
| `sentence length` | `short` \| `medium` \| `long` | median words per English sentence (`short` ≤ 22, `medium` 23–30, `long` > 30) | median word count per prose line (EN only; judgment in ZH) |
| `sentence rhythm` | `varied` \| `steady` | whether sentence length shifts with argumentative role or stays even | dispersion diagnostics (IQR/p25/p75/CV — judgment-assisted, EN) |
| `voice` | `active, first-person plural` \| `active, first-person singular` \| `active, impersonal` \| `mixed` | whether the thesis uses "we", "I", or "this thesis" (respecting collaborative attribution, §4) | first-person rate per 100 sentences (EN person only; activeness judged) |
| `paragraph opener` | `claim-first` \| `context-first` | whether paragraphs open with the substantive point or setup context | judgment — reported, not measured |
| `transitions` | `implicit` \| `explicit` \| `mixed` | whether logical links ride paragraph order or explicit connectives | connective rate per 100 sentences (judgment-assisted, EN) |
| `hedging` | `minimal` \| `standard` \| `cautious` | padding vs qualification around results (never dropping evidence-required qualifiers) | hedge-word rate per 100 sentences (EN) |
| `enumeration` | `\parahead runs` \| `itemize lists` \| `mixed` | how series of points are structured | `\parahead` count vs `\begin{itemize}` / `\begin{enumerate}` count |
| `tense` | `present for method, past for experiments` \| `present throughout` | tense contract across chapters | judgment — reported, not measured |
| `math density` | `sparse` \| `standard` \| `heavy` | balance of display math vs prose | display-math environments per PDF page (`pdfinfo`) |

Four dials are judgment-only by design: never present a judgment dial as a deterministic measurement, and never assign a numerical "human score" (conventions §5).

## Three ways in (`story-copy-editor style`)

1. **`interview`:** Ask unsettled dials one at a time with recommended options and consequences; skip dials already settled in an existing `notes/style.md`.
2. **`sample` (`sample=<path>`):** Profiling a named author-confirmed sample confirms **only its path**. Measure English samples via `wkdrs/reports/.sample.tex` (`bash execs/scpts/fmt.sh wkdrs/reports/.sample.tex` then `perl .agents/skills/story-copy-editor/scripts/style_metrics.pl wkdrs/reports/.sample.tex`), record the sample path under `## Samples`, propose suggested dial settings and `Prefer / Avoid` rows in the report, and write those fields into `notes/style.md` **only after the author confirms that wording** (at `INVOLVE=low`, record the confirmed sample path, write no unconfirmed fields from the sample, preserve existing text, and report the proposed wording). Never borrow sentences or phrases from a sample into `manus/`.
3. **`preset:<name>`:** Start from one of the thesis presets below, show the full proposed table, and write `notes/style.md` only after author confirmation.

An existing `notes/style.md` is updated in place and never overwritten with a scaffold.

## Section-level co-ownership (`## Visual`)

`notes/style.md` is shared at the section level between prose and visual craft:
- **`story-copy-editor style`** owns the prose sections (`## Dials`, `## Thesis voice and conventions`, `## Prefer / Avoid`, `## Never`, `## Samples`) and **must preserve any existing `## Visual` section untouched**.
- **`story-figs-designer`** owns `## Visual` (`### Visual dials`, `### Palette`, `### Display plan`, `### Visual references`) and may lazily initialize `notes/style.md` with frontmatter + `## Visual` before `story-copy-editor style` runs; it **must preserve all prose sections untouched**.
- `style_metrics.pl` parses strictly by top-level `^##\s+` heading and ignores `## Visual` cleanly.

## Schema (`notes/style.md`)

```markdown
---
updated: YYYY-MM-DD
manuscript_language: en
source: interview
---
# Style profile

## Dials

| Dial | Setting | Notes |
| --- | --- | --- |
| sentence length | medium | |
| sentence rhythm | varied | longer sentences carry qualification; short sentences state conclusions |
| voice | active, first-person singular | use "we" only where notes/publications.md records collaborative work |
| paragraph opener | claim-first | |
| transitions | explicit | signpost cross-chapter links plainly without formulaic boilerplate |
| hedging | standard | never soften or strip evidence-required qualifiers |
| enumeration | mixed | \parahead for analytical points; lists for formal definitions or steps |
| tense | present for method, past for experiments | |
| math density | standard | |

## Thesis voice and conventions

- **Acronym policy:** expand at first thesis use (and again at chapter start if `degree/requirements.md` requires)
- **Chapter-opening pattern:** lead with the chapter's role in the central argument
- **Cross-chapter signposting:** brief backward/forward links tied to specific chapters or claims
- **Punctuation practice:** standard scholarly punctuation; avoid decorative em-dash chains
- **Citation style:** follows active entry point (`natbib` or `biblatex`)
- **Preserved quirks:** none
- **Project watch patterns:** none

## Prefer / Avoid

| Prefer | Avoid | Why |
| --- | --- | --- |
| name the mechanism in the topic sentence | "In this chapter, we first ... then ..." | boilerplate roadmaps hide the chapter's argument |
| direct actor + simple verb | abstract nominalization chains | keeps attribution and causal agency explicit |

## Never

| Never | Use instead |
| --- | --- |
| delve into | examine |
| leverage | use |
| it is worth noting that | (drop the phrase, keep the claim) |

## Samples

- (author-confirmed sample paths and what to take from each; never copy wording)
```

## Deterministic helpers

Run both read-only Perl 5 helpers from the thesis root (zero Python; exit `0` clean, `2` findings/violations, `1` error):

```bash
# 1. Exact conservation check across every edited .tex file (mandatory after prose edits):
perl .agents/skills/story-copy-editor/scripts/check_conservation.pl --git <edited-files...>
# Or compare against a pre-edit snapshot when the file already had uncommitted edits before the run:
perl .agents/skills/story-copy-editor/scripts/check_conservation.pl <before.tex> <after.tex>

# 2. Style dial measurement and Never / notation-canon scan:
perl .agents/skills/story-copy-editor/scripts/style_metrics.pl
perl .agents/skills/story-copy-editor/scripts/style_metrics.pl manus/chaps/03_method.tex
perl .agents/skills/story-copy-editor/scripts/style_metrics.pl --lang zh manus/chaps/03_method.tex
```

- **`check_conservation.pl`** proves exact conservation of prose numeric tokens (EN + ZH), inline/display math spans, citation/reference/label keys (including `\chapref`, `\appref`, `\figref`, `\tabref`, `\eqnref`, `\algref`, `\cref`, natbib, and biblatex commands), `% src:` comments, `\todo{...}` markers, and byte-identical non-`\caption` lines in `manus/tabs/` and `manus/figs/`. Any violation (exit `2`) must be reverted or fixed before building or committing.
- **`style_metrics.pl`** strips TeX comments, inline math, citations, refs, labels, and `\todo{...}` keys before measuring dials and scanning `## Never` (`notes/style.md`) and forbidden terms in `notes/notation.md`. Because English sentence-length measurement reads one sentence per line, run `bash execs/scpts/fmt.sh --check` first and report `sentence length` as not measured on wrapped English files. Never round a miss toward the target.

## Thesis presets

Starting points only — the author reviews and edits rows before writing `notes/style.md`:

- **`preset:monograph`** — classic single-arc doctoral dissertation, master's thesis, or research-oriented bachelor's thesis. `sentence length: medium`, `sentence rhythm: varied`, `voice: active, first-person singular` (or `first-person plural` where collaborative attribution applies), `paragraph opener: claim-first`, `transitions: explicit`, `hedging: standard`, `enumeration: mixed`, `tense: present for method, past for experiments`, `math density: standard`.
- **`preset:article-based`** — publication-linked doctoral dissertation with compact study chapters and strong framing/synthesis chapters. `sentence length: short`, `sentence rhythm: varied`, `voice: active, first-person plural`, `paragraph opener: claim-first`, `transitions: explicit`, `hedging: minimal`, `enumeration: \parahead runs`, `tense: present for method, past for experiments`, `math density: standard`.
- **`preset:concise`** — tight bachelor's thesis, capstone/engineering design thesis, or technical master's thesis. `sentence length: short`, `sentence rhythm: steady`, `voice: active, impersonal`, `paragraph opener: claim-first`, `transitions: implicit`, `hedging: minimal`, `enumeration: \parahead runs`, `tense: present for method, past for experiments`, `math density: standard`.
