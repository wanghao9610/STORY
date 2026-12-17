# Source Policy — where bib records come from, and what may be changed

Every field in `manus/bibs/reference.bib` traces to a fetched record — whichever run fetched it, the entry's `% src:` line and its index row name the record URL and the fetch date — or to an upstream entry seeded from `mates/`; an entry the author added by hand is marked `% src: user-supplied` instead. This file fixes where records may come from, in what order, how candidates are discovered, how a record is matched to a work, the closed list of edits allowed afterwards, and the shape of every citekey, provenance line, and impact score. Read it before the first fetch.

## The one hard rule

A bib field is legal only if it appears in a machine-fetched record from a source below, or in an upstream entry copied byte for byte from `mates/`. Never write a field from model memory. Never "correct" a field the record got wrong. Never fill a missing field by inference — not the year, not the pages, not the publisher. A work whose record cannot be fetched **does not become an entry**; it goes to the `%% Needs manual check` block described below. An entry that is 90% transcribed and 10% remembered is a fabricated entry (conventions §2).

Google Scholar is not a source here: it has no API, blocks automated queries behind CAPTCHAs, and its exported BibTeX is itself machine-generated — frequently missing pages, using abbreviated venue strings, and preferring preprints over published records. A human may read it; this skill never scrapes it. The databases below are what a Scholar BibTeX record is generated *from*, so they are both fetchable and closer to the source.

## Search order

Per work, stop at the first source that yields a matching record:

1. **DBLP** — authoritative for CS venues.
   - search: `https://dblp.org/search/publ/api?q=<query>&format=json&h=10`
   - bibtex: `https://dblp.org/rec/<key>.bib?param=1` (condensed form; `param=0` emits crossref-style entries — do not use)
   - When both a CoRR (arXiv) record and a conference/journal record exist for one title, take the published one.
2. **Crossref** — DOI-backed; journals, books, theses, and proceedings across disciplines.
   - `https://api.crossref.org/works/<doi>`, or `https://api.crossref.org/works?query.bibliographic=<title>&rows=5`
   - bibtex via content negotiation: `curl -LH "Accept: application/x-bibtex" https://doi.org/<doi>`
3. **Semantic Scholar** — broad coverage and citation counts. Use its `externalIds` (DOI, DBLP) to hop **back up** to sources 1–2 rather than treating it as a bib source.
   - search: `https://api.semanticscholar.org/graph/v1/paper/search?query=<q>&fields=title,year,venue,authors,externalIds,citationCount`
4. **arXiv** — only for work with no published version.
   - `https://export.arxiv.org/api/query?id_list=<id>` (Atom; fetch with `curl -L`)
   - becomes `@misc` with `eprint`, `archivePrefix = {arXiv}`, `primaryClass`, `year`

Cache every fetched record under `wkdrs/refs_<date>/raw/<citekey>.<source>.<ext>` **before** using it. The cache holds the payload's own bytes, fetched through the shell as the endpoints above are written (`curl`); a web tool that hands back a model's rendering of a page may help locate a record, but its output is never cached as one, transcribed into `reference.bib`, or quoted as a verified literature fact. `wkdrs/` is regenerable and never committed (conventions §7, §8), so the cache makes the run's own self-audit and a same-day resume cheap, while `% src:` in `manus/bibs/reference.bib` and the entry's row in `notes/refs/refs_index.md` are tracked.

**A batch of three or more resolves its ids first.** One Semantic Scholar batch call — `POST https://api.semanticscholar.org/graph/v1/paper/batch?fields=externalIds,title,year,venue,authors,citationCount`, up to 500 ids in the body — over every input that already carries an arXiv id or a DOI takes each work straight to its DBLP key or DOI at sources 1–2 (while returning `citationCount` in the same call). Nothing about where a field comes from changes: the entry is still transcribed from the DBLP or Crossref record and still matched on all three fields. An input that is a title has no id to batch and resolves by its title below.

## Discovery — finding candidates for a chapter or topic

When proposing candidates for a chapter's unsupported literature assertions, discovery runs before intake and never loosens the record rule: a candidate becomes an entry only after the author selects it (at `low`, list candidates and add none) and its authoritative record is fetched through the search order above.

**Endpoints:**

