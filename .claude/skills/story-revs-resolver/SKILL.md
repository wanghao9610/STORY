---
name: story-revs-resolver
disable-model-invocation: true
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(wc:*), Bash(date +%Y-%m-%d), Bash(date +%F), Agent, Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*)
description: Use after thesis feedback or an official outcome arrives from supervisors, coauthors, committees, examiners, defenses, corrections, or deposits. Converts it into an immutable-source point ledger, reasoned dispositions, tracked promises, and outcome records, without rewriting chapters. For a simulated review, use story-exam-reviewer.
argument-hint: "[MILESTONE] [DESCRIPTION] [involve=high]"
---

# Resolve thesis feedback

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §3, §6 excl. Deposit gates, §7, §8; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

**Milestone resolution.** Resolve the milestone named in the invocation, else the active milestone, else ask; informal supervisor or coauthor feedback tied to no institutional event goes to `miles/supervision/` (§6, Milestone lifecycle). Ask at every involve level whenever the target milestone is unclear: copied feedback is never moved. Create a missing `milestone.yml`, change milestone status, or record an official outcome only per §6.

**Immutable ingestion and archival.** Copy received feedback files unchanged into `miles/<slug>/feedback/` — or for inline pasted feedback, save verbatim to `feedback/<YYYY-MM-DD>_<sender-role>.<ext>`, appending `_02`, `_03`, … (`feedback/<YYYY-MM-DD>_<sender-role>_02.<ext>`) when a file with the same date and role already exists — never retyped, trimmed, overwritten, or edited in place. To archive a regenerable `wkdrs/reports/SIM_EXAM_<date>*.md` directly into a milestone, copy it unchanged into `miles/<slug>/simulations/` (adding `_02` on collision); enter simulation points into `response/ledger.md` only when the author explicitly asks (§6).

**Point ledger, promises, and reply letter.** Maintain the working ledger at `miles/<slug>/response/ledger.md` with exact columns `ID | Source | Summary | Disposition | Target | Evidence | Notes` and stable IDs `R001`, `R002`, … (`Target` lists affected chapters, claims, contributions, and owner skill; `Notes` holds rationale and cross-milestone origin). When a formal committee reply is required, draft it separately as `miles/<slug>/response/reply_<YYYY-MM-DD>.md` in the committee-facing language (§7). Open and sync checkboxes keyed by point ID in `tasks/<slug>_promises.md` for `planned` and `needs-author` points only (§6):

- On a rerun, copy a ticked box's completion evidence into the ledger row when marking it `completed`; settle `needs-author` points from the author's decision and tick their box unless they become `planned`.
- For a conceded claim, append the point ID and conceded scope to `notes/claims.md` `Notes` without changing claim `Status` (§3), mark the point `planned`, and note in `ledger.md` and the report that after `story-chap-drafter` updates the prose, a `story-clms-auditor` rerun is required before closing the point as `completed`.
- When recording an official outcome that requires corrections and opening a `kind: correction` milestone (`parent: <slug>`), transfer unresolved `planned`/`needs-author` promises into `tasks/<correction-slug>_promises.md` (linking origin point IDs in `miles/<correction-slug>/response/ledger.md`) and tick the transferred lines in `tasks/<parent-slug>_promises.md` with `— done YYYY-MM-DD: transferred to miles/<correction-slug>/` (§6).

Ask before recording a `disagreed` point, conceding a claim mapped to a confirmed contribution, or finalizing committee-facing text (`reply_<YYYY-MM-DD>.md`, §7); at `low`, record such a point as `needs-author`, leave such a claim unchanged, keep reply text as a draft, and report it. Never rewrite chapters or alter received comments. Commit once per run via explicit paths (the `miles/<slug>/` files written, `tasks/<slug>_promises.md`, transferred parent `tasks/<parent>_promises.md`, and `notes/claims.md` `Notes` updates) with subject `story-revs-resolver: <slug> <summary>` per §7 (Git and outward transfer).
