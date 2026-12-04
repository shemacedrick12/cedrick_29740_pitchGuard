-- =====================================================================
-- Script   : 20_rule_tests.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Phase VI tests of the weekday/holiday rule. The rule depends on
--            today's date, so each scenario PRETENDS a date with the TEST_DATE
--            setting (sp_set_test_date). Every attempt is logged in audit_log
--            by the triggers; this script also checks the audit lines.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run after: plsql/triggers 12 to 19.
-- Cleanup  : allowed changes are rolled back (ROLLBACK TO SAVEPOINT) and the
--            test date is never committed, so the data and the real date are
--            back to normal at the end.
-- =====================================================================
-- Pretended dates:  Mon 2026-12-07 (weekday)      Thu 2026-12-31 (weekday, year end)
--                   Sat 2026-12-05, Sun 2026-12-06 (weekend)
--                   Fri 2026-12-25, Sat 2026-12-26, Fri 2027-01-01 (holidays)

BEGIN EXECUTE IMMEDIATE 'DROP TABLE rule_test_log PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/
CREATE TABLE rule_test_log (
  test_no      NUMBER(4),
  scenario     VARCHAR2(80),
  pretend_date VARCHAR2(16),
  expected     VARCHAR2(30),
  actual       VARCHAR2(30),
  result       VARCHAR2(4),
  message      VARCHAR2(400),
  tested_at    TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pitchguard_data;

DECLARE
  v_no       NUMBER := 0;
  v_allowed  NUMBER := 0;          -- attempts that must be ALLOWED
  v_denied   NUMBER := 0;          -- attempts that must be DENIED
  v_a0       NUMBER;               -- last audit_id before the tests
  v_s0       NUMBER;
  v_t0       NUMBER;
  v_pid      player.player_id%TYPE;
  v_load     session_load.load_id%TYPE;
  v_team     team.team_id%TYPE;
  v_day      VARCHAR2(16);
  v_last_msg VARCHAR2(400);
  v_n        NUMBER;
  v_user     VARCHAR2(30) := SYS_CONTEXT('USERENV', 'SESSION_USER');
  c_ins_sess VARCHAR2(300);
  c_upd_sess VARCHAR2(300);
  c_del_sess VARCHAR2(300);
  c_bulk     VARCHAR2(300);
  c_ins_team CONSTANT VARCHAR2(200) := 'INSERT INTO team (team_name) VALUES (''RULE_TEST_TEAM'')';
  c_upd_team VARCHAR2(200);
  c_del_team CONSTANT VARCHAR2(200) := 'DELETE FROM team WHERE team_name = ''RULE_TEST_TEAM''';

  -- logs one test result in its own transaction, so it survives every rollback
  PROCEDURE chk (p_scn VARCHAR2, p_exp VARCHAR2, p_act VARCHAR2, p_msg VARCHAR2 DEFAULT NULL) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    v_no := v_no + 1;
    INSERT INTO rule_test_log (test_no, scenario, pretend_date, expected, actual, result, message)
    VALUES (v_no, p_scn, v_day, p_exp, p_act,
            CASE WHEN p_exp = p_act THEN 'PASS' ELSE 'FAIL' END, SUBSTR(p_msg, 1, 400));
    COMMIT;
  END chk;

  PROCEDURE on_day (p_date DATE) IS
  BEGIN
    sp_set_test_date(p_date);                       -- not committed
    v_day := TO_CHAR(p_date, 'YYYY-MM-DD DY', 'NLS_DATE_LANGUAGE=ENGLISH');
  END on_day;

  -- runs one statement; p_exp is 'ALLOWED' or the error code expected (-20020 / -20021)
  PROCEDURE attempt (p_scn VARCHAR2, p_sql VARCHAR2, p_exp VARCHAR2) IS
    v_act VARCHAR2(30);
  BEGIN
    BEGIN
      EXECUTE IMMEDIATE p_sql;
      v_act      := 'ALLOWED';
      v_last_msg := 'Statement completed; rows affected: ' || SQL%ROWCOUNT;
    EXCEPTION
      WHEN OTHERS THEN
        v_act      := TO_CHAR(SQLCODE);
        v_last_msg := SQLERRM;
    END;
    IF p_exp = 'ALLOWED' THEN v_allowed := v_allowed + 1; ELSE v_denied := v_denied + 1; END IF;
    chk(p_scn, p_exp, v_act, v_last_msg);
  END attempt;

BEGIN
  SELECT MIN(player_id) INTO v_pid  FROM player;
  SELECT MIN(load_id)   INTO v_load FROM session_load;
  SELECT MIN(team_id)   INTO v_team FROM team;
  SELECT COUNT(*) INTO v_s0 FROM session_load;
  SELECT COUNT(*) INTO v_t0 FROM team;
  SELECT NVL(MAX(audit_id), 0) INTO v_a0 FROM audit_log;

  c_ins_sess := 'INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES ('
                || v_pid || ', DATE ''2021-12-31'', 5, 60)';
  c_upd_sess := 'UPDATE session_load SET rpe = rpe WHERE load_id = ' || v_load;
  c_del_sess := 'DELETE FROM session_load WHERE load_id = ' || v_load;
  c_upd_team := 'UPDATE team SET team_name = team_name WHERE team_id = ' || v_team;
  c_bulk     := 'INSERT INTO session_load (player_id, session_date, rpe, duration_min) '
                || 'SELECT player_id, DATE ''2021-12-31'', 5, 60 FROM player WHERE ROWNUM <= 3';

  -- ============ A. WEEKDAY (Monday): INSERT, UPDATE, DELETE are denied ============
  on_day(DATE '2026-12-07');
  attempt('Weekday: INSERT on session_load (compound trigger)', c_ins_sess, '-20020');
  chk('Weekday message is clear: action, table, rule, date, what to do', 'clear',
      CASE WHEN v_last_msg LIKE '%DENIED%' AND v_last_msg LIKE '%INSERT%'
                AND v_last_msg LIKE '%SESSION_LOAD%' AND v_last_msg LIKE '%weekdays%'
                AND v_last_msg LIKE '%2026-12-07%' AND v_last_msg LIKE '%Try again%'
           THEN 'clear' ELSE 'unclear' END, v_last_msg);
  attempt('Weekday: UPDATE on session_load (compound trigger)', c_upd_sess, '-20020');
  attempt('Weekday: DELETE on session_load (compound trigger)', c_del_sess, '-20020');
  attempt('Weekday: INSERT on team (simple trigger)', c_ins_team, '-20020');
  attempt('Weekday: UPDATE on team (simple trigger)', c_upd_team, '-20020');
  attempt('Weekday: DELETE on team (simple trigger)', c_del_team, '-20020');

  -- ============ B. WEEKEND (Saturday): changes are allowed ============
  on_day(DATE '2026-12-05');
  SAVEPOINT s_sat;
  attempt('Saturday: INSERT on session_load', c_ins_sess, 'ALLOWED');
  attempt('Saturday: UPDATE on session_load', c_upd_sess, 'ALLOWED');
  attempt('Saturday: DELETE on session_load', c_del_sess, 'ALLOWED');
  attempt('Saturday: INSERT on team (simple trigger)', c_ins_team, 'ALLOWED');
  attempt('Saturday: DELETE on team (simple trigger)', c_del_team, 'ALLOWED');
  attempt('Saturday: 3-row INSERT on session_load (one audit line expected)', c_bulk, 'ALLOWED');
  ROLLBACK TO s_sat;                                 -- undo the allowed changes, keep the pretend date

  on_day(DATE '2026-12-06');
  SAVEPOINT s_sun;
  attempt('Sunday: INSERT on session_load', c_ins_sess, 'ALLOWED');
  ROLLBACK TO s_sun;

  -- ============ C. HOLIDAYS: denied, also when the holiday falls on a weekend ============
  on_day(DATE '2026-12-26');                         -- Boxing Day, a Saturday
  attempt('Holiday on a Saturday (Boxing Day): INSERT on session_load', c_ins_sess, '-20021');
  chk('Holiday message is clear: names the holiday and the date', 'clear',
      CASE WHEN v_last_msg LIKE '%DENIED%' AND v_last_msg LIKE '%public holiday%'
                AND v_last_msg LIKE '%Boxing Day%' AND v_last_msg LIKE '%2026-12-26%'
           THEN 'clear' ELSE 'unclear' END, v_last_msg);
  attempt('Holiday on a Saturday (Boxing Day): UPDATE on session_load', c_upd_sess, '-20021');
  attempt('Holiday on a Saturday (Boxing Day): DELETE on session_load', c_del_sess, '-20021');
  on_day(DATE '2026-12-25');                         -- Christmas, a Friday
  attempt('Holiday on a weekday (Christmas): INSERT on team', c_ins_team, '-20021');
  on_day(DATE '2027-01-01');                         -- New Year, first day of the next year
  attempt('Holiday at the year change (New Year): INSERT on session_load', c_ins_sess, '-20021');

  -- ============ D. Year end that is a normal weekday ============
  on_day(DATE '2026-12-31');
  attempt('Weekday at the year end (31 Dec): INSERT on session_load', c_ins_sess, '-20020');

  -- ============ E. Audit log: every attempt is there, with the user name ============
  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id > v_a0 AND outcome = 'DENIED';
  chk('Audit log: one DENIED line for every denied attempt', TO_CHAR(v_denied), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id > v_a0 AND outcome = 'ALLOWED';
  chk('Audit log: one ALLOWED line for every allowed attempt', TO_CHAR(v_allowed), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id > v_a0 AND db_user = v_user;
  chk('Audit log: every line carries the user name ' || v_user, TO_CHAR(v_denied + v_allowed), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM audit_log
   WHERE audit_id > v_a0 AND table_name = 'SESSION_LOAD' AND action = 'INSERT'
     AND outcome = 'ALLOWED' AND details LIKE '%3 row(s)%';
  chk('Compound trigger: a 3-row INSERT writes ONE audit line (not 3)', '1', TO_CHAR(v_n));

  -- ============ F. Nothing was changed, the real date is back ============
  ROLLBACK;                                          -- also removes the uncommitted test date
  SELECT COUNT(*) INTO v_n FROM session_load;
  chk('Data unchanged: session_load row count', TO_CHAR(v_s0), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM team;
  chk('Data unchanged: team row count', TO_CHAR(v_t0), TO_CHAR(v_n));
  v_day := 'real date';
  chk('Test date cleared: rule uses the real date again',
      TO_CHAR(TRUNC(SYSDATE), 'YYYY-MM-DD'), TO_CHAR(fn_current_date, 'YYYY-MM-DD'));
END;
/

-- Evidence 1: every test, expected against actual -------------------------
SELECT test_no, scenario, pretend_date, expected, actual, result
  FROM rule_test_log ORDER BY test_no;

-- Evidence 2: the message the user sees when an action is denied -----------
SELECT test_no, pretend_date, message
  FROM rule_test_log WHERE actual IN ('-20020', '-20021') ORDER BY test_no;

-- Evidence 3: summary ------------------------------------------------------
SELECT COUNT(*) AS tests_run,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM rule_test_log;

-- Evidence 4: the audit log written by the triggers (user, time, table, operation, result)
SELECT audit_id, db_user, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time,
       table_name, action, outcome, details
  FROM audit_log ORDER BY audit_id;
