<p align="center">
  <img src="screenshots/oracle-performance-tuning-banner.png" width="100%">
</p>

# Oracle Performance Tuning

A practitioner's toolkit of **read-only SQL diagnostic scripts** for Oracle performance
analysis — finding the heaviest SQL, profiling waits, drilling into sessions, and
generating AWR/ASH reports — with a documented, top-down tuning method behind them.

Built and used by a Senior Oracle DBA, this repo reflects how performance work is
actually done: **measure where database time goes, attribute it to specific SQL and
sessions, change one thing, then re-measure.** Every script has a full header, every
output has an annotated "Read:" interpretation, and the docs tie it together into a
repeatable procedure.

---

## Purpose

"The database is slow" is not a diagnosis. This repository turns it into one. The scripts
move from the **instance level** (which wait class dominates DB Time?) to the **SQL
level** (which statements cause it?) to the **root cause** (plan, index, lock, undo, or
space), so tuning effort lands on the one change that matters instead of a dozen guesses.

The scripts are split between **license-free live diagnostics** (V$ views — usable on any
Enterprise Edition database) and **AWR/ASH historical analysis** (Diagnostics Pack). The
licensing requirement is called out clearly in each affected script and in this README.

---

## Supported versions

| Oracle version | Status |
|---|---|
| Oracle Database **11g** | ✅ Supported (index-usage tracking differs — noted in-script) |
| Oracle Database **12c** | ✅ Supported |
| Oracle Database **19c** | ✅ Supported |
| Oracle Database **21c** | ✅ Supported |

Single-instance and RAC (RAC-aware via GV$ views). Where behavior differs by version
(e.g., `DBA_INDEX_USAGE` on 12.2+ vs. `V$OBJECT_USAGE` monitoring on 11g/12.1), the
alternative is included inline.

---

## ⚠️ Licensing — AWR & ASH require the Diagnostics Pack

`awr_snapshot_report.sql` and `ash_analysis.sql`, and the historical section of
`segment_growth.sql`, query `DBA_HIST_*` / `V$ACTIVE_SESSION_HISTORY` /
`DBMS_WORKLOAD_REPOSITORY`, which require the Oracle **Diagnostics Pack** (a licensed
Enterprise Edition option). **Do not run them on a database not licensed for it.** The
remaining scripts use only base `V$`/`DBA_*` views and need no extra license. On
unlicensed systems, use **Statspack** plus the live V$ scripts here.

---

## ⚠️ Disclaimer — sanitized & generic by design

All scripts, sample outputs, and documentation are **fully sanitized and generic**. They
contain **no** real hostnames, IPs, SIDs, service names, schema contents, credentials, or
employer/company data. Every value in `sample_outputs/` is **fictional**, written to show
what a run looks like and how to read it. These are reference scripts for portfolio and
educational use — test in a non-production environment first.

---

## Script index

| Script | License | What it answers |
|---|---|---|
| [`top_sql.sql`](scripts/top_sql.sql) | Base | Heaviest cached SQL by blended cost (gets, reads, elapsed) |
| [`sql_by_cpu.sql`](scripts/sql_by_cpu.sql) | Base | Top SQL by CPU time, total and per-execution |
| [`sql_by_elapsed_time.sql`](scripts/sql_by_elapsed_time.sql) | Base | Top SQL by wall-clock time, split into CPU vs wait |
| [`active_sessions.sql`](scripts/active_sessions.sql) | Base | What every active session is doing now + blocking |
| [`wait_events.sql`](scripts/wait_events.sql) | Base | Instance wait profile by event and wait class |
| [`segment_growth.sql`](scripts/segment_growth.sql) | Base + *Diag Pack (hist.)* | Largest segments now; growth over the AWR window |
| [`index_usage.sql`](scripts/index_usage.sql) | Base | Unused, unusable, and invisible indexes |
| [`long_running_queries.sql`](scripts/long_running_queries.sql) | Base | Long operations with % complete and ETA; long-active sessions |
| [`undo_usage.sql`](scripts/undo_usage.sql) | Base | Undo usage, retention vs longest query (ORA-01555), top undo txns |
| [`awr_snapshot_report.sql`](scripts/awr_snapshot_report.sql) | **Diag Pack** | List snapshots + generate a full AWR report for a window |
| [`ash_analysis.sql`](scripts/ash_analysis.sql) | **Diag Pack** | Top events / SQL / sessions by DB time for a window |

A sanitized, annotated sample run of every script is in
[`sample_outputs/`](sample_outputs/). The samples are **deliberately consistent** — they
trace one realistic incident (a full-scan `COUNT(*)` plus an uncommitted batch) across
every script, showing how the tools corroborate one root cause.

---

## Usage

**Prerequisites:** SQL\*Plus or SQLcl and an account with `SELECT_CATALOG_ROLE` (or
explicit SELECT on the V$/DBA views each script uses). A read-only monitoring account is
ideal.

```
sqlplus monitor_user@//your_host:1521/your_service
SQL> @scripts/wait_events.sql
SQL> @scripts/top_sql.sql
```

