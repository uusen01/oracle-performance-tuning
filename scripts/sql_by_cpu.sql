--------------------------------------------------------------------------------
-- Script:        sql_by_cpu.sql
-- Purpose:       Rank cached SQL by CPU consumption (total and per-execution) and
--                show CPU as a share of elapsed time, to find CPU-bound statements
--                during high-load / high-CPU events.
-- Compatibility: Oracle 11g, 12c, 19c, 21c. Reads V$SQL only -- no Diagnostics Pack
--                license required.
-- Privileges:    SELECT on V$SQL (or SELECT_CATALOG_ROLE).
--
-- Example execution:
--   SQL> @sql_by_cpu.sql
--
-- Explanation:
--   * High CPU per execution usually points to excessive logical I/O (buffer gets)
--     from a poor plan -- a full scan or nested-loop blowup burning CPU walking blocks.
--   * CPU_PCT_OF_ELAPSED near 100% means the statement is CPU-bound (compute, not
--     waiting on I/O or locks); a low percentage means it spends most time waiting,
--     which wait_events.sql / ash_analysis.sql will explain.
--   * Combine with top_sql.sql: a statement high here AND high on buffer gets is the
--     classic "missing index / stale stats" tuning candidate.
--
-- Sanitization:  No hostnames, IPs, SIDs, credentials, or company data.
--------------------------------------------------------------------------------

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
COLUMN sql_id          FORMAT A14
COLUMN parsing_schema  FORMAT A16
COLUMN execs           FORMAT 999,999,990
COLUMN cpu_s           FORMAT 999,990.0
COLUMN cpu_per_exec_s  FORMAT 999,990.000
COLUMN elapsed_s       FORMAT 999,990.0
COLUMN cpu_pct         FORMAT 990.0
COLUMN sql_text        FORMAT A40 WORD_WRAPPED

PROMPT
PROMPT ===================== TOP SQL BY CPU TIME ==============================
SELECT * FROM (
    SELECT sql_id,
           parsing_schema_name                              AS parsing_schema,
           executions                                       AS execs,
           ROUND(cpu_time / 1e6, 1)                         AS cpu_s,
           ROUND(cpu_time / 1e6 / GREATEST(executions,1), 3) AS cpu_per_exec_s,
           ROUND(elapsed_time / 1e6, 1)                     AS elapsed_s,
           ROUND(cpu_time * 100 / GREATEST(elapsed_time,1), 1) AS cpu_pct,
           SUBSTR(sql_text, 1, 40)                          AS sql_text
    FROM   v$sqlarea
    WHERE  parsing_schema_name NOT IN ('SYS','SYSTEM','DBSNMP','SYSMAN')
      AND  executions > 0
    ORDER  BY cpu_time DESC
)
WHERE ROWNUM <= 20;

PROMPT
SET FEEDBACK ON
