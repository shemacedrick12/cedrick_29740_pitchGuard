-- =====================================================================
-- Script   : 18_simple_triggers.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Seven simple (statement-level) triggers that enforce the weekday/holiday rule.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 3 of 4 in Phase VI step 2 (needs 17)
-- =====================================================================
-- One statement-level trigger per table. It runs once per statement (not per row):
-- first the rule (sp_check_day denies and logs on a weekday or holiday), then,
-- if the day is open, an ALLOWED line is logged ("the attempt passed the rule").
-- session_load has the compound trigger in script 19 instead.

CREATE OR REPLACE TRIGGER trg_team_rule
  BEFORE INSERT OR UPDATE OR DELETE ON team
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('TEAM', v_action);
  sp_log_attempt('TEAM', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_team_rule;
/

CREATE OR REPLACE TRIGGER trg_player_rule
  BEFORE INSERT OR UPDATE OR DELETE ON player
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('PLAYER', v_action);
  sp_log_attempt('PLAYER', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_player_rule;
/

CREATE OR REPLACE TRIGGER trg_body_location_rule
  BEFORE INSERT OR UPDATE OR DELETE ON body_location
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('BODY_LOCATION', v_action);
  sp_log_attempt('BODY_LOCATION', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_body_location_rule;
/

CREATE OR REPLACE TRIGGER trg_wellness_report_rule
  BEFORE INSERT OR UPDATE OR DELETE ON wellness_report
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('WELLNESS_REPORT', v_action);
  sp_log_attempt('WELLNESS_REPORT', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_wellness_report_rule;
/

CREATE OR REPLACE TRIGGER trg_injury_report_rule
  BEFORE INSERT OR UPDATE OR DELETE ON injury_report
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('INJURY_REPORT', v_action);
  sp_log_attempt('INJURY_REPORT', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_injury_report_rule;
/

CREATE OR REPLACE TRIGGER trg_injury_location_rule
  BEFORE INSERT OR UPDATE OR DELETE ON injury_location
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('INJURY_LOCATION', v_action);
  sp_log_attempt('INJURY_LOCATION', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_injury_location_rule;
/

CREATE OR REPLACE TRIGGER trg_risk_alert_rule
  BEFORE INSERT OR UPDATE OR DELETE ON risk_alert
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  sp_check_day('RISK_ALERT', v_action);
  sp_log_attempt('RISK_ALERT', v_action, 'ALLOWED', 'Passed the weekday/holiday rule');
END trg_risk_alert_rule;
/
