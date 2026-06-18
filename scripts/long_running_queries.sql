--------------------------------------------------------------------------------
-- Script:        long_running_queries.sql
-- Purpose:       Show currently long-running operations with their live progress and
--                estimated time remaining (from V$SESSION_LONGOPS), plus long-active
--                sessions, so a DBA can tell "stuck" from "still working" during an
--                incident.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads V$ views only -- no Diagnostics
--                Pack license required. RAC-aware.
-- Privileges:    SELECT on GV$SESSION_LONGOPS, GV$SESSION, GV$SQL
--                (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @long_running_queries.sql
--
-- Explanation:
--   * V$SESSION_LONGOPS tracks operations Oracle expects to run more than ~6 seconds
--     (full scans, sorts, RMAN, gather stats). SOFAR/TOTALWORK gives % complete and
--     TIME_REMAINING estimates seconds to finish -- the difference between "kill it"
--     and "let it finish."
--   * Section 2 lists user sessions ACTIVE for a long time even if not registered as a
--     longop, with the SQL_ID and current wait, catching queries that are slow for a
--     different reason (blocking, bad plan).
--   * Pair with active_sessions.sql (what they wait on) and the elapsed/CPU scripts
--     (which statement to tune).
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 220
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN session_id   FORMAT A14
COLUMN username     FORMAT A16
COLUMN operation    FORMAT A28
COLUMN pct_done     FORMAT 990.0
COLUMN elapsed_s    FORMAT 999,990
COLUMN remaining_s  FORMAT 999,990
COLUMN sql_id       FORMAT A14
COLUMN event        FORMAT A28
COLUMN active_secs  FORMAT 999,990

PROMPT
PROMPT ============== LONG OPERATIONS IN PROGRESS (LONGOPS) ===================
SELECT l.inst_id || ':' || l.sid || ',' || l.serial#   AS session_id,
       s.username,
       l.opname                                         AS operation,
       ROUND(l.sofar * 100 / GREATEST(l.totalwork,1),1) AS pct_done,
       l.elapsed_seconds                                AS elapsed_s,
       l.time_remaining                                 AS remaining_s,
       l.sql_id
FROM   gv$session_longops l
JOIN   gv$session s ON s.sid = l.sid
                    AND s.serial# = l.serial#
                    AND s.inst_id = l.inst_id
WHERE  l.sofar < l.totalwork           -- still running
ORDER  BY l.time_remaining DESC;

PROMPT
PROMPT =============== LONG-ACTIVE SESSIONS (> 60s ACTIVE) ====================
SELECT s.inst_id || ':' || s.sid || ',' || s.serial#   AS session_id,
       s.username,
       s.last_call_et                                   AS active_secs,
       s.sql_id,
       CASE WHEN s.state = 'WAITING' THEN s.event ELSE 'ON CPU' END AS event
FROM   gv$session s
WHERE  s.type = 'USER'
  AND  s.status = 'ACTIVE'
  AND  s.username IS NOT NULL
  AND  s.last_call_et > 60
ORDER  BY s.last_call_et DESC;

PROMPT
SET FEEDBACK ON
