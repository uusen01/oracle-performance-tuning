--------------------------------------------------------------------------------
-- Script:        awr_snapshot_report.sql
-- Purpose:       List recent AWR snapshots and generate a full AWR report between two
--                snapshot IDs -- the definitive workload diff (load profile, top
--                waits, top SQL) for a chosen time window.
-- Compatibility: Oracle 11g, 12c, 19c, 21c.
-- *** LICENSING ***: AWR (DBA_HIST_*, DBMS_WORKLOAD_REPOSITORY) requires the Oracle
--                Diagnostics Pack (Enterprise Edition option). Do NOT run on a database
--                not licensed for it. If unlicensed, use Statspack instead (free).
-- Privileges:    SELECT on DBA_HIST_SNAPSHOT; EXECUTE on
--                DBMS_WORKLOAD_REPOSITORY; SELECT on the AWR report table function.
--
-- Example execution:
--   SQL> @awr_snapshot_report.sql
--   -- 1) Note the begin/end snap IDs from the list.
--   -- 2) Set the two DEFINE values below and re-run, OR run the report block directly.
--
-- Explanation:
--   * AWR captures a snapshot of cumulative stats (by default hourly, retained ~8 days).
--     A report between two snaps shows the DELTA -- exactly what happened in that window,
--     which is far more useful than cumulative-since-startup numbers.
--   * Read an AWR report top-down: DB Time / load profile -> Top Timed Events (the wait
--     bottleneck) -> SQL ordered by Elapsed/CPU/Gets (the statements to tune).
--   * Pick a window that brackets the slow period; comparing a slow window to a known-
--     good baseline window is the fastest way to spot what changed.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data. Instance/DBID
--                are resolved at runtime; snap IDs are placeholders.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN snap_id     FORMAT 999990
COLUMN begin_time  FORMAT A20
COLUMN end_time    FORMAT A20
COLUMN instance    FORMAT A10

PROMPT
PROMPT ================ RECENT AWR SNAPSHOTS (LAST 2 DAYS) ====================
SELECT s.snap_id,
       s.instance_number                                       AS instance,
       TO_CHAR(s.begin_interval_time, 'YYYY-MM-DD HH24:MI')    AS begin_time,
       TO_CHAR(s.end_interval_time,   'YYYY-MM-DD HH24:MI')    AS end_time
FROM   dba_hist_snapshot s
WHERE  s.begin_interval_time > SYSDATE - 2
ORDER  BY s.snap_id;

-- ----------------------------------------------------------------------------
-- Set the window, then the block below produces the full HTML AWR report.
-- ----------------------------------------------------------------------------
DEFINE begin_snap = 4830
DEFINE end_snap   = 4832

COLUMN output FORMAT A120
SET HEADING OFF
SET LINESIZE 1500
SET LONG 1000000
SET LONGCHUNKSIZE 1000000
SET TRIMSPOOL ON

PROMPT
PROMPT ====== AWR REPORT (snaps &begin_snap -> &end_snap) -- spool to a file ======
SPOOL awr_report_&begin_snap._&end_snap..html
SELECT output
FROM   TABLE(DBMS_WORKLOAD_REPOSITORY.AWR_REPORT_HTML(
                 l_dbid    => (SELECT dbid FROM v$database),
                 l_inst_num=> (SELECT instance_number FROM v$instance),
                 l_bid     => &begin_snap,
                 l_eid     => &end_snap));
SPOOL OFF

SET HEADING ON
SET FEEDBACK ON
PROMPT
PROMPT (Open the spooled awr_report_<b>_<e>.html in a browser. For a text report use
PROMPT  AWR_REPORT_TEXT instead of AWR_REPORT_HTML.)
