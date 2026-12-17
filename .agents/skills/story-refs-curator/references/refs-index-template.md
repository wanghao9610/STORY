---
topic: <what this thesis reference base covers>
updated: YYYY-MM-DD
---

# Reference Index — <topic> (<YYYY-MM-DD>)

<!-- Written by story-refs-curator (conventions §1, §3). This file is the audit trail and
     verification index for manus/bibs/reference.bib: every entry's verification status lives in
     section 2 (parsed by story-flow-status and synced by .agents/scripts/refs.sh --sync-index),
     and every entry's bibliographic origin lives in section 4. Keep structural headings, column
     headers, status tokens, IDs, and paths in English even when prose notes are in Chinese. -->

## 1. Scope

<!-- What drove this run: chapter literature gaps, reconcile over an existing bib, an imported
     mates/ refs tree, or works named by the author. Raw fetch cache: wkdrs/refs_<date>/raw/.
     Mode: add | chapter | reconcile. Log every discovery query with its hit count (including
     zero-hit queries) and what ended the sweep. -->

## 2. Verification index

<!-- One row per entry in manus/bibs/reference.bib. Keep the exact five column headers below:
     story-flow-status counts `Verification status` (`unverified | metadata-verified |
     content-verified | stale`, conventions §3), and `.agents/scripts/refs.sh --sync-index`
     recomputes `Used in chapters` deterministically from active manus/ \cite* calls. -->

| Bibkey | Work | Reading note | Used in chapters | Verification status |
| --- | --- | --- | --- | --- |
| `2021_CLIP_Radford` | Radford et al. (ICML 2021), Learning Transferable Visual Models From Natural Language Supervision | [2021_CLIP_Radford.md](2021_CLIP_Radford.md) | `manus/chaps/02_related-work.tex` | `content-verified` |

## 3. Categories

<!-- Thematic groups organizing the thesis literature review and `%%` blocks in reference.bib.
     Counts sum to the total entry count; write "not yet clustered" before clustering. -->

| Category | Entries | Scope |
| --- | --- | --- |
| <specific theme> | <n> | <one line> |
| **Total** | **<n>** | |

## 4. Provenance

<!-- One row per reference.bib entry — 100% coverage, no exceptions. `Source` is the database
     transcribed from (`DBLP`, `Crossref`, `arXiv`), `mates/<slug>` for a seeded entry, or
     `user-supplied`. Mark coined handles (†) and preprint-only entries (‡). The record URL and
     fetch date match the `% src:` line directly above the entry in manus/bibs/reference.bib. -->

| Bibkey | Source | Record URL | Fetched |
| --- | --- | --- | --- |
| `2021_CLIP_Radford` | DBLP | https://dblp.org/rec/conf/icml/RadfordKHRGASAM21.bib | YYYY-MM-DD |

## 5. Impact scores

<!-- Optional synthesis signal computed strictly per references/source-policy.md (Impact score)
     and references/venue-tiers.md. `*` marks a partial score (missing component renormalized);
     `new` marks works <= 18 months old. Never write scores into reference.bib. -->

| Bibkey | Cites/yr (fetched) | Venue tier | Stars (repo, fetched) | Score |
| --- | --- | --- | --- | --- |
| `2021_CLIP_Radford` | 6100 (YYYY-MM-DD) | 10 | 30.1k (openai/CLIP, YYYY-MM-DD) | 9.6 |

## 6. Needs manual check

<!-- Works with no fetchable authoritative record, ambiguous multi-candidate matches (with URLs),
     or records whose upstream fields look suspect yet were transcribed verbatim rather than
     silently altered. Write `none` when clean — never omit this section. Mirrors the
     `%% Needs manual check` block at the bottom of manus/bibs/reference.bib. -->

none

## 7. Self-audit

<!-- Entries diffed against wkdrs/refs_<date>/raw/ (5 random from this run, or all when fewer),
     `bash .agents/scripts/refs.sh --scan` and `cite_check.pl scan` results, `--sync-index`
     confirmation, any recomputed impact scores, and corrections applied. -->

## 8. Next actions

<!-- Remaining literature gaps, `unverified` or `stale` rows, or unpicked discovery candidates.
     Routing: auditing manuscript citations and assertions -> `story-cite-auditor`; placing
     `\cite` or revising chapter prose -> `story-chap-drafter`; reconciling an existing bib ->
     `story-refs-curator reconcile`. -->
