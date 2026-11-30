-- =====================================================================
-- Script   : 05_fn_is_valid_session.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Validation function: Y if an RPE and duration are allowed, otherwise N.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 5 of 11 (needs 01)
-- =====================================================================
-- RPE must be a whole number from 0 to MAX_RPE; duration a whole number of
-- minutes from 0 to MAX_DURATION_MIN. Limits come from app_config.

CREATE OR REPLACE FUNCTION fn_is_valid_session (
  p_rpe      IN session_load.rpe%TYPE,
  p_duration IN session_load.duration_min%TYPE
) RETURN VARCHAR2
IS
BEGIN
  IF p_rpe IS NULL OR p_duration IS NULL THEN
    RETURN 'N';
  END IF;
  IF p_rpe <> TRUNC(p_rpe) OR p_duration <> TRUNC(p_duration) THEN
    RETURN 'N';                                    -- no fractions
  END IF;
  IF p_rpe BETWEEN 0 AND fn_get_config('MAX_RPE')
     AND p_duration BETWEEN 0 AND fn_get_config('MAX_DURATION_MIN') THEN
    RETURN 'Y';
  END IF;
  RETURN 'N';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'fn_is_valid_session failed: ' || SQLERRM);
END fn_is_valid_session;
/

SELECT fn_is_valid_session(6, 60) AS normal, fn_is_valid_session(10, 300) AS upper_edge,
       fn_is_valid_session(11, 60) AS rpe_too_high, fn_is_valid_session(5, 301) AS too_long,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM dual;
