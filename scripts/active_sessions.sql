--------------------------------------------------------------------------------
-- Script:        active_sessions.sql
-- Purpose:       Show what every ACTIVE session is doing right now -- state (CPU vs
--                waiting), wait event and class, the SQL_ID, and any blocking session
--                -- the real-time "what is the database busy on" view.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads GV$ views only -- no Diagnostics
--                Pack license required. RAC-aware.
-- Privileges:    SELECT on GV$SESSION, GV$SQL (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @active_sessions.sql
--
-- Explanation:
--   * STATE = 'ON CPU' means the session is computing; 'WAITING' means it is blocked
--     on the shown EVENT (with its WAIT_CLASS: User I/O, Concurrency, Commit, etc.).
--   * BLOCKING_SESSION pinpoints lock contention without a separate query -- a session
--     waiting on 'enq: TX - row lock contention' with a blocker is the classic hang.
--   * Section 2 summarizes active sessions by wait class, giving an instant profile of
--     where time is going (CPU-bound vs I/O-bound vs contention).
--   * This is the live counterpart to ASH; for historical analysis use ash_analysis.sql.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 220
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN session_id   FORMAT A14
COLUMN username     FORMAT A16
COLUMN state        FORMAT A8
COLUMN event        FORMAT A30
COLUMN wait_class   FORMAT A14
COLUMN secs         FORMAT 999,990
COLUMN sql_id       FORMAT A14
COLUMN blocker      FORMAT A12
COLUMN sessions     FORMAT 999,990

PROMPT
PROMPT ====================== ACTIVE SESSIONS (LIVE) ==========================
SELECT s.inst_id || ':' || s.sid || ',' || s.serial#       AS session_id,
       s.username,
       DECODE(s.state, 'WAITING', 'WAITING', 'ON CPU')      AS state,
       CASE WHEN s.state = 'WAITING' THEN s.event ELSE 'ON CPU' END AS event,
       s.wait_class,
       s.seconds_in_wait                                    AS secs,
       s.sql_id,
       NVL(TO_CHAR(s.blocking_session), '-')                AS blocker
FROM   gv$session s
WHERE  s.type = 'USER'
  AND  s.status = 'ACTIVE'
  AND  s.username IS NOT NULL
ORDER  BY s.state, s.seconds_in_wait DESC;

PROMPT
PROMPT ================= ACTIVE SESSIONS BY WAIT CLASS ========================
SELECT NVL(wait_class, 'CPU/none') AS wait_class,
       COUNT(*)                    AS sessions
FROM   gv$session
WHERE  type = 'USER'
  AND  status = 'ACTIVE'
GROUP  BY NVL(wait_class, 'CPU/none')
ORDER  BY sessions DESC;

PROMPT
SET FEEDBACK ON
