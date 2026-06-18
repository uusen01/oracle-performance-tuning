--------------------------------------------------------------------------------
-- Script:        wait_events.sql
-- Purpose:       Profile where the instance spends non-idle time -- top wait events
--                and a wait-class summary from system-wide cumulative stats -- to
--                classify a performance problem as I/O, concurrency, commit, or CPU.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads V$ views only -- no Diagnostics
--                Pack license required.
-- Privileges:    SELECT on V$SYSTEM_EVENT, V$EVENT_NAME, V$SYS_TIME_MODEL,
--                V$SYSTEM_WAIT_CLASS (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @wait_events.sql
--
-- Explanation:
--   * V$SYSTEM_EVENT is cumulative since instance startup. For a point-in-time picture
--     during an incident, run this twice a few minutes apart and compare the deltas,
--     or use an AWR report (awr_snapshot_report.sql) which already diffs two snapshots.
--   * Idle events (e.g., 'SQL*Net message from client') are excluded so the ranking
--     reflects real work the database waited on.
--   * The wait-class summary plus DB CPU from the time model gives the headline:
--     is time dominated by User I/O, Concurrency (latches/locks), Commit (log file
--     sync), or CPU? That single answer drives the whole tuning direction.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN event        FORMAT A38
COLUMN wait_class   FORMAT A16
COLUMN waits        FORMAT 999,999,999,990
COLUMN time_s       FORMAT 999,999,990.0
COLUMN avg_ms       FORMAT 999,990.00
COLUMN pct          FORMAT 990.0

PROMPT
PROMPT =================== TOP NON-IDLE WAIT EVENTS ===========================
SELECT * FROM (
    SELECT e.event,
           e.wait_class,
           e.total_waits                        AS waits,
           ROUND(e.time_waited_micro / 1e6, 1)  AS time_s,
           ROUND(e.time_waited_micro / 1000 /
                 GREATEST(e.total_waits, 1), 2)  AS avg_ms
    FROM   v$system_event e
    WHERE  e.wait_class <> 'Idle'
    ORDER  BY e.time_waited_micro DESC
)
WHERE ROWNUM <= 15;

PROMPT
PROMPT =============== WAIT CLASS SUMMARY (incl. DB CPU) ======================
SELECT wait_class,
       ROUND(time_s, 1) AS time_s,
       ROUND(time_s * 100 / SUM(time_s) OVER (), 1) AS pct
FROM (
    SELECT wait_class, time_waited / 100 AS time_s     -- centiseconds -> seconds
      FROM v$system_wait_class
     WHERE wait_class <> 'Idle'
    UNION ALL
    SELECT 'DB CPU', value / 1e6                         -- microseconds -> seconds
      FROM v$sys_time_model
     WHERE stat_name = 'DB CPU'
)
ORDER BY time_s DESC;

PROMPT
SET FEEDBACK ON
