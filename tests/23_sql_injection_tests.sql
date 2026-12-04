-- =====================================================================
-- Script   : 23_sql_injection_tests.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Tests of SQL injection against sp_search_players: attack text is sent in the
--            search text and in the sort parameter. Also shows, for comparison, that
--            the UNSAFE way (gluing text into the query) would have leaked data.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: Phase VI step 4 (needs 21)
-- =====================================================================

BEGIN EXECUTE IMMEDIATE 'DROP TABLE inj_test_log PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/
CREATE TABLE inj_test_log (
  test_no      NUMBER(4),
  scenario     VARCHAR2(80),
  attack_input VARCHAR2(80),
  expected     VARCHAR2(30),
  actual       VARCHAR2(30),
  result       VARCHAR2(4),
  tested_at    TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pitchguard_data;

DECLARE
  v_no     NUMBER := 0;
  v_code   player.player_code%TYPE;
  v_all    NUMBER;
  v_p0     NUMBER;
  v_t0     NUMBER;
  v_n      NUMBER;

  PROCEDURE chk (p_scn VARCHAR2, p_in VARCHAR2, p_exp VARCHAR2, p_act VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    v_no := v_no + 1;
    INSERT INTO inj_test_log (test_no, scenario, attack_input, expected, actual, result)
    VALUES (v_no, p_scn, SUBSTR(p_in, 1, 80), p_exp, p_act,
            CASE WHEN p_exp = p_act THEN 'PASS' ELSE 'FAIL' END);
    COMMIT;
  END chk;

  -- the SAFE procedure: 'found', 'none', or the error code
  FUNCTION safe_search (p_pref VARCHAR2, p_sort VARCHAR2 DEFAULT 'PLAYER_CODE') RETURN VARCHAR2 IS
    v_rc SYS_REFCURSOR;
    v_id NUMBER;
    v_cd VARCHAR2(60);
    v_tm NUMBER;
    v_cnt NUMBER := 0;
  BEGIN
    sp_search_players(p_pref, p_sort, v_rc);
    LOOP
      FETCH v_rc INTO v_id, v_cd, v_tm;
      EXIT WHEN v_rc%NOTFOUND;
      v_cnt := v_cnt + 1;
    END LOOP;
    CLOSE v_rc;
    RETURN CASE WHEN v_cnt > 0 THEN 'found' ELSE 'none' END;
  EXCEPTION
    WHEN OTHERS THEN RETURN TO_CHAR(SQLCODE);
  END safe_search;

  -- the UNSAFE pattern, only to demonstrate the danger: text glued into the query
  FUNCTION unsafe_count (p_input VARCHAR2) RETURN NUMBER IS
    v_cnt NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM player WHERE player_code = ''' || p_input || ''''
      INTO v_cnt;
    RETURN v_cnt;
  END unsafe_count;
BEGIN
  SELECT MIN(player_code) INTO v_code FROM player;
  SELECT COUNT(*) INTO v_p0 FROM player;
  SELECT COUNT(*) INTO v_t0 FROM team;

  -- Normal use ------------------------------------------------------------
  chk('Normal: search by the first 3 letters of a code', SUBSTR(v_code, 1, 3), 'found', safe_search(SUBSTR(v_code, 1, 3)));
  chk('Normal: sort by player_id (lower case accepted)', 'player_id', 'found', safe_search(SUBSTR(v_code, 1, 3), 'player_id'));
  chk('Normal: no sort given uses the default', 'NULL', 'found', safe_search(SUBSTR(v_code, 1, 3), NULL));

  -- Injection in the SEARCH TEXT: it is only text, nothing matches --------
  chk('Attack: always-true condition in the search text', q'[' OR '1'='1]', 'none', safe_search(q'[' OR '1'='1]'));
  chk('Attack: comment to cut the rest of the query', q'[x' --]', 'none', safe_search(q'[x' --]'));
  chk('Attack: UNION to read other data', q'[' UNION SELECT 1,'hacked',1 FROM dual --]', 'none',
      safe_search(q'[' UNION SELECT 1,'hacked',1 FROM dual --]'));
  chk('Attack: wildcard % to list every player', '%', 'none', safe_search('%'));

  -- Injection in the SORT parameter: refused by the white list (-20013) -----
  chk('Attack: second statement in the sort column', 'player_id; DROP TABLE team', '-20013',
      safe_search(SUBSTR(v_code, 1, 3), 'player_id; DROP TABLE team'));
  chk('Attack: sub-query in the sort column', 'player_id,(SELECT COUNT(*) FROM team)', '-20013',
      safe_search(SUBSTR(v_code, 1, 3), 'player_id,(SELECT COUNT(*) FROM team)'));
  chk('Attack: column that is not in the list', 'player_code DESC, 1', '-20013',
      safe_search(SUBSTR(v_code, 1, 3), 'player_code DESC, 1'));

  -- For comparison: the unsafe way gives away EVERY row --------------------
  v_all := unsafe_count(q'[' OR '1'='1]');
  chk('UNSAFE pattern (demonstration only): same attack leaks every player', q'[' OR '1'='1]',
      TO_CHAR(v_p0), TO_CHAR(v_all));

  -- Nothing was damaged ---------------------------------------------------
  SELECT COUNT(*) INTO v_n FROM team;
  chk('After all attacks: table team intact (row count)', 'DROP TABLE team', TO_CHAR(v_t0), TO_CHAR(v_n));
  SELECT COUNT(*) INTO v_n FROM player;
  chk('After all attacks: table player intact (row count)', '-', TO_CHAR(v_p0), TO_CHAR(v_n));
END;
/

-- Evidence 1: every attack and what happened ---------------------------------
SELECT test_no, scenario, attack_input, expected, actual, result
  FROM inj_test_log ORDER BY test_no;

-- Evidence 2: summary ----------------------------------------------------------
SELECT COUNT(*) AS tests_run,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM inj_test_log;
