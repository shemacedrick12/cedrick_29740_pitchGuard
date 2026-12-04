-- =====================================================================
-- Script   : 27_trace_transaction_row_by_row.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Traced transaction 1: 50 sessions saved ONE BY ONE with the procedure sp_add_session (50 calls).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: Phase VI step 5, run first
-- =====================================================================

-- Pretend it is a Saturday so the rule allows the changes (not committed).
BEGIN sp_set_test_date(DATE '2026-12-05'); END;
/
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'PG_T1_ROWBYROW';
ALTER SESSION SET timed_statistics = TRUE;
ALTER SESSION SET events '10046 trace name context forever, level 12';   -- SQL Trace with binds and waits

DECLARE
  v_load   NUMBER;
  v_srpe   NUMBER;
  v_status VARCHAR2(30);
BEGIN
  FOR p IN (SELECT player_code FROM player ORDER BY player_id FETCH FIRST 5 ROWS ONLY) LOOP
    FOR n IN 0 .. 9 LOOP
      sp_add_session(p.player_code, DATE '2021-12-31' - n, 5, 60, v_load, v_srpe, v_status);
    END LOOP;
  END LOOP;
END;
/

ALTER SESSION SET events '10046 trace name context off';                 -- stop tracing

SELECT COUNT(*) AS session_load_rows_before_rollback FROM session_load;   -- 16265 + 50 = 16315
ROLLBACK;                                                                -- data and test date are restored

-- Evidence: where the trace file is, and that the data is unchanged
SELECT value AS trace_file FROM v$diag_info WHERE name = 'Default Trace File';
SELECT COUNT(*) AS session_load_rows, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM session_load;
