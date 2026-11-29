-- =====================================================================
-- Script   : 01_subprogram_tests.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Test every function, procedure and the package with normal,
--            edge and invalid inputs. Each test records expected and actual
--            values. A section of tests that change data ends with ROLLBACK,
--            so the loaded data is never changed. The log is written in an
--            autonomous transaction, so it survives those rollbacks.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run after: plsql/setup, functions, procedures and packages scripts.
-- =====================================================================
-- Categories: NORMAL = must succeed, EDGE = sits on a business boundary,
--             INVALID = must be rejected with the stated error,
--             ROLLBACK = proves a failed transaction leaves data unchanged.

BEGIN EXECUTE IMMEDIATE 'DROP TABLE plsql_test_log PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/
CREATE TABLE plsql_test_log (
  test_no     NUMBER(4),
  subprogram  VARCHAR2(40),
  category    VARCHAR2(10),
  test_name   VARCHAR2(90),
  expected    VARCHAR2(60),
  actual      VARCHAR2(60),
  result      VARCHAR2(4),
  tested_at   TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pitchguard_data;

DECLARE
  v_no     NUMBER := 0;
  v_act    VARCHAR2(200);
  v_code   player.player_code%TYPE;
  v_pid    player.player_id%TYPE;
  v_code2  player.player_code%TYPE;
  v_pid2   player.player_id%TYPE;
  v_date   DATE;
  v_ratio  NUMBER;
  v_status VARCHAR2(30);
  v_load   NUMBER;
  v_srpe   NUMBER;
  v_inj    NUMBER;
  v_alert  NUMBER;
  v_n1     NUMBER;
  v_n2     NUMBER;
  v_loc_a  body_location.location_code%TYPE;
  v_loc_b  body_location.location_code%TYPE;
  v_screened NUMBER;
  v_raised   NUMBER;
  v_raised2  NUMBER;
  v_c1       NUMBER;
  v_c2       NUMBER;
  v_c3       NUMBER;

  PROCEDURE chk (p_sub VARCHAR2, p_cat VARCHAR2, p_name VARCHAR2, p_exp VARCHAR2, p_act VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    v_no := v_no + 1;
    INSERT INTO plsql_test_log (test_no, subprogram, category, test_name, expected, actual, result)
    VALUES (v_no, p_sub, p_cat, p_name, p_exp, p_act, CASE WHEN p_exp = p_act THEN 'PASS' ELSE 'FAIL' END);
    COMMIT;
  END chk;
BEGIN
  SELECT player_id, player_code INTO v_pid, v_code
    FROM player WHERE player_id = (SELECT MIN(player_id) FROM player);
  SELECT MIN(location_code), MAX(location_code) INTO v_loc_a, v_loc_b FROM body_location;

  -- ================= fn_get_config =================
  chk('fn_get_config','NORMAL','Read RISK_RED', '1.5', TO_CHAR(fn_get_config('RISK_RED')));
  chk('fn_get_config','NORMAL','Read ACUTE_DAYS', '7', TO_CHAR(fn_get_config('ACUTE_DAYS')));
  BEGIN v_ratio := fn_get_config('NO_SUCH_SETTING'); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('fn_get_config','INVALID','Unknown setting name', 'ORA-20003', v_act);

  -- ================= fn_get_player_id =================
  chk('fn_get_player_id','NORMAL','Existing player code', TO_CHAR(v_pid), TO_CHAR(fn_get_player_id(v_code)));
  BEGIN v_ratio := fn_get_player_id('NO-SUCH-PLAYER'); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('fn_get_player_id','INVALID','Unknown player code', 'ORA-20001', v_act);
  BEGIN v_ratio := fn_get_player_id(NULL); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('fn_get_player_id','INVALID','NULL player code', 'ORA-20001', v_act);

  -- ================= fn_acwr =================
  chk('fn_acwr','NORMAL','First player, as of 2021-06-30', '1.05', TO_CHAR(fn_acwr(v_pid, DATE '2021-06-30')));
  chk('fn_acwr','EDGE','Date before any data: not enough history', 'NULL',
      NVL(TO_CHAR(fn_acwr(v_pid, DATE '2019-01-01')), 'NULL'));
  chk('fn_acwr','EDGE','Time of day in the date is ignored', TO_CHAR(fn_acwr(v_pid, DATE '2021-06-30')),
      TO_CHAR(fn_acwr(v_pid, TO_DATE('2021-06-30 23:59:59', 'YYYY-MM-DD HH24:MI:SS'))));
  chk('fn_acwr','EDGE','Player id that does not exist: no history', 'NULL', NVL(TO_CHAR(fn_acwr(-1, DATE '2021-06-30')), 'NULL'));
  BEGIN v_ratio := fn_acwr(v_pid, NULL); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('fn_acwr','INVALID','NULL as-of date', 'ORA-20008', v_act);

  -- ================= fn_risk_status =================
  chk('fn_risk_status','NORMAL','Ratio 1.0', 'GREEN', fn_risk_status(1.0));
  chk('fn_risk_status','EDGE','Just under AMBER (1.29)', 'GREEN', fn_risk_status(1.29));
  chk('fn_risk_status','EDGE','Exactly AMBER (1.3)', 'AMBER', fn_risk_status(1.3));
  chk('fn_risk_status','EDGE','Just under RED (1.49)', 'AMBER', fn_risk_status(1.49));
  chk('fn_risk_status','EDGE','Exactly RED (1.5)', 'RED', fn_risk_status(1.5));
  chk('fn_risk_status','EDGE','Ratio 0', 'GREEN', fn_risk_status(0));
  chk('fn_risk_status','EDGE','NULL ratio (no history)', 'UNKNOWN', fn_risk_status(NULL));
  BEGIN v_status := fn_risk_status(-1); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('fn_risk_status','INVALID','Negative ratio', 'ORA-20009', v_act);

  -- ================= fn_is_valid_session =================
  chk('fn_is_valid_session','NORMAL','RPE 6, 60 min', 'Y', fn_is_valid_session(6, 60));
  chk('fn_is_valid_session','EDGE','Lowest values 0 and 0', 'Y', fn_is_valid_session(0, 0));
  chk('fn_is_valid_session','EDGE','Highest values 10 and 300', 'Y', fn_is_valid_session(10, 300));
  chk('fn_is_valid_session','INVALID','RPE 11', 'N', fn_is_valid_session(11, 60));
  chk('fn_is_valid_session','INVALID','Duration 301', 'N', fn_is_valid_session(5, 301));
  chk('fn_is_valid_session','INVALID','Negative RPE', 'N', fn_is_valid_session(-1, 60));
  chk('fn_is_valid_session','INVALID','NULL RPE', 'N', fn_is_valid_session(NULL, 60));
  chk('fn_is_valid_session','INVALID','Fractional RPE 5.5', 'N', fn_is_valid_session(5.5, 60));

  -- ================= sp_add_session =================
  SELECT COUNT(*) INTO v_n1 FROM session_load;
  sp_add_session(v_code, DATE '2022-01-05', 6, 60, v_load, v_srpe, v_status);
  chk('sp_add_session','NORMAL','Valid session is saved', 'SAVED', v_status);
  chk('sp_add_session','NORMAL','srpe is computed by Oracle (6 x 60)', '360', TO_CHAR(v_srpe));
  SELECT COUNT(*) INTO v_n2 FROM session_load;
  chk('sp_add_session','NORMAL','One row added', TO_CHAR(v_n1 + 1), TO_CHAR(v_n2));
  sp_add_session(v_code, DATE '2022-01-06', 10, 300, v_load, v_srpe, v_status);
  chk('sp_add_session','EDGE','Highest values 10 and 300 are saved', 'SAVED/3000', v_status || '/' || v_srpe);
  BEGIN sp_add_session(v_code, DATE '2022-01-07', 11, 60, v_load, v_srpe, v_status); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_add_session','INVALID','RPE 11 is rejected', 'ORA-20002', v_act);
  BEGIN sp_add_session('NO-SUCH-PLAYER', DATE '2022-01-07', 5, 60, v_load, v_srpe, v_status); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_add_session','INVALID','Unknown player is rejected', 'ORA-20001', v_act);
  BEGIN sp_add_session(v_code, NULL, 5, 60, v_load, v_srpe, v_status); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_add_session','INVALID','NULL date is rejected', 'ORA-20002', v_act);
  -- business rule: an open RED alert blocks new sessions
  INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio, alert_status)
  VALUES (v_pid, 'HIGH_LOAD', 'RED', 1.8, 'OPEN');
  SELECT COUNT(*) INTO v_n1 FROM session_load;
  sp_add_session(v_code, DATE '2022-01-08', 5, 60, v_load, v_srpe, v_status);
  SELECT COUNT(*) INTO v_n2 FROM session_load;
  chk('sp_add_session','EDGE','Open RED alert blocks the entry', 'BLOCKED', v_status);
  chk('sp_add_session','EDGE','Blocked entry saves no session', TO_CHAR(v_n1), TO_CHAR(v_n2));
  SELECT COUNT(*) INTO v_n2 FROM risk_alert WHERE alert_type = 'BLOCKED_ENTRY' AND player_id = v_pid;
  chk('sp_add_session','EDGE','Blocked entry is recorded as an alert', '1', TO_CHAR(v_n2));
  ROLLBACK;

  -- ================= sp_evaluate_player_risk + sp_record_coach_decision =================
  BEGIN
    SELECT s.player_id, s.session_date INTO v_pid2, v_date
      FROM session_load s
     WHERE s.session_date >= DATE '2021-03-01'
       AND fn_acwr(s.player_id, s.session_date) >= 1.5
       AND ROWNUM = 1;
    SELECT player_code INTO v_code2 FROM player WHERE player_id = v_pid2;
  EXCEPTION WHEN NO_DATA_FOUND THEN v_pid2 := NULL; END;

  sp_evaluate_player_risk(v_code, DATE '2021-06-30', v_ratio, v_status);
  chk('sp_evaluate_player_risk','NORMAL','GREEN player: ratio and status', '1.05/GREEN', v_ratio || '/' || v_status);
  SELECT COUNT(*) INTO v_n1 FROM risk_alert;
  chk('sp_evaluate_player_risk','NORMAL','GREEN player: no alert saved', '0', TO_CHAR(v_n1));
  sp_evaluate_player_risk(v_code, DATE '2019-01-01', v_ratio, v_status);
  chk('sp_evaluate_player_risk','EDGE','No history: status UNKNOWN, no alert', 'UNKNOWN', v_status);
  IF v_pid2 IS NOT NULL THEN
    sp_evaluate_player_risk(v_code2, v_date, v_ratio, v_status);
    chk('sp_evaluate_player_risk','NORMAL','High-load day: status matches the ratio',
        fn_risk_status(fn_acwr(v_pid2, v_date)), v_status);
    SELECT COUNT(*) INTO v_n1 FROM risk_alert WHERE player_id = v_pid2 AND alert_status = 'OPEN';
    chk('sp_evaluate_player_risk','NORMAL','High-load day: one alert saved', '1', TO_CHAR(v_n1));
    sp_evaluate_player_risk(v_code2, v_date, v_ratio, v_status);
    SELECT COUNT(*) INTO v_n1 FROM risk_alert WHERE player_id = v_pid2 AND alert_status = 'OPEN';
    chk('sp_evaluate_player_risk','EDGE','Run twice: still one alert (no duplicate)', '1', TO_CHAR(v_n1));
    SELECT MIN(alert_id) INTO v_alert FROM risk_alert WHERE player_id = v_pid2;

    -- sp_record_coach_decision on that alert
    v_status := NULL;
    sp_record_coach_decision(v_alert, 'REST', v_status);
    chk('sp_record_coach_decision','NORMAL','REST with status NULL gives ACKNOWLEDGED', 'ACKNOWLEDGED', v_status);
    SELECT COUNT(*) INTO v_n1 FROM risk_alert
     WHERE alert_id = v_alert AND coach_decision = 'REST' AND decided_at IS NOT NULL;
    chk('sp_record_coach_decision','NORMAL','Decision and time are both stored', '1', TO_CHAR(v_n1));
    v_status := 'ARCHIVED';
    sp_record_coach_decision(v_alert, 'MONITOR', v_status);
    chk('sp_record_coach_decision','EDGE','IN OUT status ARCHIVED is returned as stored', 'ARCHIVED', v_status);
    BEGIN v_status := NULL; sp_record_coach_decision(v_alert, 'IGNORE', v_status); v_act := 'no error';
    EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
    chk('sp_record_coach_decision','INVALID','Decision IGNORE is rejected', 'ORA-20007', v_act);
    BEGIN v_status := 'OPEN'; sp_record_coach_decision(v_alert, 'REST', v_status); v_act := 'no error';
    EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
    chk('sp_record_coach_decision','INVALID','Status OPEN is rejected', 'ORA-20007', v_act);
  ELSE
    chk('sp_evaluate_player_risk','NORMAL','High-load day found in data', 'found', 'none found');
  END IF;
  BEGIN sp_evaluate_player_risk('NO-SUCH-PLAYER', DATE '2021-06-30', v_ratio, v_status); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_evaluate_player_risk','INVALID','Unknown player', 'ORA-20001', v_act);
  BEGIN sp_evaluate_player_risk(v_code, NULL, v_ratio, v_status); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_evaluate_player_risk','INVALID','NULL date', 'ORA-20008', v_act);
  BEGIN v_status := NULL; sp_record_coach_decision(999999999, 'REST', v_status); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_record_coach_decision','INVALID','Alert id that does not exist', 'ORA-20006', v_act);
  ROLLBACK;

  -- ================= sp_register_injury =================
  SELECT COUNT(*) INTO v_n1 FROM injury_report;
  sp_register_injury(v_code, DATE '2022-01-05', v_loc_a, 'minor', v_loc_b, 'major', v_inj);
  SELECT COUNT(*) INTO v_n2 FROM injury_location WHERE injury_id = v_inj;
  chk('sp_register_injury','NORMAL','Report with two locations: ids returned', 'Y', CASE WHEN v_inj IS NOT NULL THEN 'Y' ELSE 'N' END);
  chk('sp_register_injury','NORMAL','Two location rows saved', '2', TO_CHAR(v_n2));
  sp_register_injury(v_code, DATE '2022-01-06', v_loc_a, 'major', NULL, NULL, v_inj);
  SELECT COUNT(*) INTO v_n2 FROM injury_location WHERE injury_id = v_inj;
  chk('sp_register_injury','EDGE','Only one location (second is optional)', '1', TO_CHAR(v_n2));
  BEGIN sp_register_injury(v_code, DATE '2022-01-05', v_loc_a, 'minor', NULL, NULL, v_inj); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_register_injury','INVALID','Second report for the same player and day', 'ORA-20004', v_act);
  BEGIN sp_register_injury('NO-SUCH-PLAYER', DATE '2022-01-07', v_loc_a, 'minor', NULL, NULL, v_inj); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_register_injury','INVALID','Unknown player', 'ORA-20001', v_act);
  BEGIN sp_register_injury(v_code, DATE '2022-01-07', 'no_such_part', 'minor', NULL, NULL, v_inj); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_register_injury','INVALID','Unknown body location', 'ORA-20005', v_act);
  BEGIN sp_register_injury(v_code, DATE '2022-01-07', v_loc_a, 'high', NULL, NULL, v_inj); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_register_injury','INVALID','Severity "high"', 'ORA-20010', v_act);
  BEGIN sp_register_injury(v_code, DATE '2022-01-07', v_loc_a, 'minor', v_loc_a, 'major', v_inj); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_register_injury','INVALID','Same body location listed twice', 'ORA-20011', v_act);
  ROLLBACK;

  -- ================= ROLLBACK PROOF: failure part-way leaves data unchanged =================
  SELECT COUNT(*) INTO v_n1 FROM injury_report;
  SELECT COUNT(*) INTO v_n2 FROM injury_location;
  v_inj := NULL;      -- Oracle does not copy OUT values back when a procedure ends with an error
  BEGIN
    -- report and first location are saved, then the second location fails (unknown body part)
    sp_register_injury(v_code, DATE '2022-02-01', v_loc_a, 'minor', 'no_such_part', 'major', v_inj);
    v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('sp_register_injury','ROLLBACK','Second location fails after the first was saved', 'ORA-20005', v_act);
  SELECT COUNT(*) INTO v_c1 FROM injury_report;
  SELECT COUNT(*) INTO v_c2 FROM injury_location;
  SELECT COUNT(*) INTO v_c3 FROM injury_report WHERE player_id = v_pid AND report_date = DATE '2022-02-01';
  chk('sp_register_injury','ROLLBACK','injury_report count unchanged', TO_CHAR(v_n1), TO_CHAR(v_c1));
  chk('sp_register_injury','ROLLBACK','injury_location count unchanged', TO_CHAR(v_n2), TO_CHAR(v_c2));
  chk('sp_register_injury','ROLLBACK','No report left for that day', '0', TO_CHAR(v_c3));
  chk('sp_register_injury','ROLLBACK','Caller receives no injury id after failure', 'NULL', NVL(TO_CHAR(v_inj), 'NULL'));
  ROLLBACK;

  -- ================= pg_risk_pkg =================
  SELECT COUNT(*) INTO v_n1 FROM player;
  pg_risk_pkg.sp_run_daily_screening(DATE '2021-06-30', v_screened, v_raised);
  chk('pg_risk_pkg.sp_run_daily_screening','NORMAL','Every player is screened', TO_CHAR(v_n1), TO_CHAR(v_screened));
  SELECT COUNT(*) INTO v_n2 FROM risk_alert WHERE alert_status = 'OPEN' AND alert_date = DATE '2021-06-30';
  chk('pg_risk_pkg.sp_run_daily_screening','NORMAL','Alerts saved = alerts reported', TO_CHAR(v_raised), TO_CHAR(v_n2));
  pg_risk_pkg.sp_run_daily_screening(DATE '2021-06-30', v_screened, v_raised2);
  chk('pg_risk_pkg.sp_run_daily_screening','EDGE','Second run the same day: no duplicate alerts', '0', TO_CHAR(v_raised2));
  v_screened := NULL; v_raised := NULL;   -- OUT values are not copied back when the call fails
  BEGIN pg_risk_pkg.sp_run_daily_screening(NULL, v_screened, v_raised); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('pg_risk_pkg.sp_run_daily_screening','INVALID','NULL date', 'ORA-20008', v_act);
  chk('pg_risk_pkg.sp_run_daily_screening','INVALID','NULL date: caller receives no counts', 'NULL/NULL',
      NVL(TO_CHAR(v_screened), 'NULL') || '/' || NVL(TO_CHAR(v_raised), 'NULL'));
  chk('pg_risk_pkg.fn_open_alert_count','NORMAL','Player with no alerts', '0', TO_CHAR(pg_risk_pkg.fn_open_alert_count(v_code)));
  BEGIN v_n1 := pg_risk_pkg.fn_open_alert_count('NO-SUCH-PLAYER'); v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('pg_risk_pkg.fn_open_alert_count','INVALID','Unknown player', 'ORA-20001', v_act);
  -- private subprograms must not be callable from outside the package
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN pg_risk_pkg.sp_save_alerts(NULL, NULL, NULL, SYSDATE); END;';
    v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN v_act := 'ORA' || SQLCODE; END;
  chk('pg_risk_pkg (private)','INVALID','Private sp_save_alerts is not visible outside', 'ORA-6550', v_act);
  ROLLBACK;
END;
/

-- Evidence 1: every test, expected against actual ------------------------
SELECT test_no, subprogram, category, test_name, expected, actual, result
  FROM plsql_test_log ORDER BY test_no;

-- Evidence 2: summary by subprogram ----------------------------------------
SELECT subprogram, COUNT(*) AS tests,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed
  FROM plsql_test_log GROUP BY subprogram ORDER BY MIN(test_no);

-- Evidence 3: overall summary with time --------------------------------------
SELECT COUNT(*) AS tests_run,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM plsql_test_log;

-- Evidence 4: the loaded data is unchanged after all tests -------------------
SELECT (SELECT COUNT(*) FROM session_load)    AS sessions,
       (SELECT COUNT(*) FROM injury_report)   AS injury_reports,
       (SELECT COUNT(*) FROM injury_location) AS injury_locations,
       (SELECT COUNT(*) FROM risk_alert)      AS risk_alerts,
       (SELECT COUNT(*) FROM audit_log)       AS audit_rows
  FROM dual;
