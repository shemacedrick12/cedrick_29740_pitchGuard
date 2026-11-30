-- =====================================================================
-- Script   : 04_fn_risk_status.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Classification function: turns a ratio into GREEN, AMBER, RED or UNKNOWN.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 4 of 11 (needs 01)
-- =====================================================================
-- At or above RISK_RED -> RED; at or above RISK_AMBER -> AMBER; otherwise GREEN.
-- A NULL ratio (not enough history) gives UNKNOWN.

CREATE OR REPLACE FUNCTION fn_risk_status (
  p_ratio IN risk_alert.load_ratio%TYPE
) RETURN VARCHAR2
IS
BEGIN
  IF p_ratio IS NULL THEN
    RETURN 'UNKNOWN';
  ELSIF p_ratio < 0 THEN
    RAISE_APPLICATION_ERROR(-20009, 'Ratio cannot be negative: ' || p_ratio);
  ELSIF p_ratio >= fn_get_config('RISK_RED') THEN
    RETURN 'RED';
  ELSIF p_ratio >= fn_get_config('RISK_AMBER') THEN
    RETURN 'AMBER';
  ELSE
    RETURN 'GREEN';
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'fn_risk_status failed: ' || SQLERRM);
END fn_risk_status;
/

SELECT fn_risk_status(1.0) AS at_1_0, fn_risk_status(1.3) AS at_1_3, fn_risk_status(1.5) AS at_1_5,
       fn_risk_status(NULL) AS at_null, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM dual;
