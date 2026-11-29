-- =====================================================================
-- Script   : 10_pg_risk_pkg_spec.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Package specification: the public face of the daily risk screening.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 10 of 11 (needs functions 01 to 05)
-- =====================================================================
-- Public: the daily screening procedure and an open-alert counter.
-- Hidden (only in the body): the duplicate check and the bulk alert saver.

CREATE OR REPLACE PACKAGE pg_risk_pkg AS
  c_type_high_load CONSTANT risk_alert.alert_type%TYPE   := 'HIGH_LOAD';
  c_status_open    CONSTANT risk_alert.alert_status%TYPE := 'OPEN';

  -- Screens every player as of a date; saves one alert for each AMBER or RED player.
  -- No COMMIT: the caller decides.
  PROCEDURE sp_run_daily_screening (
    p_as_of           IN  DATE,
    p_players_screened OUT NUMBER,
    p_alerts_raised    OUT NUMBER
  );

  -- Number of open alerts of one player.
  FUNCTION fn_open_alert_count (
    p_player_code IN player.player_code%TYPE
  ) RETURN NUMBER;
END pg_risk_pkg;
/
SHOW ERRORS PACKAGE pg_risk_pkg
