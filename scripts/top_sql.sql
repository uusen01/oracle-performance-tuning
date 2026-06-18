--------------------------------------------------------------------------------
-- Script:        top_sql.sql
-- Purpose:       Surface the heaviest SQL currently in the shared pool ranked by a
--                blended cost (buffer gets, disk reads, executions, elapsed) so a DBA
--                can quickly find the statements worth tuning first.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads V$SQL only -- no Diagnostics Pack
--                license required.
-- Privileges:    SELECT on V$SQL, V$SQLAREA (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @top_sql.sql
--
-- Explanation:
--   * V$SQL holds statistics for cursors still cached, so this is a "right now /
--     recent" view -- ideal for live triage. For historical top SQL across snapshots
--     use awr_snapshot_report.sql / ash_analysis.sql (Diagnostics Pack).
--   * Per-execution metrics (gets/exec, reads/exec) matter more than raw totals: a
--     statement run millions of times with modest per-exec cost can outweigh one
--     expensive ad-hoc query. Both are shown.
--   * Use the SQL_ID with DBMS_XPLAN.DISPLAY_CURSOR to pull the live execution plan
--     before deciding on indexes, stats, or a rewrite.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data. SQL text is
--                truncated; parsing schema names come from the live instance.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN sql_id        FORMAT A14
COLUMN parsing_schema FORMAT A16
COLUMN execs         FORMAT 999,999,990
COLUMN gets_per_exec FORMAT 999,999,990
COLUMN reads_per_exec FORMAT 999,999,990
COLUMN elapsed_s     FORMAT 999,990.0
COLUMN cpu_s         FORMAT 999,990.0
COLUMN sql_text      FORMAT A44 WORD_WRAPPED

PROMPT
PROMPT =============== TOP SQL IN SHARED POOL (BLENDED COST) ===================
SELECT * FROM (
    SELECT sql_id,
           parsing_schema_name                                   AS parsing_schema,
           executions                                            AS execs,
           buffer_gets / GREATEST(executions, 1)                 AS gets_per_exec,
           disk_reads  / GREATEST(executions, 1)                 AS reads_per_exec,
           ROUND(elapsed_time / 1e6, 1)                          AS elapsed_s,
           ROUND(cpu_time     / 1e6, 1)                          AS cpu_s,
           SUBSTR(sql_text, 1, 44)                               AS sql_text
    FROM   v$sqlarea
    WHERE  parsing_schema_name NOT IN ('SYS','SYSTEM','DBSNMP','SYSMAN')
    ORDER  BY (buffer_gets + disk_reads * 10 + elapsed_time / 1e4) DESC
)
WHERE ROWNUM <= 20;

PROMPT
PROMPT (Pull a plan with: SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR('<sql_id>')); )
PROMPT
SET FEEDBACK ON
