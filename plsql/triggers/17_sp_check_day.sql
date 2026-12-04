-- =====================================================================
-- Script   : 17_sp_check_day.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : The rule itself. Does nothing on an OPEN day. On a weekday or a holiday it
--            records a DENIED line in audit_log and stops the statement with a clear
--            message (-20020 weekday, -20021 holiday).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 2 of 4 in Phase VI step 2 (needs 14, 16)
-- =====================================================================

CREATE OR REPLACE PROCEDURE sp_check_day (
  p_table  IN audit_log.table_name%TYPE,
  p_action IN audit_log.action%TYPE
)
IS
  v_day    DATE;
  v_status VARCHAR2(10);
  v_name   holidays.holiday_name%TYPE;
  v_msg    VARCHAR2(400);
  v_code   PLS_INTEGER;
BEGIN
  v_day    := fn_current_date;
  v_status := fn_day_status(v_day);

  IF v_status = 'OPEN' THEN
    RETURN;                                    -- weekend, not a holiday: allowed
  END IF;

  IF v_status = 'HOLIDAY' THEN
    SELECT holiday_name INTO v_name FROM holidays WHERE holiday_date = TRUNC(v_day);
    v_code := -20021;
    v_msg  := 'DENIED: ' || p_action || ' on ' || UPPER(p_table)
              || ' is not allowed on a public holiday (' || v_name || ', '
              || TO_CHAR(v_day, 'YYYY-MM-DD') || ').';
  ELSE
    v_code := -20020;
    v_msg  := 'DENIED: ' || p_action || ' on ' || UPPER(p_table)
              || ' is not allowed on weekdays (Monday to Friday). Date checked: '
              || TO_CHAR(v_day, 'YYYY-MM-DD DY', 'NLS_DATE_LANGUAGE=ENGLISH')
              || '. Try again on a weekend that is not a holiday.';
  END IF;

  -- Save the denied attempt FIRST (autonomous, committed), then cancel the statement.
  sp_log_attempt(p_table, p_action, 'DENIED', v_msg);
  RAISE_APPLICATION_ERROR(v_code, v_msg);
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;                                   -- our own denial (or a lower-level own error) passes through
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'sp_check_day failed: ' || SQLERRM);
END sp_check_day;
/

SELECT object_name, object_type, status, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_objects WHERE object_name = 'SP_CHECK_DAY';
