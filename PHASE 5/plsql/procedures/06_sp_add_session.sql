-- =====================================================================
-- Script   : 06_sp_add_session.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Procedure: saves a training session, or blocks it when the player has an open RED alert.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 6 of 11 (needs functions 01 to 05)
-- =====================================================================
-- Parameters: IN player code, date, RPE, duration; OUT load_id, srpe, status.
-- p_status is SAVED or BLOCKED. A blocked entry stores a BLOCKED_ENTRY alert.
-- No COMMIT here: the caller owns the transaction. The savepoint undoes this
-- procedure's own work if it fails halfway.

CREATE OR REPLACE PROCEDURE sp_add_session (
  p_player_code  IN  player.player_code%TYPE,
  p_session_date IN  session_load.session_date%TYPE,
  p_rpe          IN  session_load.rpe%TYPE,
  p_duration_min IN  session_load.duration_min%TYPE,
  p_load_id      OUT session_load.load_id%TYPE,
  p_srpe         OUT session_load.srpe%TYPE,
  p_status       OUT VARCHAR2
)
IS
  c_type_high_load CONSTANT risk_alert.alert_type%TYPE := 'HIGH_LOAD';
  c_type_blocked   CONSTANT risk_alert.alert_type%TYPE := 'BLOCKED_ENTRY';
  c_status_open    CONSTANT risk_alert.alert_status%TYPE := 'OPEN';
  c_risk_red       CONSTANT risk_alert.risk_status%TYPE := 'RED';
  v_player_id      player.player_id%TYPE;
  v_open_red       NUMBER;
  e_check_violated EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_check_violated, -2290);
BEGIN
  SAVEPOINT sp_add_session_start;
  p_load_id := NULL;
  p_srpe    := NULL;
  p_status  := NULL;

  IF p_session_date IS NULL THEN
    RAISE_APPLICATION_ERROR(-20002, 'Session date is required');
  END IF;
  IF fn_is_valid_session(p_rpe, p_duration_min) = 'N' THEN
    RAISE_APPLICATION_ERROR(-20002, 'Session values out of range (RPE ' || p_rpe ||
                            ', duration ' || p_duration_min || ')');
  END IF;

  v_player_id := fn_get_player_id(p_player_code);     -- raises -20001 if unknown

  SELECT COUNT(*) INTO v_open_red
    FROM risk_alert
   WHERE player_id    = v_player_id
     AND alert_type   = c_type_high_load
     AND risk_status  = c_risk_red
     AND alert_status = c_status_open;

  IF v_open_red > 0 THEN
    INSERT INTO risk_alert (player_id, alert_date, alert_type, risk_status, alert_status)
    VALUES (v_player_id, p_session_date, c_type_blocked, c_risk_red, c_status_open);
    p_status := 'BLOCKED';
  ELSE
    INSERT INTO session_load (player_id, session_date, rpe, duration_min)
    VALUES (v_player_id, p_session_date, p_rpe, p_duration_min)
    RETURNING load_id INTO p_load_id;
    SELECT srpe INTO p_srpe FROM session_load WHERE load_id = p_load_id;
    p_status := 'SAVED';
  END IF;
EXCEPTION
  WHEN e_check_violated THEN
    ROLLBACK TO sp_add_session_start;
    RAISE_APPLICATION_ERROR(-20002, 'Session rejected by a table rule: ' || SQLERRM);
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      ROLLBACK TO sp_add_session_start;
      RAISE;
    END IF;
    ROLLBACK TO sp_add_session_start;
    RAISE_APPLICATION_ERROR(-20099, 'sp_add_session failed: ' || SQLERRM);
END sp_add_session;
/
SHOW ERRORS PROCEDURE sp_add_session
