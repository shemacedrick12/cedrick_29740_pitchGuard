-- =====================================================================
-- Script   : 09_cascade_tests.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Show what each referential action really does when a parent
--            row is deleted or its key is changed, and test the two view
--            options (WITH READ ONLY, WITH CHECK OPTION).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Two temporary players are created for the tests and everything is rolled
-- back at the end, so the loaded data is not touched. The test log is written
-- with an autonomous transaction so that it survives that rollback.

-- Evidence 1: the delete rule of every foreign key ---------------------
SELECT constraint_name, table_name, delete_rule,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_constraints
 WHERE constraint_type = 'R'
 ORDER BY delete_rule, table_name;

BEGIN EXECUTE IMMEDIATE 'DROP TABLE referential_test_log PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/
CREATE TABLE referential_test_log (
  step_no   NUMBER(3),
  rule      VARCHAR2(20),
  test_name VARCHAR2(90),
  expected  VARCHAR2(60),
  actual    VARCHAR2(60),
  result    VARCHAR2(4),
  tested_at TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pitchguard_data;

DECLARE
  v_step   NUMBER := 0;
  v_team   NUMBER;
  v_pid    NUMBER;      -- test player 1: has sessions, wellness, injury
  v_pid2   NUMBER;      -- test player 2: has only an alert and an audit row
  v_inj    NUMBER;
  v_loc1   NUMBER;
  v_loc2   NUMBER;
  v_aud    NUMBER;
  v_any    NUMBER;
  v_before NUMBER;
  v_after  NUMBER;
  v_kept   NUMBER;
  v_nulled NUMBER;
  v_res    VARCHAR2(60);

  PROCEDURE lg(p_rule VARCHAR2, p_name VARCHAR2, p_exp VARCHAR2, p_act VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    v_step := v_step + 1;
    INSERT INTO referential_test_log (step_no, rule, test_name, expected, actual, result)
    VALUES (v_step, p_rule, p_name, p_exp, p_act, CASE WHEN p_exp = p_act THEN 'PASS' ELSE 'FAIL' END);
    COMMIT;
  END;
BEGIN
  -- Set-up: temporary rows --------------------------------------------
  SELECT MIN(team_id) INTO v_team FROM team;
  SELECT MIN(location_id), MAX(location_id) INTO v_loc1, v_loc2 FROM body_location;
  SELECT MIN(player_id) INTO v_any FROM player;

  INSERT INTO player (player_code, team_id) VALUES ('TEST-ref-player-1', v_team) RETURNING player_id INTO v_pid;
  INSERT INTO player (player_code, team_id) VALUES ('TEST-ref-player-2', v_team) RETURNING player_id INTO v_pid2;
  INSERT INTO session_load (player_id, session_date, rpe, duration_min) VALUES (v_pid, DATE '2026-01-01', 5, 60);
  INSERT INTO wellness_report (player_id, report_date, fatigue) VALUES (v_pid, DATE '2026-01-01', 3);
  INSERT INTO injury_report (player_id, report_date) VALUES (v_pid, DATE '2026-01-01') RETURNING injury_id INTO v_inj;
  INSERT INTO injury_location (injury_id, location_id, severity) VALUES (v_inj, v_loc1, 'minor');
  INSERT INTO injury_location (injury_id, location_id, severity) VALUES (v_inj, v_loc2, 'major');
  INSERT INTO risk_alert (player_id, alert_type, risk_status, load_ratio) VALUES (v_pid2, 'HIGH_LOAD', 'RED', 1.6);
  INSERT INTO audit_log (player_id, action, table_name, outcome, details)
  VALUES (v_pid2, 'INSERT', 'SESSION_LOAD', 'ALLOWED', 'referential test') RETURNING audit_id INTO v_aud;

  -- NO ACTION: the parent cannot be deleted while children exist ------
  BEGIN DELETE FROM player WHERE player_id = v_pid; v_res := 'deleted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('NO ACTION', 'Delete a player that still has sessions, wellness and injuries', 'ORA-02292', v_res);

  BEGIN DELETE FROM team WHERE team_id = v_team; v_res := 'deleted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('NO ACTION', 'Delete a team that still has players', 'ORA-02292', v_res);

  BEGIN DELETE FROM body_location WHERE location_id = v_loc1; v_res := 'deleted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('NO ACTION', 'Delete a body location used by an injury', 'ORA-02292', v_res);

  -- No ON UPDATE CASCADE in Oracle: a parent key in use cannot change --
  BEGIN UPDATE team SET team_id = team_id + 1000 WHERE team_id = v_team; v_res := 'updated';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('NO ACTION', 'Change the team_id of a team that has players (no ON UPDATE CASCADE)', 'ORA-02292', v_res);

  -- ON DELETE CASCADE: injury_report -> injury_location ----------------
  SELECT COUNT(*) INTO v_before FROM injury_location WHERE injury_id = v_inj;
  DELETE FROM injury_report WHERE injury_id = v_inj;
  SELECT COUNT(*) INTO v_after FROM injury_location WHERE injury_id = v_inj;
  lg('CASCADE', 'Delete an injury report: its body-part rows are deleted too',
     '2 -> 0', v_before || ' -> ' || v_after);

  -- ON DELETE CASCADE (risk_alert) and SET NULL (audit_log) on player 2 -
  SELECT COUNT(*) INTO v_before FROM risk_alert WHERE player_id = v_pid2;
  DELETE FROM player WHERE player_id = v_pid2;
  SELECT COUNT(*) INTO v_after  FROM risk_alert WHERE player_id = v_pid2;
  lg('CASCADE', 'Delete a player: the risk alerts of that player are deleted too',
     '1 -> 0', v_before || ' -> ' || v_after);

  SELECT COUNT(*), COUNT(*) - COUNT(player_id) INTO v_kept, v_nulled
    FROM audit_log WHERE audit_id = v_aud;
  lg('SET NULL', 'Delete a player: the audit row is kept and its player_id becomes NULL',
     '1 kept, 1 set to NULL', v_kept || ' kept, ' || v_nulled || ' set to NULL');

  -- The correct order: children first, then the parent ------------------
  DELETE FROM session_load    WHERE player_id = v_pid;
  DELETE FROM wellness_report WHERE player_id = v_pid;
  BEGIN DELETE FROM player WHERE player_id = v_pid; v_res := 'deleted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('NO ACTION', 'Delete the player after its sessions and wellness reports are removed', 'deleted', v_res);

  -- Views ----------------------------------------------------------------
  BEGIN
    INSERT INTO vw_injury_history (team_name, player_code) VALUES ('x', 'y'); v_res := 'inserted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('VIEW READ ONLY', 'Insert through vw_injury_history (WITH READ ONLY, join view)', 'ORA-01779', v_res);

  BEGIN
    UPDATE vw_injury_history SET severity = 'minor' WHERE ROWNUM = 1; v_res := 'updated';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('VIEW READ ONLY', 'Update through vw_injury_history (WITH READ ONLY)', 'ORA-42399', v_res);

  BEGIN
    INSERT INTO vw_open_alerts (player_id, alert_type, risk_status, load_ratio, alert_status)
    VALUES (v_any, 'HIGH_LOAD', 'RED', 1.6, 'ARCHIVED'); v_res := 'inserted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('VIEW CHECK OPTION', 'Insert an ARCHIVED alert through vw_open_alerts (view shows OPEN only)', 'ORA-01402', v_res);

  BEGIN
    INSERT INTO vw_open_alerts (player_id, alert_type, risk_status, load_ratio, alert_status)
    VALUES (v_any, 'HIGH_LOAD', 'RED', 1.6, 'OPEN'); v_res := 'inserted';
  EXCEPTION WHEN OTHERS THEN v_res := 'ORA-' || LPAD(-SQLCODE, 5, '0'); END;
  lg('VIEW CHECK OPTION', 'Insert an OPEN alert through vw_open_alerts', 'inserted', v_res);

  ROLLBACK;   -- remove every temporary row
END;
/

-- Evidence 2: one line per test ------------------------------------------
SELECT step_no, rule, test_name, expected, actual, result
  FROM referential_test_log ORDER BY step_no;

-- Evidence 3: summary with time -------------------------------------------
SELECT COUNT(*) AS tests_run,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM referential_test_log;

-- Evidence 4: the real data is unchanged after the rollback ----------------
SELECT (SELECT COUNT(*) FROM player)          AS players,
       (SELECT COUNT(*) FROM session_load)    AS sessions,
       (SELECT COUNT(*) FROM wellness_report) AS wellness,
       (SELECT COUNT(*) FROM injury_report)   AS injury_reports,
       (SELECT COUNT(*) FROM injury_location) AS injury_locations,
       (SELECT COUNT(*) FROM risk_alert)      AS risk_alerts,
       (SELECT COUNT(*) FROM audit_log)       AS audit_rows
  FROM dual;
