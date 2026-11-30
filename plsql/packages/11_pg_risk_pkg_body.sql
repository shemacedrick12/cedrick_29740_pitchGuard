-- =====================================================================
-- Script   : 11_pg_risk_pkg_body.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Package body: explicit cursor, BULK COLLECT with LIMIT, FORALL, and two private subprograms.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 11 of 11 (needs 10)
-- =====================================================================
-- Why bulk: one row-by-row loop would switch between the PL/SQL and SQL engines for
-- every player and every alert. BULK COLLECT fetches a batch of players in one
-- round trip, and FORALL saves a batch of alerts in one round trip.

CREATE OR REPLACE PACKAGE BODY pg_risk_pkg AS
  c_batch_size CONSTANT PLS_INTEGER := 20;      -- technical tuning value, not a business rule

  TYPE t_id_tab     IS TABLE OF player.player_id%TYPE      INDEX BY PLS_INTEGER;
  TYPE t_ratio_tab  IS TABLE OF risk_alert.load_ratio%TYPE INDEX BY PLS_INTEGER;
  TYPE t_status_tab IS TABLE OF risk_alert.risk_status%TYPE INDEX BY PLS_INTEGER;

  -- PRIVATE: is there already an open alert of this player for this day?
  FUNCTION fn_alert_exists (
    p_player_id IN player.player_id%TYPE,
    p_as_of     IN DATE
  ) RETURN BOOLEAN
  IS
    v_count NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_count
      FROM risk_alert
     WHERE player_id    = p_player_id
       AND alert_type   = c_type_high_load
       AND alert_status = c_status_open
       AND alert_date   = TRUNC(p_as_of);
    RETURN v_count > 0;
  END fn_alert_exists;

  -- PRIVATE: saves a whole batch of alerts with one FORALL.
  PROCEDURE sp_save_alerts (
    p_ids    IN t_id_tab,
    p_ratios IN t_ratio_tab,
    p_status IN t_status_tab,
    p_as_of  IN DATE
  )
  IS
  BEGIN
    IF p_ids.COUNT > 0 THEN
      FORALL i IN 1 .. p_ids.COUNT
        INSERT INTO risk_alert (player_id, alert_date, alert_type, risk_status, load_ratio, alert_status)
        VALUES (p_ids(i), TRUNC(p_as_of), c_type_high_load, p_status(i), p_ratios(i), c_status_open);
    END IF;
  END sp_save_alerts;

  -- PUBLIC
  PROCEDURE sp_run_daily_screening (
    p_as_of            IN  DATE,
    p_players_screened OUT NUMBER,
    p_alerts_raised    OUT NUMBER
  )
  IS
    CURSOR cur_players (p_date DATE) IS
      SELECT player_id, fn_acwr(player_id, p_date) AS ratio
        FROM player
       ORDER BY player_id;

    v_ids      t_id_tab;
    v_ratios   t_ratio_tab;
    a_ids      t_id_tab;
    a_ratios   t_ratio_tab;
    a_status   t_status_tab;
    v_status   VARCHAR2(10);
    v_n        PLS_INTEGER;
  BEGIN
    SAVEPOINT sp_screening_start;
    p_players_screened := 0;
    p_alerts_raised    := 0;

    IF p_as_of IS NULL THEN
      RAISE_APPLICATION_ERROR(-20008, 'As-of date is required');
    END IF;

    OPEN cur_players(p_as_of);
    LOOP
      FETCH cur_players BULK COLLECT INTO v_ids, v_ratios LIMIT c_batch_size;
      EXIT WHEN v_ids.COUNT = 0;

      a_ids.DELETE;  a_ratios.DELETE;  a_status.DELETE;
      FOR i IN 1 .. v_ids.COUNT LOOP
        v_status := fn_risk_status(v_ratios(i));
        IF v_status IN ('AMBER', 'RED') AND NOT fn_alert_exists(v_ids(i), p_as_of) THEN
          v_n := a_ids.COUNT + 1;
          a_ids(v_n)    := v_ids(i);
          a_ratios(v_n) := v_ratios(i);
          a_status(v_n) := v_status;
        END IF;
      END LOOP;

      sp_save_alerts(a_ids, a_ratios, a_status, p_as_of);
      p_players_screened := p_players_screened + v_ids.COUNT;
      p_alerts_raised    := p_alerts_raised    + a_ids.COUNT;
    END LOOP;
    CLOSE cur_players;
  EXCEPTION
    WHEN OTHERS THEN
      IF cur_players%ISOPEN THEN CLOSE cur_players; END IF;
      ROLLBACK TO sp_screening_start;
      p_players_screened := 0;
      p_alerts_raised    := 0;
      IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
      RAISE_APPLICATION_ERROR(-20099, 'sp_run_daily_screening failed: ' || SQLERRM);
  END sp_run_daily_screening;

  -- PUBLIC
  FUNCTION fn_open_alert_count (
    p_player_code IN player.player_code%TYPE
  ) RETURN NUMBER
  IS
    v_player_id player.player_id%TYPE;
    v_count     NUMBER;
  BEGIN
    v_player_id := fn_get_player_id(p_player_code);      -- -20001 if unknown
    SELECT COUNT(*) INTO v_count
      FROM risk_alert
     WHERE player_id = v_player_id AND alert_status = c_status_open;
    RETURN v_count;
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
      RAISE_APPLICATION_ERROR(-20099, 'fn_open_alert_count failed: ' || SQLERRM);
  END fn_open_alert_count;
END pg_risk_pkg;
/
SHOW ERRORS PACKAGE BODY pg_risk_pkg
