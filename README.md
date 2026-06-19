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
└── screenshots/         # (optional) terminal/AWR captures for the portfolio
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
