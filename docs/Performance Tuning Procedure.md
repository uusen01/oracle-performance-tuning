# Oracle Performance Tuning Procedure

A disciplined, repeatable method for diagnosing and resolving Oracle performance
problems on 11g/12c/19c/21c using the scripts in this repository. The approach is
**top-down and evidence-based**: measure where time goes before changing anything, then
target the single biggest contributor.

> **Scope:** single-instance and RAC. Several scripts (AWR/ASH) require the Oracle
> Diagnostics Pack — see the README licensing note. All examples use placeholders and
> fictional data; nothing references any real or confidential system.

---

## The golden rule: tune by DB Time, not by hunch

Performance work fails when it starts from guesses ("add more memory," "rebuild all
indexes"). It succeeds when it starts from **measurement**: of the total time the
database spent working, where did it go — CPU, I/O, locking, commits? Fix the largest
slice first, re-measure, repeat. One well-targeted change usually beats ten speculative
ones.

---

## Step 1 — Define the problem precisely

Before opening a script, answer:

- **What is slow** — a specific report/transaction, a batch window, or the whole
  instance? "Everything is slow" and "this one screen is slow" lead to different paths.
- **When** — now (live triage) or a past window (use AWR/ASH for history)?
- **Compared to what** — is there a known-good baseline (yesterday, last week)? A diff
  against a good period is the fastest route to "what changed."

---

## Step 2 — Profile where time goes (instance level)

Start broad to classify the bottleneck.

| Script | Tells you |
|---|---|
| `wait_events.sql` | The wait-class profile: I/O vs CPU vs Concurrency vs Commit |
| `active_sessions.sql` | What sessions are doing **right now**, and any blocking |
| `awr_snapshot_report.sql` | The same, time-bounded, for a past window (Diagnostics Pack) |
| `ash_analysis.sql` | Short spikes that fall between AWR snapshots (Diagnostics Pack) |

The output of this step is a single sentence: *"X% of DB time is going to [wait class],
driven by [event]."* That sentence dictates everything after it.

---

## Step 3 — Find the responsible SQL

Once you know the bottleneck class, find the statements causing it.

| If the bottleneck is… | Use | Look for |
|---|---|---|
| CPU | `sql_by_cpu.sql` | High CPU/exec → excessive logical I/O from a bad plan |
| Wall-clock slowness | `sql_by_elapsed_time.sql` | High elapsed, split into CPU vs wait |
| Mixed / general | `top_sql.sql` | Blended cost ranking of cached SQL |
| Long operations | `long_running_queries.sql` | "Stuck vs still working" with % complete |

Capture the offending `SQL_ID` and pull its plan:
`SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR('<sql_id>'));`

---

## Step 4 — Diagnose the root cause

Common patterns and the script that exposes them:

- **Full scans / scattered reads** (`top_sql`, `wait_events`): missing/ unusable index,
  stale statistics, a `FULL` hint, or a non-sargable predicate.
- **Index problems** (`index_usage.sql`): unused indexes slowing DML; unusable/invisible
  indexes the optimizer skips.
- **Locking** (`active_sessions`, `long_running_queries`): an uncommitted transaction
  blocking others — usually an application/batch issue, not a DB tuning one.
- **Undo / ORA-01555** (`undo_usage.sql`): long queries vs short undo retention, or a
  huge uncommitted transaction.
- **Segment/space-driven I/O** (`segment_growth.sql`): a giant, fast-growing table that
  should be partitioned or archived.

---

## Step 5 — Apply ONE change, then re-measure

Make a single, reversible change and measure its effect before the next:

- Add or repair an index; gather fresh statistics
  (`DBMS_STATS.GATHER_TABLE_STATS`).
- Rewrite the SQL or remove a bad hint; consider a SQL plan baseline to lock a good plan.
- Partition a large fact/history table for pruning and faster purges.
- Right-size undo / PGA / TEMP where the evidence supports it.
- Fix the application behavior (commit cadence, connection pool) when that is the cause.

Re-run the Step 2/3 scripts and confirm the targeted slice of DB Time actually shrank.

---

## Step 6 — Document and bank the win

Record the before/after numbers (elapsed time, buffer gets, DB Time %, wait class). This
does three things: proves the fix worked, builds a baseline for next time, and turns a
fire-fight into a defensible, repeatable result. Quantified improvements
("report runtime 29s → 0.4s; buffer gets 21M → 4k per execution") are exactly what makes
a tuning case credible.

---

## Anti-patterns to avoid

- **Changing many things at once** — you won't know what helped or hurt.
- **Rebuilding indexes reflexively** — rarely the real fix; measure first.
- **Bumping memory/parameters blindly** — treat the bottleneck the evidence shows, not
  the one you assume.
- **Tuning a statement that isn't in the top of DB Time** — effort spent off the
  critical path yields no felt improvement.

See **AWR and ASH Guide.md** for how to read those reports, and **Troubleshooting
Guide.md** for specific symptoms (ORA-01555, latch contention, parsing, etc.).
