-- =====================================================================
-- Script   : 01_fn_get_config.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Lookup function: returns one setting from app_config.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 1 of 11 (needs 00_app_config.sql)
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_get_config (
  p_name IN app_config.param_name%TYPE
) RETURN app_config.param_value%TYPE
IS
  v_value app_config.param_value%TYPE;
BEGIN
  SELECT param_value INTO v_value FROM app_config WHERE param_name = p_name;
  RETURN v_value;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Setting not found: ' || p_name);
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20099, 'fn_get_config failed: ' || SQLERRM);
END fn_get_config;
/

SELECT fn_get_config('RISK_RED') AS risk_red, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM dual;
