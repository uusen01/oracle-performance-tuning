--------------------------------------------------------------------------------
-- Script:        index_usage.sql
-- Purpose:       Find indexes that are NOT being used (dead weight that slows DML and
--                wastes space) and surface unusable/invisible indexes, to guide an
--                index-rationalization effort.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. NOTE: index usage tracking differs by
--                version -- see Explanation. No Diagnostics Pack license required.
-- Privileges:    SELECT on DBA_INDEXES, DBA_OBJECTS; on 12.2+ DBA_INDEX_USAGE;
--                on 11g/12.1 V$OBJECT_USAGE (after ALTER INDEX ... MONITORING USAGE).
--
-- Example execution:
--   SQL> @index_usage.sql
--
-- Explanation:
--   * Unused indexes add cost to every INSERT/UPDATE/DELETE and consume space and
--     buffer cache for no query benefit. Identifying and dropping them is one of the
--     highest-ROI, lowest-risk tuning actions.
--   * Oracle 12.2+ tracks usage automatically in DBA_INDEX_USAGE (Section A). On 11g
--     and 12.1 you must first enable monitoring per index
--     (ALTER INDEX <ix> MONITORING USAGE;) and read V$OBJECT_USAGE (Section B).
--   * Section C lists UNUSABLE and INVISIBLE indexes -- unusable indexes are skipped by
--     the optimizer (often left after a partition op) and invisible ones are
--     maintained but ignored by plans; both are worth reviewing.
--   * Validate against application/seasonal workloads before dropping -- an index may
--     be used only by quarter-end jobs.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN owner        FORMAT A18
COLUMN index_name   FORMAT A30
COLUMN table_name   FORMAT A28
COLUMN used         FORMAT A6
COLUMN total_access FORMAT 999,999,990
COLUMN status       FORMAT A12
COLUMN visibility   FORMAT A10
COLUMN last_used    FORMAT A12

PROMPT
PROMPT ====== SECTION A: UNUSED INDEXES (Oracle 12.2+ : DBA_INDEX_USAGE) =======
-- On 12.2+ this lists indexes with zero recorded accesses.
SELECT iu.owner,
       iu.name           AS index_name,
       iu.total_access_count AS total_access,
       TO_CHAR(iu.last_used, 'YYYY-MM-DD') AS last_used
FROM   dba_index_usage iu
WHERE  iu.owner NOT IN ('SYS','SYSTEM','SYSAUX','DBSNMP')
  AND  iu.total_access_count = 0
ORDER  BY iu.owner, iu.name;

PROMPT
PROMPT == SECTION B: 11g / 12.1 USAGE (requires ALTER INDEX ... MONITORING USAGE) ==
-- Enable first, e.g.:  ALTER INDEX <owner>.<index> MONITORING USAGE;
SELECT u.index_name,
       u.table_name,
       u.monitoring,
       u.used,
       u.start_monitoring
FROM   v$object_usage u
ORDER  BY u.used, u.index_name;

PROMPT
PROMPT ========= SECTION C: UNUSABLE / INVISIBLE INDEXES ======================
SELECT owner,
       index_name,
       table_name,
       status,
       visibility
FROM   dba_indexes
WHERE  owner NOT IN ('SYS','SYSTEM','SYSAUX','DBSNMP')
  AND  (status = 'UNUSABLE' OR visibility = 'INVISIBLE')
ORDER  BY owner, table_name, index_name;

PROMPT
SET FEEDBACK ON
