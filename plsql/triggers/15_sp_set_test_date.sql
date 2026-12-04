-- =====================================================================
-- Script   : 15_sp_set_test_date.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Sets (or clears) the TEST_DATE setting. For testing only. It does not
--            COMMIT: the caller decides, so ROLLBACK restores the real date.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 4 of 4 in Phase VI step 1 (needs 12, 13)
-- =====================================================================

CREATE OR REPLACE PROCEDURE sp_set_test_date (
  p_date IN DATE DEFAULT NULL           -- NULL = go back to the real date
)
IS
BEGIN
  UPDATE app_config
     SET param_value = CASE WHEN p_date IS NULL THEN 0
                            ELSE TO_NUMBER(TO_CHAR(p_date, 'YYYYMMDD')) END
   WHERE param_name = 'TEST_DATE';
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'Setting not found: TEST_DATE');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'sp_set_test_date failed: ' || SQLERRM);
END sp_set_test_date;
/

-- Evidence: pretend it is a Saturday, then a holiday, then go back -------
-- Each result is printed inside the same block that sets the date, so the
-- order is exact (a result grid can be filled in after later statements ran).
SET SERVEROUTPUT ON
DECLARE
  PROCEDURE show_it (p_note IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_note, 24) || ' effective today = '
      || TO_CHAR(fn_current_date, 'YYYY-MM-DD DY', 'NLS_DATE_LANGUAGE=ENGLISH')
      || '  status = ' || fn_day_status);
  END show_it;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Real date: ' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS'));
  show_it('1 before any change');
  sp_set_test_date(DATE '2026-12-05');  show_it('2 test date = Saturday');
  sp_set_test_date(DATE '2026-12-26');  show_it('3 test date = Boxing Day');
  sp_set_test_date(NULL);               show_it('4 test date cleared');
  ROLLBACK;                             show_it('5 after ROLLBACK');
END;
/
