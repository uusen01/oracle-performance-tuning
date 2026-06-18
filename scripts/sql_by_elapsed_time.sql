--------------------------------------------------------------------------------
-- Script:        sql_by_elapsed_time.sql
-- Purpose:       Rank cached SQL by total and per-execution elapsed (wall-clock) time
--                and decompose it into CPU vs wait, so the statements users actually
--                feel as "slow" rise to the top.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads V$SQL only -- no Diagnostics Pack
--                license required.
-- Privileges:    SELECT on V$SQL (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @sql_by_elapsed_time.sql
--
-- Explanation:
--   * Elapsed time is what end users experience. A statement can be cheap on CPU yet
--     slow because it waits on I/O, locks, or commits -- this script splits elapsed
--     into CPU time and "wait/other" time so you know which direction to tune.
--   * WAIT_S = elapsed - cpu (clamped at 0). High wait time routes you to
--     wait_events.sql and ash_analysis.sql; high CPU routes you to sql_by_cpu.sql.
--   * AVG_ELAPSED_S (per execution) prevents a frequently-run cheap query from masking
--     a genuinely slow statement.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 210
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN sql_id         FORMAT A14
COLUMN parsing_schema FORMAT A16
COLUMN execs          FORMAT 999,999,990
COLUMN elapsed_s      FORMAT 999,990.0
COLUMN avg_elapsed_s  FORMAT 999,990.000
COLUMN cpu_s          FORMAT 999,990.0
COLUMN wait_s         FORMAT 999,990.0
COLUMN rows_per_exec  FORMAT 999,999,990
COLUMN sql_text       FORMAT A36 WORD_WRAPPED

PROMPT
PROMPT ================= TOP SQL BY ELAPSED TIME (CPU vs WAIT) =================
SELECT * FROM (
    SELECT sql_id,
           parsing_schema_name                                  AS parsing_schema,
           executions                                           AS execs,
           ROUND(elapsed_time / 1e6, 1)                         AS elapsed_s,
           ROUND(elapsed_time / 1e6 / GREATEST(executions,1), 3) AS avg_elapsed_s,
           ROUND(cpu_time / 1e6, 1)                             AS cpu_s,
           ROUND(GREATEST(elapsed_time - cpu_time, 0) / 1e6, 1) AS wait_s,
           rows_processed / GREATEST(executions,1)              AS rows_per_exec,
           SUBSTR(sql_text, 1, 36)                              AS sql_text
    FROM   v$sqlarea
    WHERE  parsing_schema_name NOT IN ('SYS','SYSTEM','DBSNMP','SYSMAN')
      AND  executions > 0
    ORDER  BY elapsed_time DESC
)
WHERE ROWNUM <= 20;

PROMPT
SET FEEDBACK ON
