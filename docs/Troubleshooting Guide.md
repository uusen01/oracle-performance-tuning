# Oracle Performance Troubleshooting Guide

The performance problems a DBA most often faces, the script in this repository that
exposes each, the likely root cause, and how to resolve it. Commands are templates —
adapt names and apply under change control on your own environment.

> All examples use placeholders/fictional data. Nothing references any real or
> confidential system.

---

## 1. A single query is suddenly slow

**Detected by:** `top_sql.sql`, `sql_by_elapsed_time.sql`.
**Likely cause:** a plan change (stale or newly-gathered stats), a missing/dropped index,
or data growth pushing the optimizer to a full scan.

**Resolve:**
- Pull the plan: `SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR('<sql_id>'));`
- If stats are stale: `EXEC DBMS_STATS.GATHER_TABLE_STATS('<owner>','<table>');`
- If a good plan existed before, lock it with a SQL Plan Baseline
  (`DBMS_SPM.LOAD_PLANS_FROM_CURSOR_CACHE`).
- Add/repair the index the predicate needs; remove any inappropriate `FULL`/hint.

---

## 2. Whole instance is CPU-bound

**Detected by:** `wait_events.sql` (DB CPU dominant), `sql_by_cpu.sql`.
**Likely cause:** one or a few statements doing massive logical I/O (buffer gets) from a
bad plan — CPU spent walking blocks.

**Resolve:**
- Identify top CPU SQL and reduce its logical I/O (index, better plan, fewer executions).
- Look for high `executions` with modest per-exec cost — sometimes the fix is caching or
  calling the statement less, not tuning the statement.
- Only consider adding CPU once the top offenders are addressed.

---

## 3. Whole instance is I/O-bound (db file scattered/sequential read)

**Detected by:** `wait_events.sql` (User I/O dominant).
**Likely cause:** full scans (`scattered read`) from missing indexes/poor plans, or
heavy single-block access (`sequential read`) from inefficient index usage.

**Resolve:**
- Map the wait to SQL via `ash_analysis.sql` / AWR "SQL ordered by reads."
- Eliminate unnecessary full scans (index, partition pruning via `segment_growth.sql`
  candidates).
- Confirm statistics are current so the optimizer costs access paths correctly.

---

## 4. Sessions blocked / application "hangs"

**Detected by:** `active_sessions.sql`, `long_running_queries.sql` (waiters on
`enq: TX - row lock contention` with a blocker).
**Likely cause:** an uncommitted transaction (often a batch) holding row/table locks.

**Resolve:**
- Identify the **root blocker** (blocks others, not itself blocked).
- The durable fix is application behavior — commit cadence, shorter transactions.
- To clear immediately, with the owner's confirmation:
  `ALTER SYSTEM KILL SESSION '<sid>,<serial#>,@<inst_id>' IMMEDIATE;`

---

## 5. ORA-01555 "snapshot too old"

**Detected by:** `undo_usage.sql` (MAXQUERYLEN > tuned undo retention; high ACTIVE undo).
**Likely cause:** a long-running query needs read-consistency further back than undo is
retained, often combined with heavy DML aging out undo, or a huge uncommitted batch.

**Resolve:**
- Increase undo space and/or `UNDO_RETENTION` to exceed your longest query.
- Tune the long query so it finishes within retention.
- Break giant transactions into committed chunks so they stop pinning undo.

---

## 6. ORA-01652 "unable to extend temp segment"

**Detected by:** (this repo's health-checks `temp_usage.sql`); shows up here as slow
sorts/hash joins in `sql_by_elapsed_time.sql`.
**Likely cause:** a large sort/hash spilling to TEMP — usually a missing index forcing a
big sort, or a query processing far more rows than necessary.

**Resolve:**
- Tune the SQL to reduce the sort/hash (index for ORDER BY/GROUP BY, better join order).
- If the workload legitimately needs it, add a tempfile / enlarge TEMP.

---

## 7. Latch / "cache buffers chains" contention

**Detected by:** `wait_events.sql` (Concurrency class; `latch: cache buffers chains`).
**Likely cause:** many sessions hammering the same hot blocks — frequently a query run
at high frequency doing large logical I/O on a small set of blocks.

**Resolve:**
- Find and tune the high-frequency, high-gets SQL (`sql_by_cpu.sql` / `top_sql.sql`) —
  reducing logical I/O reduces latch pressure directly.
- Consider application changes (caching, fewer round-trips) for extremely hot lookups.

---

## 8. Unused / harmful indexes slowing DML

**Detected by:** `index_usage.sql`.
**Likely cause:** indexes that no query uses still must be maintained on every
INSERT/UPDATE/DELETE, and unusable indexes are silently skipped by the optimizer.

**Resolve:**
- Confirm zero usage across full business cycles (including quarter-end jobs), then drop.
- Rebuild or drop `UNUSABLE` indexes; decide whether `INVISIBLE` ones should be made
  visible or removed.

---

## 9. Excessive hard parsing (literals instead of binds)

**Detected by:** `wait_events.sql` (`library cache: mutex X`, high CPU in parsing);
many near-identical SQL_IDs in `top_sql.sql`.
**Likely cause:** the application uses literal values instead of bind variables, forcing
a hard parse per statement.

**Resolve:**
- The right fix is binds in the application code.
- As mitigation, `CURSOR_SHARING = FORCE` can help, but test — it has plan side effects.

---

## General method

1. **Measure first** with the instance-level scripts; name the dominant wait class.
2. **Attribute** it to specific SQL/sessions with the SQL and ASH scripts.
3. **Change one thing**, re-measure, and confirm the targeted DB-time slice shrank.
4. **Document** before/after numbers.

See **Performance Tuning Procedure.md** for the full method and **AWR and ASH Guide.md**
for reading those reports.
