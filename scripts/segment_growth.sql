--------------------------------------------------------------------------------
-- Script:        segment_growth.sql
-- Purpose:       Identify the largest segments and (where the Diagnostics Pack is
--                licensed) their growth over time, so capacity and tuning effort focus
--                on the objects that actually drive space and I/O.
-- Compatibility: Oracle 11g, 12c, 19c, 21c.
-- Licensing:     Section 1 (current size) reads DBA_SEGMENTS -- NO license needed.
--                Section 2 (historical growth) reads DBA_HIST_SEG_STAT / SEG_STAT_OBJ
--                which require the Oracle Diagnostics Pack. Comment it out if unlicensed.
-- Privileges:    SELECT on DBA_SEGMENTS; for Section 2, on DBA_HIST_* views.
--
-- Example execution:
--   SQL> @segment_growth.sql
--
-- Explanation:
--   * Section 1 ranks the biggest tables and indexes now -- the objects whose scans
--     and DML dominate I/O and whose growth pressures storage.
--   * Section 2 compares space usage between the earliest and latest AWR snapshots in
--     the retention window to show which segments are growing fastest -- the signal for
--     partitioning, archiving, or an index/stat review before they become a problem.
--   * Fast-growing fact/history tables are prime candidates for partitioning, which
--     also enables partition pruning and faster purges.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data. Owner/segment
--                names are generic placeholders.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN owner        FORMAT A18
COLUMN segment_name FORMAT A30
COLUMN segment_type FORMAT A14
COLUMN size_gb      FORMAT 999,990.00
COLUMN growth_gb    FORMAT 999,990.00

PROMPT
PROMPT ===================== LARGEST SEGMENTS (CURRENT) =======================
SELECT * FROM (
    SELECT owner,
           segment_name,
           segment_type,
           ROUND(SUM(bytes)/1024/1024/1024, 2) AS size_gb
    FROM   dba_segments
    WHERE  owner NOT IN ('SYS','SYSTEM','SYSAUX','DBSNMP','OUTLN')
    GROUP  BY owner, segment_name, segment_type
    ORDER  BY SUM(bytes) DESC
)
WHERE ROWNUM <= 20;

PROMPT
PROMPT ======= SEGMENT GROWTH OVER AWR WINDOW (Diagnostics Pack only) =========
-- Comment out this block if the Diagnostics Pack is NOT licensed.
SELECT * FROM (
    SELECT o.owner,
           o.object_name                                       AS segment_name,
           o.object_type                                       AS segment_type,
           ROUND((MAX(s.space_used_total) - MIN(s.space_used_total))
                 /1024/1024/1024, 2)                           AS growth_gb
    FROM   dba_hist_seg_stat      s
    JOIN   dba_hist_seg_stat_obj  o
           ON  o.dbid = s.dbid
           AND o.ts#  = s.ts#
           AND o.obj# = s.obj#
           AND o.dataobj# = s.dataobj#
    WHERE  o.owner NOT IN ('SYS','SYSTEM','SYSAUX','DBSNMP','OUTLN')
    GROUP  BY o.owner, o.object_name, o.object_type
    HAVING (MAX(s.space_used_total) - MIN(s.space_used_total)) > 0
    ORDER  BY growth_gb DESC
)
WHERE ROWNUM <= 20;

PROMPT
SET FEEDBACK ON
