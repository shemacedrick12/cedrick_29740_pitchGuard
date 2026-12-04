-- =====================================================================
-- Script   : 13_fn_current_date.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Returns the date the business rule should treat as today: the real date, or
--            the TEST_DATE setting when one is set (testing only).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 2 of 4 in Phase VI (needs 12)
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_current_date
  RETURN DATE
IS
  c_test_key CONSTANT app_config.param_name%TYPE := 'TEST_DATE';
  v_test     app_config.param_value%TYPE;
BEGIN
  v_test := fn_get_config(c_test_key);
  IF v_test = 0 THEN
    RETURN TRUNC(SYSDATE);
  END IF;
  RETURN TO_DATE(TO_CHAR(v_test), 'YYYYMMDD');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;                              -- our own errors pass through
    END IF;
    RAISE_APPLICATION_ERROR(-20012,
      'TEST_DATE setting is not a valid date (use 0 or YYYYMMDD): ' || v_test);
END fn_current_date;
/

SELECT fn_current_date AS effective_today,
       TO_CHAR(fn_current_date, 'DY DD-MON-YYYY', 'NLS_DATE_LANGUAGE=ENGLISH') AS shown_as,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM dual;
