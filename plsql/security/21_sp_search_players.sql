-- =====================================================================
-- Script   : 21_sp_search_players.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : The ONLY place in the project that builds a query as text (dynamic SQL),
--            so the only place SQL injection could happen. It is written safely:
--            the user's text goes in as a bind variable, the sort column comes
--            from a fixed list.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 1 of 3 in Phase VI step 4
-- =====================================================================

-- Defences, in order:
--  1. The search text is a BIND VARIABLE (:pat): it can never become SQL code.
--  2. LIKE wildcards typed by the user (% _) are escaped, so they are plain text.
--  3. A column name cannot be bound, so the sort column is chosen by a CASE
--     from a fixed list (white list). Anything else is refused with -20013.
--  4. DBMS_ASSERT.SIMPLE_SQL_NAME is a second check on the name that is pasted in.

CREATE OR REPLACE PROCEDURE sp_search_players (
  p_code_prefix IN  VARCHAR2,
  p_sort_by     IN  VARCHAR2 DEFAULT 'PLAYER_CODE',
  p_result      OUT SYS_REFCURSOR
)
IS
  v_col VARCHAR2(30);
  v_pat VARCHAR2(200);
BEGIN
  v_col := CASE UPPER(TRIM(NVL(p_sort_by, 'PLAYER_CODE')))
             WHEN 'PLAYER_CODE' THEN 'player_code'
             WHEN 'PLAYER_ID'   THEN 'player_id'
             WHEN 'TEAM_ID'     THEN 'team_id'
             ELSE NULL
           END;
  IF v_col IS NULL THEN
    RAISE_APPLICATION_ERROR(-20013,
      'Sort column not allowed (use PLAYER_CODE, PLAYER_ID or TEAM_ID): ' || SUBSTR(p_sort_by, 1, 30));
  END IF;
  v_col := DBMS_ASSERT.SIMPLE_SQL_NAME(v_col);

  v_pat := REPLACE(REPLACE(REPLACE(p_code_prefix, '\', '\\'), '%', '\%'), '_', '\_') || '%';

  OPEN p_result FOR
    'SELECT player_id, player_code, team_id FROM player '
    || 'WHERE player_code LIKE :pat ESCAPE ''\'' ORDER BY ' || v_col
    USING v_pat;
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'sp_search_players failed: ' || SQLERRM);
END sp_search_players;
/

SELECT object_name, object_type, status, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_objects WHERE object_name = 'SP_SEARCH_PLAYERS';
SELECT name, type, line, text FROM user_errors WHERE name = 'SP_SEARCH_PLAYERS' ORDER BY sequence;