- **Semantic Scholar relevance search** — `https://api.semanticscholar.org/graph/v1/paper/search?query=<q>&limit=20&fields=title,abstract,year,venue,authors,externalIds,citationCount`.
- **Citation-graph expansion** — `https://api.semanticscholar.org/graph/v1/paper/<id>/references` and `/citations?fields=title,year,venue,externalIds,citationCount&limit=100` — run only over the closed frontier of core sweep candidates, never recursively over papers expansion itself turned up.
- **DBLP publication search** — `https://dblp.org/search/publ/api?q=<q>&format=json&h=20`.
- **arXiv full-text query** — `https://export.arxiv.org/api/query?search_query=all:<q>&max_results=20` (fetch with `curl -L`).

Log every query in `notes/refs/refs_index.md` §1 with its hit count — zero-hit queries included — and name what ended the sweep (gone dry past the query-kind floor, closed frontier walked, or host refusal). Never transcribe fields straight from a search hit: every selected candidate goes back through the search order above.

## Matching a record to the work

A record matches only when all three agree:

- **title** — case- and punctuation-insensitive, subtitle included;
- **first-author surname**;
- **year** — ±1, to absorb the preprint-to-proceedings gap.

One or two fields agreeing is not a match — near-duplicate titles across a workshop paper, its journal extension, and a survey are common. Ambiguous → do not guess: list the candidates with their URLs in `notes/refs/refs_index.md` §6, and name the work in the bib's `%% Needs manual check` block.

## Resolving a title

When a work is named by title alone, resolve it via DBLP search, Crossref `query.bibliographic`, and Semantic Scholar search under case- and punctuation-insensitive normalization. The input resolves when exactly one work's record title equals it (full title or main title before a subtitle colon). Several distinct matches or near-misses → ask one direct question listing each candidate's title, venue, year, and URL; found nowhere → `%% Needs manual check` and `refs_index.md` §6.

## Published over preprint

Prefer the published record whenever one exists; the arXiv id survives only if the fetched record already carries it. arXiv-only work is legitimate and included — marked `preprint` (‡) in the index, typed `@misc`.

## Citekey

`<Year>_<Method>_<FirstAuthorSurname>` — e.g. `2021_CLIP_Radford`, `2023_SAM_Kirillov`.

- **Year** — the year of the record being cited (the published year when the published record won).
- **Method** — the work's own abbreviation (`CLIP`, `DETR`, `SAM`), else a compact CamelCase handle from the title (`MaskDistill`) marked coined (†) in the index.
- **FirstAuthorSurname** — ASCII, no diacritics, no spaces: `Müller` → `Mueller`, `van den Berg` → `vandenBerg`.
- Collision → append a lowercase letter (`2021_CLIP_Radforda`). Keys are unique across the file.

The citekey is the only field you author. Everything else is transcribed.

Two keys this scheme never rewrites silently: an entry **seeded from `mates/`** keeps its upstream key byte for byte, and an **already-cited legacy key** in an adopted thesis stays as it is unless the author explicitly confirms renaming it with `bash .agents/scripts/refs.sh [--main PATH] --rename <old> <new>` (conventions §7, Ownership).

## Provenance comment — `% src:`

One line directly above each entry, carrying the same origin logged in `notes/refs/refs_index.md` §4:

- A fetched record: `% src: <record URL> (fetched YYYY-MM-DD)`.
- An entry merged from an imported refs tree under `mates/`: `% src: mates/<slug>/<rel-path> (seeded YYYY-MM-DD)`.
- An entry the author added by hand: `% src: user-supplied`.

Strip any `mailto` parameter from the URL before writing it: no comment in `reference.bib` may contain `@`. BibTeX scans for `@` outside entries too and reads `@article` inside a `%` line as the start of a new record, silently swallowing the entry beneath it. Name an entry type in prose ("an article-type entry"), never as the literal inside a comment.

## Needs-manual-check block — `%% Needs manual check`

A work with no fetchable authoritative record becomes a comment line in this block at the end of `manus/bibs/reference.bib`, never a fabricated or commented-out entry:

```text
%% Needs manual check — 2 works, no authoritative record as of 2026-08-05
% "Learning to Segment Everything with Less" — no matching record in DBLP / Crossref / Semantic Scholar / arXiv; see refs_index.md section 6
% "Prompt Tuning for Dense Prediction" — three near-identical candidate titles, undecidable; candidates and URLs in refs_index.md section 6
```

Keep `@` and URLs out of this block; detailed candidates and URLs live in `notes/refs/refs_index.md` §6. Once a record is fetched, move the work into a real entry and remove its line from this block.

## Normalization — the closed list

Permitted, and nothing beyond:

- Replace the source's key with the citekey.
- Drop noise fields: `bibsource`, `biburl`, `timestamp`, `abstract`, `keywords`, `url` when it merely restates the DOI, `month` when the venue already fixes it.
- Brace-protect capitals BibTeX would lowercase: `{CLIP}`, `{ImageNet}`, `{T}ransformer`.
- Expand a venue abbreviation **only using the full name already present in the fetched record**.

