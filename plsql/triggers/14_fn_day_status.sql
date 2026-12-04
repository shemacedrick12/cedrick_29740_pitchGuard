-- =====================================================================
-- Script   : 14_fn_day_status.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : The rule's decision function: is a day a HOLIDAY, a WEEKDAY (Monday to
--            Friday) or OPEN (weekend that is not a holiday)? With no argument it
--            checks today (or the TEST_DATE).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 3 of 4 in Phase VI (needs 12, 13)
-- =====================================================================
-- Why TRUNC(date, 'IW'): it returns the Monday of the ISO week, so
-- (day - Monday) is 0 for Monday ... 4 for Friday, 5 Saturday, 6 Sunday.
-- This does not depend on the language of the session, unlike TO_CHAR(d,'DAY').

CREATE OR REPLACE FUNCTION fn_day_status (
  p_date IN DATE DEFAULT NULL
) RETURN VARCHAR2
IS
  v_day     DATE;
  v_holiday PLS_INTEGER;
BEGIN
  v_day := TRUNC(NVL(p_date, fn_current_date));

  SELECT COUNT(*) INTO v_holiday FROM holidays WHERE holiday_date = v_day;
  IF v_holiday > 0 THEN
    RETURN 'HOLIDAY';
  END IF;

  IF v_day - TRUNC(v_day, 'IW') < 5 THEN
    RETURN 'WEEKDAY';
  END IF;
  RETURN 'OPEN';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'fn_day_status failed: ' || SQLERRM);
END fn_day_status;
/

-- Evidence: normal, edge (year end, weekend holiday) and today -----------
SELECT TO_CHAR(d, 'YYYY-MM-DD') AS the_date,
       TO_CHAR(d, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS weekday,
       fn_day_status(d) AS status,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM (SELECT DATE '2026-12-02' AS d FROM dual UNION ALL
        SELECT DATE '2026-12-05' FROM dual UNION ALL
        SELECT DATE '2026-12-06' FROM dual UNION ALL
        SELECT DATE '2026-12-07' FROM dual UNION ALL
        SELECT DATE '2026-12-25' FROM dual UNION ALL
        SELECT DATE '2026-12-26' FROM dual UNION ALL
        SELECT DATE '2026-12-31' FROM dual UNION ALL
        SELECT DATE '2027-01-01' FROM dual UNION ALL
        SELECT DATE '2027-01-03' FROM dual)
 ORDER BY d;

SELECT fn_day_status AS status_today FROM dual;