**Recommended diagnostic order** (full method in
[docs/Performance Tuning Procedure.md](docs/Performance%20Tuning%20Procedure.md)):

1. `wait_events.sql` → classify the bottleneck (I/O vs CPU vs concurrency vs commit)
2. `active_sessions.sql` → see live activity and blocking
3. `sql_by_elapsed_time.sql` / `sql_by_cpu.sql` / `top_sql.sql` → find the SQL
4. `index_usage.sql`, `undo_usage.sql`, `segment_growth.sql` → root-cause detail
5. `awr_snapshot_report.sql` / `ash_analysis.sql` → historical confirmation (Diag Pack)

---

## Sample output

From `wait_events.sql` (fictional data):

```
=============== WAIT CLASS SUMMARY (incl. DB CPU) ======================

WAIT_CLASS         TIME_S    PCT
-------------- ---------- ------
User I/O         16,825.1   52.8
DB CPU            8,902.4   28.0
Application       4,002.7   12.6
```

From `ash_analysis.sql` (fictional data):

```
============= TOP SQL BY DB TIME (last 30 min) ==============

SQL_ID         DB_TIME_S    PCT
-------------- --------- ------
8gk2yq3m1xr4a      4,002   44.5
```

Each file in [`sample_outputs/`](sample_outputs/) ends with a short **"Read:"** note
explaining the diagnosis and next action.

---

## Operational Screenshots (Proof of Work)

"The database is slow" is a complaint, not a diagnosis. This section shows the scripts in this repository turning that complaint into a precise, defensible root cause — captured against a sanitized demo database (`ORADEMO`). Every value is fictional; there are no real hostnames, SIDs, schemas, or company data.

These five captures are deliberately one continuous investigation, read the way a principal DBA actually works: **top-down, DB-Time-first.** Start at the instance level (which wait class dominates?), narrow to the live sessions, rank the SQL, confirm with history — and watch every tool point at the *same* statement: `sql_id 8gk2yq3m1xr4a`, a full-scan `COUNT(*)` behind an uncommitted batch. Converging five independent views on one root cause is what separates tuning from guessing.

---

### 1 · Start at DB Time, not the symptom (`wait_events.sql`)

![Wait-event profile on ORADEMO showing the instance is I/O-bound, with db file scattered read dominating User I/O at 52.8%](screenshots/wait_events.png)

**Problem demonstrated.** Before touching any single query, the first question is *where is database time actually going?* Tuning a random slow query while the instance is bottlenecked elsewhere wastes effort on a symptom.

**What an experienced DBA concludes.** The instance is I/O-bound: 52.8% of DB Time is `User I/O`, and the single largest event is `db file scattered read` — multiblock reads, the fingerprint of **full table scans**. CPU (28%) and row-lock `Application` waits (12.6%) are secondary. That one screen sets the entire direction of the investigation: find what's full-scanning. The high average wait on `enq: TX` (33 ms) is also flagged as a concurrency thread to pull later.

**Troubleshooting takeaway.** Always classify the bottleneck by wait class before naming a culprit — I/O, CPU, concurrency, and commit waits each lead to completely different fixes. `db file scattered read` at the top almost always means a missing index or a plan that flipped to a full scan.

---

### 2 · Pin the spike to one SQL and one session (`ash_analysis.sql`)

![ASH analysis on ORADEMO attributing 44.5% of DB time in the last 30 minutes to a single SQL_ID run by one BATCH_USER session](screenshots/ash_analysis.png)

**Problem demonstrated.** A wait profile tells you *what* kind of time is being spent; it doesn't tell you *who*. ASH closes that gap — attributing DB time to specific statements and sessions inside a tight, recent window.

**What an experienced DBA concludes.** This is the differentiator. In the last 30 minutes, one statement — `8gk2yq3m1xr4a` — accounts for **44.5% of all DB time**, run by one session (`BATCH_USER 330,1145`), and the dominant event is the same full-scan I/O seen in screenshot 1. ASH converts "the system is slow" into "this exact SQL, this session, this wait, in this window" — the precise, time-bounded evidence you attach to a tuning recommendation and defend in a change review.

**Troubleshooting takeaway.** Reach for ASH when you need *who and when*, not just *what* — it's purpose-built for "what happened in those 30 minutes." (Note the licensing: ASH/AWR need the Diagnostics Pack; on unlicensed systems, Statspack plus the live V$ scripts here cover the same ground.)

---

### 3 · Rank the SQL and find the biggest win (`top_sql.sql`)

![Top SQL by blended cost on ORADEMO showing one statement with 21 million buffer gets per execution from a FULL hint](screenshots/top_sql.png)

**Problem demonstrated.** With the bottleneck class and the suspect session known, the next step is a hard ranking of the heaviest SQL — so effort goes to the one statement that actually moves the needle, not the ten that don't.

**What an experienced DBA concludes.** `8gk2yq3m1xr4a` dominates again, and now the *mechanism* is visible: **21 million buffer gets per execution** driven by an explicit `/*+ FULL(f) */` hint on `mail_event_fact`. That's not a database problem; it's one statement forcing a full scan on a large table. The fix is concrete — pull the plan with `DBMS_XPLAN`, confirm the scan, and add/repair the index or remove the hint. The script even hands you the next command to run.

