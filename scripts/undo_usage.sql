--------------------------------------------------------------------------------
-- Script:        undo_usage.sql
-- Purpose:       Report undo tablespace usage, current undo retention vs the longest
--                query, and the sessions/transactions generating the most undo, to
--                diagnose ORA-01555 ("snapshot too old") and ORA-30036 (unable to
--                extend undo).
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads V$ views -- no Diagnostics Pack
--                license required.
-- Privileges:    SELECT on V$UNDOSTAT, DBA_UNDO_EXTENTS, V$TRANSACTION, V$SESSION,
--                V$PARAMETER (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @undo_usage.sql
--
-- Explanation:
--   * Section 1 shows undo space by status (ACTIVE = in-use by open txns, UNEXPIRED =
--     retained for consistent reads, EXPIRED = reusable). A high ACTIVE share means
--     large/long open transactions.
--   * Section 2 compares the configured UNDO_RETENTION and the recent MAXQUERYLEN
--     (longest query) from V$UNDOSTAT. If a query runs longer than undo can be retained,
--     ORA-01555 results -- the fix is more undo space, higher retention, or tuning the
--     long query.
--   * Section 3 lists the transactions/sessions generating the most undo right now --
--     the offenders behind undo pressure (often an un-committed batch).
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN tablespace_name FORMAT A20
COLUMN status          FORMAT A12
COLUMN gb              FORMAT 999,990.00
COLUMN parameter       FORMAT A28
COLUMN value           FORMAT A20
COLUMN session_id      FORMAT A14
COLUMN username        FORMAT A16
COLUMN undo_blocks     FORMAT 999,999,990
COLUMN used_undo_mb    FORMAT 999,990

PROMPT
PROMPT =================== UNDO SPACE BY STATUS ===============================
SELECT tablespace_name,
       status,
       ROUND(SUM(bytes)/1024/1024/1024, 2) AS gb
FROM   dba_undo_extents
GROUP  BY tablespace_name, status
ORDER  BY tablespace_name, status;

PROMPT
PROMPT ============ UNDO RETENTION vs LONGEST QUERY (LAST 24h) ================
SELECT 'UNDO_RETENTION (sec, configured)' AS parameter, value
  FROM v$parameter WHERE name = 'undo_retention'
UNION ALL
SELECT 'MAX QUERY LENGTH (sec, observed)',
       TO_CHAR(MAX(maxquerylen))
  FROM v$undostat
 WHERE begin_time > SYSDATE - 1
UNION ALL
SELECT 'TUNED UNDO RETENTION (sec, recent)',
       TO_CHAR(MAX(tuned_undoretention))
  FROM v$undostat
 WHERE begin_time > SYSDATE - 1;

PROMPT
PROMPT =============== TOP UNDO-GENERATING TRANSACTIONS (LIVE) ================
SELECT s.inst_id || ':' || s.sid || ',' || s.serial#   AS session_id,
       s.username,
       t.used_ublk                                      AS undo_blocks,
       ROUND(t.used_ublk * (SELECT value FROM v$parameter WHERE name='db_block_size')
             /1024/1024)                                AS used_undo_mb,
       s.sql_id
FROM   gv$transaction t
JOIN   gv$session s ON s.saddr = t.ses_addr
                    AND s.inst_id = t.inst_id
ORDER  BY t.used_ublk DESC
FETCH FIRST 15 ROWS ONLY;

PROMPT
SET FEEDBACK ON