Not permitted: adding pages, editors, publishers, volumes, DOIs, or a year the record lacks; altering author initials or name order; merging fields from two records for one work.

## Entry types and fields

- `@inproceedings` — proceedings: `author`, `title`, `booktitle`, `year`, plus `pages` / `publisher` when present.
- `@article` — journal: `author`, `title`, `journal`, `year`, plus `volume` / `number` / `pages` when present.
- `@misc` — arXiv-only or web artifact: `author`, `title`, `year`, `eprint`, `archivePrefix`, `primaryClass` (or `howpublished`/`url` when the fetched record carries them).
- `@book`, `@incollection`, `@phdthesis`, `@mastersthesis` — as the record states.

## Impact score (0–10) — an index signal, never a bib field

An optional synthesis signal logged in `notes/refs/refs_index.md` §5 alongside relevance; never written into `reference.bib` and never guessed from impressions:

**score = 0.40 × citation + 0.25 × venue + 0.35 × code**, one decimal, log-stepped bins per component:

- **Citation** — cites per year, `c = citationCount ÷ max(1, current year − publication year + 1)`, from Semantic Scholar: `c ≥ 1000 → 10`, `≥ 300 → 9`, `≥ 100 → 8`, `≥ 30 → 6`, `≥ 10 → 4`, `≥ 3 → 2`, else `1`.
- **Venue** — `references/venue-tiers.md`: flagship `10`, second tier `7`, other published `4`, preprint-only `2`.
- **Code** — no official repo → `0`; an official repo named on the work's own page starts at `4`, plus stars `≥ 10k → +5`, `≥ 3k → +4`, `≥ 1k → +3`, `≥ 300 → +2`, else `+1`, plus `+1` if pushed within 12 months; capped at `10` (unofficial repos are logged `unofficial` and never scored).

Three rules ride every score:

- **Partial, never guessed.** Drop any unfetched component and renormalize the remaining weights; suffix the total with `*` (`6.4*`).
- **Dated, because metrics drift.** Record the fetch date beside every sub-signal.
- **`new` is a flag, not a verdict.** Mark works ≤ 18 months old as `new`; prose never dismisses a `new` work on citation count alone.

Official repos are discovered only from the work's own page (paper page → arXiv abs page → Hugging Face papers page; do not fetch Papers with Code, which shut down in July 2025). GitHub unauthenticated requests cap at 60/hour (`https://api.github.com/repos/<owner>/<repo>`); on 403/429 back off once and leave the component unfetched.

## Rate limits and failure

- Serialize per host: ~1 request/second to DBLP, Semantic Scholar, and paper pages; ~3/second to Crossref (strip any `mailto` parameter before writing `% src:`); ~1 request per 3 seconds to arXiv.
- If a reading pass fans out across parallel delegates, divide the per-host rate by the maximum concurrent delegates (each delegate waits `interval × concurrency` seconds and caches every raw payload under its own prefix in `wkdrs/refs_<date>/raw/`).
- HTTP 429 / 503 → exponential backoff (2s, 4s, 8s), at most 3 retries, then move on and record the failure. Never fill a failed fetch from memory.

## Self-audit before finishing

1. Every fetched entry has both a `% src:` line above it in `manus/bibs/reference.bib` and a matching row in `notes/refs/refs_index.md` §4 (with cached raw payload under `wkdrs/refs_<date>/raw/` for entries fetched in this run). Seeded entries carry `% src: mates/<slug>/... (seeded YYYY-MM-DD)` and user-supplied entries carry `% src: user-supplied`.
2. Sample 5 of the entries fetched in this run (all of them when fewer) and diff each field-by-field against its cached payload under `wkdrs/refs_<date>/raw/` (re-fetching live only if the cache is unreadable). Correct any mismatch before finishing.
3. Run `bash .agents/scripts/refs.sh [--main PATH] --scan` and `perl .agents/skills/story-cite-auditor/scripts/cite_check.pl scan` to verify brace balance, key uniqueness, duplicate DOIs/titles, `@`-free comments, and `%% Needs manual check` disjointness (zero-Python; never install packages to parse `.bib`).
4. Run `bash .agents/scripts/refs.sh [--main PATH] --sync-index` so `Used in chapters` in `notes/refs/refs_index.md` matches active `manus/` `\cite*` calls deterministically.
5. Verify no work in `%% Needs manual check` also exists as an entry and no comment line contains `@`.
