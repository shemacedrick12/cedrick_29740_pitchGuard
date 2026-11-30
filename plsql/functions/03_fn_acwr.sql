-- =====================================================================
-- Script   : 03_fn_acwr.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Calculation function: acute:chronic load ratio of a player on a date.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 3 of 11 (needs 01)
-- =====================================================================
-- Ratio = load of the last ACUTE_DAYS / (load of the last CHRONIC_DAYS divided by
-- the number of acute windows in it). Window lengths come from app_config.
-- Returns NULL when there is too little history to trust the ratio.

CREATE OR REPLACE FUNCTION fn_acwr (
  p_player_id IN player.player_id%TYPE,
  p_as_of     IN DATE
) RETURN risk_alert.load_ratio%TYPE
IS
  v_acute_days    NUMBER;
  v_chronic_days  NUMBER;
  v_min_sessions  NUMBER;
  v_as_of         DATE;
  v_acute_load    NUMBER;
  v_chronic_load  NUMBER;
  v_sessions      NUMBER;
  v_weekly_avg    NUMBER;
BEGIN
  IF p_as_of IS NULL THEN
    RAISE_APPLICATION_ERROR(-20008, 'As-of date is required');
  END IF;
  v_as_of        := TRUNC(p_as_of);
  v_acute_days   := fn_get_config('ACUTE_DAYS');
  v_chronic_days := fn_get_config('CHRONIC_DAYS');
  v_min_sessions := fn_get_config('MIN_CHRONIC_SESSIONS');

  SELECT NVL(SUM(CASE WHEN session_date > v_as_of - v_acute_days THEN srpe END), 0),
         NVL(SUM(srpe), 0),
         COUNT(*)
    INTO v_acute_load, v_chronic_load, v_sessions
    FROM session_load
   WHERE player_id    = p_player_id
     AND session_date > v_as_of - v_chronic_days
     AND session_date <= v_as_of;

  IF v_sessions < v_min_sessions THEN
    RETURN NULL;                                   -- not enough history
  END IF;

  v_weekly_avg := v_chronic_load / (v_chronic_days / NULLIF(v_acute_days, 0));
  IF v_weekly_avg IS NULL OR v_weekly_avg = 0 THEN
    RETURN NULL;
  END IF;
  RETURN LEAST(ROUND(v_acute_load / v_weekly_avg, 2), 999.99);   -- fits NUMBER(5,2)
EXCEPTION
  WHEN VALUE_ERROR THEN
    RAISE_APPLICATION_ERROR(-20099, 'fn_acwr: value error ' || SQLERRM);
  WHEN ZERO_DIVIDE THEN
    RETURN NULL;
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;   -- keep my own messages
    RAISE_APPLICATION_ERROR(-20099, 'fn_acwr failed: ' || SQLERRM);
END fn_acwr;
/

SELECT p.player_id, fn_acwr(p.player_id, DATE '2021-06-30') AS acwr_2021_06_30,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM player p WHERE p.player_id = (SELECT MIN(player_id) FROM player);
