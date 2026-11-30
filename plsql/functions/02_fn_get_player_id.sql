-- =====================================================================
-- Script   : 02_fn_get_player_id.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Lookup function: turns a player code into the player_id.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 2 of 11
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_get_player_id (
  p_player_code IN player.player_code%TYPE
) RETURN player.player_id%TYPE
IS
  v_player_id player.player_id%TYPE;
BEGIN
  SELECT player_id INTO v_player_id FROM player WHERE player_code = p_player_code;
  RETURN v_player_id;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20001, 'Player not found: ' || p_player_code);
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20099, 'fn_get_player_id failed: ' || SQLERRM);
END fn_get_player_id;
/

SELECT fn_get_player_id(player_code) AS player_id, player_code,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM player WHERE player_id = (SELECT MIN(player_id) FROM player);
