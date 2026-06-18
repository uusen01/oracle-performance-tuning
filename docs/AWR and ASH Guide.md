# AWR and ASH Guide

How to use Oracle's two most powerful diagnostic features — Automatic Workload
Repository (AWR) and Active Session History (ASH) — to find what made a database slow,
including a window you've already missed.

> **⚠️ Licensing:** AWR and ASH are part of the Oracle **Diagnostics Pack**, a licensed
> Enterprise Edition option. Do not query `DBA_HIST_*`, `V$ACTIVE_SESSION_HISTORY`, or
> run `DBMS_WORKLOAD_REPOSITORY` reports on a database not licensed for it. On unlicensed
> systems use **Statspack** (free) and the live `V$` scripts in this repo
> (`wait_events.sql`, `active_sessions.sql`).

---

## What each one is

**AWR** takes periodic **snapshots** (by default hourly, retained ~8 days) of cumulative
performance statistics. A report between two snapshots shows the **delta** — what
happened during that interval. AWR is your tool for "the 1–4pm batch window was slow."

**ASH** samples **active sessions once per second** and keeps a rolling history
(recent samples in memory via `V$ACTIVE_SESSION_HISTORY`, older ones persisted in
`DBA_HIST_ACTIVE_SESS_HISTORY`). Because each sample represents ≈1 second of DB time, ASH
is your tool for short, sharp problems — "a five-minute stall at 2:07pm" — that an hourly
AWR snapshot would average into invisibility.

| | AWR | ASH |
|---|---|---|
| Granularity | Snapshot interval (e.g., 1 hour) | 1-second samples |
| Best for | Sustained periods, workload trends, comparisons | Transient spikes, drill-down to session/SQL |
| Key views | `DBA_HIST_*`, `DBMS_WORKLOAD_REPOSITORY` | `V$ACTIVE_SESSION_HISTORY`, `DBA_HIST_ACTIVE_SESS_HISTORY` |
| In this repo | `awr_snapshot_report.sql` | `ash_analysis.sql` |

---

## Generating an AWR report (`awr_snapshot_report.sql`)

1. Run the script's first section to list recent snapshots and note the **begin** and
   **end** snap IDs that bracket the slow period.
2. Set `begin_snap` / `end_snap`, re-run, and it spools a full HTML report. (Use
   `AWR_REPORT_TEXT` instead of `AWR_REPORT_HTML` for a text version.)
3. Pick a window that *just* covers the problem — a tight window concentrates the signal;
   a 24-hour window dilutes it.

---

## How to read an AWR report (top-down)

Read in this order — each level narrows the next:

1. **DB Time vs Elapsed (load profile).** DB Time ≫ Elapsed means heavy concurrency/
   load. This sets context for everything else.
2. **Top Timed Events / Top 10 Foreground Events.** This is the headline: the wait
   classes and events consuming the most DB time. *This is where you decide I/O vs CPU
   vs concurrency vs commit.*
3. **SQL ordered by Elapsed Time / CPU Time / Buffer Gets / Reads.** The specific
   statements behind the bottleneck. Match the top event to the matching SQL ordering
   (e.g., I/O waits → SQL by reads/gets).
4. **Instance Efficiency / Advisory sections.** Supporting detail — use to confirm, not
   to lead. (Hit ratios are weak signals; trust DB Time.)

Compare a **bad window to a known-good baseline window** to isolate what changed (a new
plan, a data volume jump, a missing index after a deploy).

---

## How to read ASH (`ash_analysis.sql`)

ASH answers three questions for a chosen window, by DB time:

1. **Top events** — the dominant wait class/event (the *what*).
2. **Top SQL_IDs** — the statements consuming that time (the *which*).
3. **Top sessions** — who was running them (the *who*).

Because COUNT(*) of samples ≈ seconds of DB time, "44% of samples on
`db file scattered read` for `SQL_ID 8gk2...`" reads directly as "that statement's full
scans owned ~44% of database time in this window." That's the precise, defensible
evidence to attach to a tuning recommendation.

For a window older than the in-memory buffer, switch the source to
`DBA_HIST_ACTIVE_SESS_HISTORY` and bound `sample_time` (the script shows the exact
predicate).

---

## AWR vs ASH — which to reach for

- **"Yesterday afternoon was slow."** → AWR report across that window for the workload
  picture, then ASH to drill into the worst sub-interval.
- **"It froze for a few minutes at 2:07."** → ASH first; AWR's hourly snapshot would
  blur a 5-minute event.
- **"Is load trending up week over week?"** → AWR (compare snapshots over days).
- **"Which session/SQL caused this exact spike?"** → ASH.

They are complementary: AWR for the shape of the workload, ASH for the precise moment.

---

## Free alternatives (no Diagnostics Pack)

- **Statspack** — Oracle's free, install-it-yourself predecessor to AWR; gives a similar
  snapshot-diff report.
- **Live V$ scripts in this repo** — `wait_events.sql` (run twice and diff),
  `active_sessions.sql`, `top_sql.sql`, `sql_by_cpu.sql`, `sql_by_elapsed_time.sql`.
  These need no extra license and cover most live-triage needs.
