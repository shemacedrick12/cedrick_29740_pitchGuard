-- =====================================================================
-- Script   : 09_sp_register_injury.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Procedure: saves an injury report and its body locations as one all-or-nothing unit.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 9 of 11 (needs function 02)
-- =====================================================================
-- Parameters: IN player code, date, location 1 + severity 1, optional location 2 +
-- severity 2; OUT injury_id. If anything fails, ROLLBACK TO the savepoint removes
-- the report and any location already saved, then the error is re-raised.

CREATE OR REPLACE PROCEDURE sp_register_injury (
  p_player_code  IN  player.player_code%TYPE,
  p_report_date  IN  injury_report.report_date%TYPE,
  p_location_1   IN  body_location.location_code%TYPE,
  p_severity_1   IN  injury_location.severity%TYPE,
  p_location_2   IN  body_location.location_code%TYPE DEFAULT NULL,
  p_severity_2   IN  injury_location.severity%TYPE    DEFAULT NULL,
  p_injury_id    OUT injury_report.injury_id%TYPE
)
IS
  v_player_id player.player_id%TYPE;

  -- private helper: saves one body location of the current report
  PROCEDURE add_location (p_code body_location.location_code%TYPE,
                          p_sev  injury_location.severity%TYPE) IS
    v_location_id body_location.location_id%TYPE;
  BEGIN
    BEGIN
      SELECT location_id INTO v_location_id FROM body_location WHERE location_code = p_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20005, 'Unknown body location: ' || p_code);
    END;
    IF p_sev IS NULL OR p_sev NOT IN ('minor', 'major') THEN
      RAISE_APPLICATION_ERROR(-20010, 'Severity must be minor or major, not ' || NVL(p_sev, 'NULL'));
    END IF;
    BEGIN
      INSERT INTO injury_location (injury_id, location_id, severity)
      VALUES (p_injury_id, v_location_id, p_sev);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20011, 'Location listed twice: ' || p_code);
    END;
  END add_location;
BEGIN
  SAVEPOINT sp_injury_start;
  p_injury_id := NULL;

  v_player_id := fn_get_player_id(p_player_code);            -- -20001 if unknown

  BEGIN
    INSERT INTO injury_report (player_id, report_date)
    VALUES (v_player_id, p_report_date)
    RETURNING injury_id INTO p_injury_id;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(-20004, 'Injury already reported for ' || p_player_code ||
                              ' on ' || TO_CHAR(p_report_date, 'YYYY-MM-DD'));
  END;

  add_location(p_location_1, p_severity_1);
  IF p_location_2 IS NOT NULL THEN
    add_location(p_location_2, p_severity_2);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK TO sp_injury_start;
    p_injury_id := NULL;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'sp_register_injury failed: ' || SQLERRM);
END sp_register_injury;
/
SHOW ERRORS PROCEDURE sp_register_injury
