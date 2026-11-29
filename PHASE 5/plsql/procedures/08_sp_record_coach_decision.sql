-- =====================================================================
-- Script   : 08_sp_record_coach_decision.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Procedure: records the coach's decision on an alert and sets the alert status.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 8 of 11
-- =====================================================================
-- Parameters: IN alert id, IN decision; IN OUT status.
-- IN OUT p_alert_status: the caller passes the status wanted (ACKNOWLEDGED or ARCHIVED;
-- NULL means ACKNOWLEDGED) and gets back the status that was stored.

CREATE OR REPLACE PROCEDURE sp_record_coach_decision (
  p_alert_id     IN     risk_alert.alert_id%TYPE,
  p_decision     IN     risk_alert.coach_decision%TYPE,
  p_alert_status IN OUT risk_alert.alert_status%TYPE
)
IS
  v_current_status risk_alert.alert_status%TYPE;
  v_new_status     risk_alert.alert_status%TYPE;
BEGIN
  SAVEPOINT sp_decision_start;

  IF p_decision IS NULL OR p_decision NOT IN ('REST', 'REDUCE_LOAD', 'MONITOR') THEN
    RAISE_APPLICATION_ERROR(-20007, 'Decision not allowed: ' || NVL(p_decision, 'NULL') ||
                            ' (use REST, REDUCE_LOAD or MONITOR)');
  END IF;
  v_new_status := NVL(p_alert_status, 'ACKNOWLEDGED');
  IF v_new_status NOT IN ('ACKNOWLEDGED', 'ARCHIVED') THEN
    RAISE_APPLICATION_ERROR(-20007, 'Status not allowed here: ' || v_new_status ||
                            ' (use ACKNOWLEDGED or ARCHIVED)');
  END IF;

  BEGIN
    SELECT alert_status INTO v_current_status
      FROM risk_alert WHERE alert_id = p_alert_id FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Alert not found: ' || p_alert_id);
  END;

  UPDATE risk_alert
     SET coach_decision = p_decision,
         decided_at     = SYSTIMESTAMP,
         alert_status   = v_new_status
   WHERE alert_id = p_alert_id;

  p_alert_status := v_new_status;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK TO sp_decision_start;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'sp_record_coach_decision failed: ' || SQLERRM);
END sp_record_coach_decision;
/
SHOW ERRORS PROCEDURE sp_record_coach_decision
