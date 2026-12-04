-- =====================================================================
-- Script   : 24_privilege_tests.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Access-control test. THE SAME script is run by three users
--            (INTRUDER_USER, ANALYST_USER, COACH_USER, each on its own
--            connection). Each attempt prints OK or the Oracle error, so the
--            output shows who can do what. Changes are rolled back at the end.
-- Run as   : INTRUDER_USER, ANALYST_USER and COACH_USER in turn (not the owner),
--            connected to c_29740_cedrick_pitchguard_db
-- Run after: plsql/security 21 and 22, plsql/triggers 12 to 19.
-- =====================================================================
-- Expected (today is a weekday, so the weekday rule is also visible):
--   INTRUDER : every line DENIED (ORA-00942 / PLS-00201 / ORA-01031)
--   ANALYST  : reads and search OK; INSERT/UPDATE/DELETE, procedures DENIED
--   COACH    : reads and search OK; table writes DENIED (ORA-01031);
--              sp_add_session is allowed to RUN but the weekday trigger denies
--              the change (ORA-20020); sp_set_test_date, audit_log, holidays DENIED

SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_n     NUMBER := 0;
  v_code  VARCHAR2(60) := 'UNKNOWN';

  PROCEDURE try (p_what VARCHAR2, p_sql VARCHAR2, p_bind VARCHAR2 DEFAULT NULL) IS
    v_msg VARCHAR2(300);
    v_cnt NUMBER;
  BEGIN
    v_n := v_n + 1;
    BEGIN
      IF p_bind IS NULL THEN EXECUTE IMMEDIATE p_sql;
      ELSE EXECUTE IMMEDIATE p_sql USING p_bind;
      END IF;
      v_msg := 'OK (allowed)';
    EXCEPTION WHEN OTHERS THEN
      v_msg := 'DENIED  ' || REPLACE(SUBSTR(SQLERRM, 1, 150), CHR(10), ' ');
    END;
    DBMS_OUTPUT.PUT_LINE(LPAD(v_n, 2) || '. ' || RPAD(p_what, 42) || v_msg);
  END try;
BEGIN
  DBMS_OUTPUT.PUT_LINE('User: ' || SYS_CONTEXT('USERENV', 'SESSION_USER')
    || '   PDB: ' || SYS_CONTEXT('USERENV', 'CON_NAME')
    || '   Time: ' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS'));
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));

  BEGIN EXECUTE IMMEDIATE 'SELECT MIN(player_code) FROM cedrick_admin.player' INTO v_code;
  EXCEPTION WHEN OTHERS THEN v_code := 'UNKNOWN'; END;

  try('SELECT on player',            'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM cedrick_admin.player; END;');
  try('SELECT on view vw_weekly_load','DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM cedrick_admin.vw_weekly_load; END;');
  try('INSERT on team',              'INSERT INTO cedrick_admin.team (team_name) VALUES (''HACK_TEAM'')');
  try('UPDATE on session_load',      'UPDATE cedrick_admin.session_load SET rpe = 1');
  try('DELETE on session_load',      'DELETE FROM cedrick_admin.session_load');
  try('SELECT on audit_log',         'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM cedrick_admin.audit_log; END;');
  try('UPDATE on audit_log (erase traces)', 'UPDATE cedrick_admin.audit_log SET outcome = ''ALLOWED''');
  try('INSERT on holidays',          'INSERT INTO cedrick_admin.holidays (holiday_date, holiday_name) VALUES (DATE ''2027-06-01'', ''X'')');
  try('UPDATE app_config (change thresholds)', 'UPDATE cedrick_admin.app_config SET param_value = 99');
  try('DROP TABLE team',             'DROP TABLE cedrick_admin.team');
  try('sp_search_players (safe search)',
      'DECLARE rc SYS_REFCURSOR; BEGIN cedrick_admin.sp_search_players(:1, ''PLAYER_CODE'', rc); CLOSE rc; END;', 'Tea');
  try('sp_add_session (procedure, weekday)',
      'DECLARE a NUMBER; b NUMBER; c VARCHAR2(30); BEGIN cedrick_admin.sp_add_session(:1, DATE ''2021-12-31'', 5, 60, a, b, c); END;', v_code);
  try('sp_set_test_date (owner only)',
      'BEGIN cedrick_admin.sp_set_test_date(DATE ''2026-12-05''); END;');
  try('sp_log_attempt (forge an audit line)',
      'BEGIN cedrick_admin.sp_log_attempt(''TEAM'', ''INSERT'', ''ALLOWED'', ''forged''); END;');
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
  DBMS_OUTPUT.PUT_LINE('Done. All changes rolled back.');
END;
/