**Troubleshooting takeaway.** Rank by a blended cost (gets, reads, elapsed) and read *per-execution* numbers, not just totals — a query run 142 times at 21M gets each is a very different fix from one run 400,000 times. Buffer gets per execution is often the fastest tell of a bad plan.

---

### 4 · Confirm with history before you recommend (`awr_snapshot_report.sql`)

![AWR report excerpt for ORADEMO showing DB Time far exceeding elapsed time, full-scan I/O at 45% of DB time, and the same SQL_ID ranked #1 by elapsed](screenshots/awr_snapshot_report.png)

**Problem demonstrated.** Live diagnostics show *now*; a recommendation needs *sustained, time-bounded evidence*. AWR provides the authoritative second opinion over a defined window — the numbers you put in front of a change board.

**What an experienced DBA concludes.** Read top-down, the report corroborates everything: DB Time of 3,640 minutes against 120 minutes elapsed means the system is heavily loaded (roughly 30 average active sessions); `db file scattered read` is 45% of DB Time in *Top Timed Events*; and `8gk2yq3m1xr4a` is #1 in *SQL ordered by Elapsed Time*. Three independent AWR sections agree with the live V$ and ASH findings. That convergence is what makes a tuning case bulletproof.

**Troubleshooting takeaway.** Read AWR in order — load profile, then Top Timed Events, then SQL ordered by Elapsed — and check DB Time against elapsed time first; a huge ratio tells you the system is saturated before you read a single SQL line. Use AWR to *confirm* a live finding, not to go fishing.

---

### 5 · Connect the slow query to the contention (`active_sessions.sql`)

![Live active sessions on ORADEMO showing two APP_USER sessions blocked by a BATCH_USER session that is ON CPU running the heavy query](screenshots/active_sessions.png)

**Problem demonstrated.** Two separate complaints — "reports are slow" and "the app is frozen" — often share one cause. This live view ties the performance problem and the contention problem together.

**What an experienced DBA concludes.** The whole story resolves on one screen: session `330,1145` (`BATCH_USER`) is `ON CPU` running the heavy `8gk2yq3m1xr4a`, and it is **also** the root blocker holding two `APP_USER` sessions in `enq: TX - row lock contention` for 12+ minutes — an uncommitted batch. So the I/O-bound instance and the row-lock waits aren't two incidents; they're one. The action is sequenced: resolve the blocker (commit/kill 330 with the owner's sign-off) to free the app *now*, then tune the query to stop it recurring.

**Troubleshooting takeaway.** Always check whether your top resource consumer is *also* a blocker — a single runaway session can degrade the whole instance and freeze applications at the same time. Fix the urgent contention first, then the underlying SQL; treating them as one root cause is the senior move.

---

> **All screenshots are fully sanitized and fictional.** `ORADEMO`, `BATCH_USER`, `mail_event_fact`, SQL_IDs like `8gk2yq3m1xr4a`, and every metric are illustrative demo data created for this portfolio — no production, employer, or confidential information is shown. The samples deliberately trace one incident across all five tools. Each capture mirrors the annotated output in [`sample_outputs/`](sample_outputs/), where every example ends with a **"Read:"** note explaining the diagnosis and next action. AWR/ASH captures require the Diagnostics Pack; see the licensing note above.

---

## Documentation

| Doc | Contents |
|---|---|
| [Performance Tuning Procedure](docs/Performance%20Tuning%20Procedure.md) | The top-down, DB-Time-first method, step by step |
| [AWR and ASH Guide](docs/AWR%20and%20ASH%20Guide.md) | What AWR/ASH are, when to use each, how to read them, licensing & free alternatives |
| [Troubleshooting Guide](docs/Troubleshooting%20Guide.md) | Nine common performance symptoms — cause and fix for each |

---

## Repository structure

```
oracle-performance-tuning/
├── README.md
├── LICENSE
├── .gitignore
├── scripts/             # 11 read-only diagnostic SQL scripts
├── sample_outputs/      # fictional, sanitized example output for each script
├── docs/                # tuning procedure, AWR/ASH guide, troubleshooting
└── screenshots/         # sanitized terminal/AWR captures — see "Operational Screenshots"
```

---

## Future enhancements

- **SQL tuning case study** — a sanitized before/after: slow query → diagnosis → fix →
  measured improvement (runtime and buffer gets), the single most persuasive artifact.
- **`DBMS_XPLAN` helper** — wrappers for `DISPLAY_CURSOR`, `DISPLAY_AWR`, and plan-diff.
- **SQL Plan Baseline cookbook** — capture, evolve, and lock plans to stop regressions.
- **PGA / TEMP advisory report** — work-area sizing from the advisors.
- **Statspack equivalents** — license-free versions of the AWR/ASH reports for SE.
- **AWR compare-periods report** — `AWR_DIFF_REPORT_HTML` between a good and bad window.

---

## License

Released under the [MIT License](LICENSE) — free to use, adapt, and share with
attribution.
