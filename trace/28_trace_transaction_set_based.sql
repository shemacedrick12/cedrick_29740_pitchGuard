-- =====================================================================
-- Script   : 28_trace_transaction_set_based.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Traced transaction 2: the same 50 sessions saved by ONE INSERT ... SELECT (set based).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: Phase VI step 5, run second
-- =====================================================================

-- Pretend it is a Saturday so the rule allows the changes (not committed).
BEGIN sp_set_test_date(DATE '2026-12-05'); END;
/
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'PG_T2_RUN2';
ALTER SESSION SET timed_statistics = TRUE;
ALTER SESSION SET events '10046 trace name context forever, level 12';   -- SQL Trace with binds and waits

INSERT INTO session_load (player_id, session_date, rpe, duration_min)
SELECT p.player_id, DATE '2021-12-31' - d.n, 5, 60
  FROM (SELECT player_id FROM player ORDER BY player_id FETCH FIRST 5 ROWS ONLY) p
 CROSS JOIN (SELECT LEVEL - 1 AS n FROM dual CONNECT BY LEVEL <= 10) d;

ALTER SESSION SET events '10046 trace name context off';                 -- stop tracing

SELECT COUNT(*) AS session_load_rows_before_rollback FROM session_load;   -- 16265 + 50 = 16315
ROLLBACK;                                                                -- data and test date are restored

-- Evidence: where the trace file is, and that the data is unchanged
SELECT value AS trace_file FROM v$diag_info WHERE name = 'Default Trace File';
SELECT COUNT(*) AS session_load_rows, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM session_load;
