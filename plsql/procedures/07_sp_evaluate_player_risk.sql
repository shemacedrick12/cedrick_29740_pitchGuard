-- =====================================================================
-- Script   : 07_sp_evaluate_player_risk.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Procedure: calculates a player's ratio and stores an alert when it is AMBER or RED.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 7 of 11 (needs functions 01 to 05)
-- =====================================================================
-- Parameters: IN player code, as-of date; OUT ratio, status.
-- One open HIGH_LOAD alert per player per day at most (no duplicates when re-run).

CREATE OR REPLACE PROCEDURE sp_evaluate_player_risk (
  p_player_code IN  player.player_code%TYPE,
  p_as_of       IN  DATE,
  p_ratio       OUT risk_alert.load_ratio%TYPE,
  p_status      OUT VARCHAR2
)
IS
  c_type_high_load CONSTANT risk_alert.alert_type%TYPE := 'HIGH_LOAD';
  c_status_open    CONSTANT risk_alert.alert_status%TYPE := 'OPEN';
  v_player_id      player.player_id%TYPE;
  v_exists         NUMBER;
BEGIN
  SAVEPOINT sp_evaluate_start;
  p_ratio  := NULL;
  p_status := NULL;

  v_player_id := fn_get_player_id(p_player_code);     -- -20001 if unknown
  p_ratio     := fn_acwr(v_player_id, p_as_of);       -- -20008 if date missing
  p_status    := fn_risk_status(p_ratio);

  IF p_status IN ('AMBER', 'RED') THEN
    SELECT COUNT(*) INTO v_exists
      FROM risk_alert
     WHERE player_id    = v_player_id
       AND alert_type   = c_type_high_load
       AND alert_status = c_status_open
       AND alert_date   = TRUNC(p_as_of);
    IF v_exists = 0 THEN
      INSERT INTO risk_alert (player_id, alert_date, alert_type, risk_status, load_ratio, alert_status)
      VALUES (v_player_id, TRUNC(p_as_of), c_type_high_load, p_status, p_ratio, c_status_open);
    END IF;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK TO sp_evaluate_start;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'sp_evaluate_player_risk failed: ' || SQLERRM);
END sp_evaluate_player_risk;
/
SHOW ERRORS PROCEDURE sp_evaluate_player_risk
