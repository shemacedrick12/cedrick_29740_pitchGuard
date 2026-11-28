-- =====================================================================
-- Script   : 08_constraint_tests.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Prove that every kind of constraint rejects bad data.
--            Each test tries one bad statement, expects one specific Oracle
--            error, records the error text and the constraint that fired,
--            then rolls back so no test data stays in the tables.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Expected error codes:  -1 = unique/primary key violated (ORA-00001)
--                     -1400 = NOT NULL violated           (ORA-01400)
--                     -2290 = CHECK violated              (ORA-02290)
--                     -2291 = foreign key parent missing  (ORA-02291)
--                         0 = the statement must be accepted (positive test)

BEGIN EXECUTE IMMEDIATE 'DROP TABLE constraint_test_log PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/
CREATE TABLE constraint_test_log (
  test_no        NUMBER(3),
  category       VARCHAR2(20),
  test_name      VARCHAR2(70),
  expected_code  NUMBER,
  actual_code    NUMBER,
  constraint_hit VARCHAR2(60),
  oracle_message VARCHAR2(300),
  result         VARCHAR2(4),
  tested_at      TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pitchguard_data;

DECLARE
  v_no NUMBER := 0;
  PROCEDURE t(p_cat VARCHAR2, p_name VARCHAR2, p_sql VARCHAR2, p_exp NUMBER) IS
    v_code NUMBER := 0;
    v_msg  VARCHAR2(300) := 'Statement accepted (no error)';
    v_con  VARCHAR2(60);
  BEGIN
    v_no := v_no + 1;
    BEGIN
      EXECUTE IMMEDIATE p_sql;
    EXCEPTION WHEN OTHERS THEN
      v_code := SQLCODE;
      v_msg  := SUBSTR(REPLACE(SQLERRM, CHR(10), ' '), 1, 300);
    END;
    ROLLBACK;                                   -- undo the test row, if any
    v_con := REGEXP_SUBSTR(v_msg, '\(([A-Za-z0-9_$.]+)\)', 1, 1, NULL, 1);
    INSERT INTO constraint_test_log
      (test_no, category, test_name, expected_code, actual_code, constraint_hit, oracle_message, result)
    VALUES (v_no, p_cat, p_name, p_exp, v_code, v_con, v_msg,
            CASE WHEN v_code = p_exp THEN 'PASS' ELSE 'FAIL' END);
    COMMIT;
  END;
BEGIN
  -- PRIMARY KEY ------------------------------------------------------
  t('PRIMARY KEY', 'Duplicate team_id',
    q'[INSERT INTO team (team_id, team_name) VALUES ((SELECT MIN(team_id) FROM team), 'TeamZ')]', -1);

  -- UNIQUE -----------------------------------------------------------
  t('UNIQUE', 'Duplicate team_name',
    q'[INSERT INTO team (team_name) VALUES ('TeamA')]', -1);
  t('UNIQUE', 'Duplicate player_code',
    q'[INSERT INTO player (player_code, team_id) SELECT player_code, team_id FROM player FETCH FIRST 1 ROWS ONLY]', -1);
  t('UNIQUE', 'Duplicate body_location code',
    q'[INSERT INTO body_location (location_code) SELECT location_code FROM body_location FETCH FIRST 1 ROWS ONLY]', -1);
  t('UNIQUE', 'Second wellness report for same player and day',
    q'[INSERT INTO wellness_report (player_id, report_date) SELECT player_id, report_date FROM wellness_report FETCH FIRST 1 ROWS ONLY]', -1);
  t('UNIQUE', 'Second injury report for same player and day',
    q'[INSERT INTO injury_report (player_id, report_date) SELECT player_id, report_date FROM injury_report FETCH FIRST 1 ROWS ONLY]', -1);

  -- NOT NULL ---------------------------------------------------------
  t('NOT NULL', 'Player without player_code',
    q'[INSERT INTO player (player_code, team_id) VALUES (NULL, (SELECT MIN(team_id) FROM team))]', -1400);
  t('NOT NULL', 'Session without player_id',
    q'[INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES (NULL, DATE '2026-01-01', 5, 60)]', -1400);
  t('NOT NULL', 'Alert without alert_type',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status) VALUES ((SELECT MIN(player_id) FROM player), NULL, 'RED')]', -1400);

  -- CHECK ------------------------------------------------------------
  t('CHECK', 'RPE of 11 (allowed 0 to 10)',
    q'[INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES ((SELECT MIN(player_id) FROM player), DATE '2026-01-01', 11, 60)]', -2290);
  t('CHECK', 'Duration of 301 minutes (allowed 0 to 300)',
    q'[INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES ((SELECT MIN(player_id) FROM player), DATE '2026-01-01', 5, 301)]', -2290);
  t('CHECK', 'Session date before 2020',
    q'[INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES ((SELECT MIN(player_id) FROM player), DATE '2019-12-31', 5, 60)]', -2290);
  t('CHECK', 'Fatigue of 6 (allowed 1 to 5)',
    q'[INSERT INTO wellness_report (player_id, report_date, fatigue) VALUES ((SELECT MIN(player_id) FROM player), DATE '2031-01-01', 6)]', -2290);
  t('CHECK', 'Readiness of 11 (allowed 1 to 10)',
    q'[INSERT INTO wellness_report (player_id, report_date, readiness) VALUES ((SELECT MIN(player_id) FROM player), DATE '2031-01-02', 11)]', -2290);
  t('CHECK', 'Sleep duration of 13 hours (allowed 1 to 12)',
    q'[INSERT INTO wellness_report (player_id, report_date, sleep_duration_h) VALUES ((SELECT MIN(player_id) FROM player), DATE '2031-01-03', 13)]', -2290);
  t('CHECK', 'Injury severity "high" (allowed minor, major)',
    q'[UPDATE injury_location SET severity = 'high' WHERE ROWNUM = 1]', -2290);
  t('CHECK', 'Alert type "BAD" (allowed HIGH_LOAD, BLOCKED_ENTRY)',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio) VALUES ((SELECT MIN(player_id) FROM player), 'BAD', 'RED', 1.6)]', -2290);
  t('CHECK', 'Risk status "BLUE" (allowed RED, AMBER)',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio) VALUES ((SELECT MIN(player_id) FROM player), 'HIGH_LOAD', 'BLUE', 1.6)]', -2290);
  t('CHECK', 'Alert status "DONE" (allowed OPEN, ACKNOWLEDGED, ARCHIVED)',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio, alert_status) VALUES ((SELECT MIN(player_id) FROM player), 'HIGH_LOAD', 'RED', 1.6, 'DONE')]', -2290);
  t('CHECK', 'Coach decision "IGNORE" (allowed REST, REDUCE_LOAD, MONITOR)',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio, coach_decision, decided_at) VALUES ((SELECT MIN(player_id) FROM player), 'HIGH_LOAD', 'RED', 1.6, 'IGNORE', SYSTIMESTAMP)]', -2290);
  t('CHECK', 'Coach decision without decision time',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio, coach_decision) VALUES ((SELECT MIN(player_id) FROM player), 'HIGH_LOAD', 'RED', 1.6, 'REST')]', -2290);
  t('CHECK', 'HIGH_LOAD alert without load ratio',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status) VALUES ((SELECT MIN(player_id) FROM player), 'HIGH_LOAD', 'RED')]', -2290);
  t('CHECK', 'Audit action "TRUNCATE" (allowed INSERT, UPDATE, DELETE)',
    q'[INSERT INTO audit_log (action, table_name, outcome) VALUES ('TRUNCATE', 'SESSION_LOAD', 'ALLOWED')]', -2290);
  t('CHECK', 'Audit outcome "MAYBE" (allowed ALLOWED, DENIED)',
    q'[INSERT INTO audit_log (action, table_name, outcome) VALUES ('INSERT', 'SESSION_LOAD', 'MAYBE')]', -2290);

  -- FOREIGN KEY ------------------------------------------------------
  t('FOREIGN KEY', 'Session for a player that does not exist',
    q'[INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES (999999, DATE '2026-01-01', 5, 60)]', -2291);
  t('FOREIGN KEY', 'Player in a team that does not exist',
    q'[INSERT INTO player (player_code, team_id) VALUES ('TeamZ-test-player', 999999)]', -2291);
  t('FOREIGN KEY', 'Injury location with a body part that does not exist',
    q'[INSERT INTO injury_location (injury_id, location_id, severity) VALUES ((SELECT MIN(injury_id) FROM injury_report), 999999, 'minor')]', -2291);
  t('FOREIGN KEY', 'Alert for a player that does not exist',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio) VALUES (999999, 'HIGH_LOAD', 'RED', 1.6)]', -2291);

  -- POSITIVE: a correct row must be accepted (then rolled back) -------
  t('VALID DATA', 'Correct session is accepted (srpe is computed)',
    q'[INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES ((SELECT MIN(player_id) FROM player), DATE '2026-01-01', 6, 60)]', 0);
  t('VALID DATA', 'Correct HIGH_LOAD alert is accepted',
    q'[INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio) VALUES ((SELECT MIN(player_id) FROM player), 'HIGH_LOAD', 'RED', 1.6)]', 0);
END;
/

-- Evidence 1: one line per test ---------------------------------------
SELECT test_no, category, test_name, constraint_hit, result
  FROM constraint_test_log ORDER BY test_no;

-- Evidence 2: the full Oracle message for each rejected statement -------
SELECT test_no, actual_code, oracle_message
  FROM constraint_test_log ORDER BY test_no;

-- Evidence 3: summary with time ----------------------------------------
SELECT COUNT(*)                                     AS tests_run,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS')    AS checked_at
  FROM constraint_test_log;

-- Evidence 4: no test rows were left behind ----------------------------
SELECT (SELECT COUNT(*) FROM session_load) AS session_load_rows,
       (SELECT COUNT(*) FROM risk_alert)   AS risk_alert_rows,
       (SELECT COUNT(*) FROM audit_log)    AS audit_log_rows,
       (SELECT COUNT(*) FROM team)         AS team_rows
  FROM dual;
