--------------------------------------------------------------------------------
-- Script:        ash_analysis.sql
-- Purpose:       Analyze Active Session History to find, for a chosen window, the
--                top wait events, the top SQL_IDs, and the busiest sessions BY DB TIME
--                -- the fastest way to answer "what made the database slow at 2pm?"
-- Compatibility: Oracle 11g, 12c, 19c, 21c.
-- *** LICENSING ***: ASH (V$ACTIVE_SESSION_HISTORY, DBA_HIST_ACTIVE_SESS_HISTORY)
--                requires the Oracle Diagnostics Pack. Do NOT run on an unlicensed
--                database. Without it, use active_sessions.sql for a live (free) view.
-- Privileges:    SELECT on V$ACTIVE_SESSION_HISTORY (recent, in-memory) and
--                DBA_HIST_ACTIVE_SESS_HISTORY (persisted) (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @ash_analysis.sql
--   -- Default window = last 30 minutes from V$ACTIVE_SESSION_HISTORY.
--   -- For an older window, switch the source to DBA_HIST_ACTIVE_SESS_HISTORY and
--   -- set sample_time bounds (commented inline).
--
-- Explanation:
--   * ASH samples active sessions once per second. Each sample ~ 1 second of DB time,
--     so COUNT(*) approximates seconds of DB time -- a powerful way to attribute load.
--   * "Top events" tells you the bottleneck CLASS (User I/O, Concurrency, CPU). "Top
--     SQL" tells you which statements consumed that time. "Top sessions" tells you who.
--     Together they pinpoint a transient spike that a cumulative view would average away.
--   * ASH excels for short, sharp problems (a 5-minute stall) that fall between hourly
--     AWR snapshots.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN event        FORMAT A34
COLUMN wait_class   FORMAT A16
COLUMN db_time_s    FORMAT 999,990
COLUMN pct          FORMAT 990.0
COLUMN sql_id       FORMAT A14
COLUMN session_id   FORMAT A12
COLUMN username     FORMAT A16

DEFINE minutes_back = 30

PROMPT
PROMPT ========= TOP ACTIVITY BY EVENT (last &minutes_back min, ASH) ==========
SELECT NVL(event, 'ON CPU')                          AS event,
       NVL(wait_class, 'CPU')                        AS wait_class,
       COUNT(*)                                      AS db_time_s,
       ROUND(COUNT(*) * 100 / SUM(COUNT(*)) OVER (), 1) AS pct
FROM   v$active_session_history
WHERE  sample_time > SYSTIMESTAMP - NUMTODSINTERVAL(&minutes_back, 'MINUTE')
GROUP  BY NVL(event,'ON CPU'), NVL(wait_class,'CPU')
ORDER  BY db_time_s DESC
FETCH FIRST 12 ROWS ONLY;

PROMPT
PROMPT ============= TOP SQL BY DB TIME (last &minutes_back min) ==============
SELECT sql_id,
       COUNT(*)                                      AS db_time_s,
       ROUND(COUNT(*) * 100 / SUM(COUNT(*)) OVER (), 1) AS pct
FROM   v$active_session_history
WHERE  sample_time > SYSTIMESTAMP - NUMTODSINTERVAL(&minutes_back, 'MINUTE')
  AND  sql_id IS NOT NULL
GROUP  BY sql_id
ORDER  BY db_time_s DESC
FETCH FIRST 12 ROWS ONLY;

PROMPT
PROMPT =========== TOP SESSIONS BY DB TIME (last &minutes_back min) ===========
SELECT h.session_id || ',' || h.session_serial# AS session_id,
       s.username,
       COUNT(*)                                  AS db_time_s
FROM   v$active_session_history h
LEFT   JOIN dba_users s ON s.user_id = h.user_id
WHERE  h.sample_time > SYSTIMESTAMP - NUMTODSINTERVAL(&minutes_back, 'MINUTE')
GROUP  BY h.session_id || ',' || h.session_serial#, s.username
ORDER  BY db_time_s DESC
FETCH FIRST 12 ROWS ONLY;

PROMPT
PROMPT -- For an OLDER window, repeat against DBA_HIST_ACTIVE_SESS_HISTORY with:
PROMPT --   WHERE sample_time BETWEEN TO_TIMESTAMP('2026-06-17 14:00','YYYY-MM-DD HH24:MI')
PROMPT --                         AND TO_TIMESTAMP('2026-06-17 14:30','YYYY-MM-DD HH24:MI')
PROMPT
SET FEEDBACK ON
