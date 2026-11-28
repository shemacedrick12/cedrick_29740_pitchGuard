-- =====================================================================
-- Script   : 07_load_tables.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Load the cleaned staging data into the real tables, parents
--            first, then children, so every foreign key finds its parent.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Run 05_staging_load.sql and 06_clean.sql first.
-- Load order: TEAM -> PLAYER -> BODY_LOCATION -> SESSION_LOAD ->
--             WELLNESS_REPORT -> INJURY_REPORT -> INJURY_LOCATION.
-- RISK_ALERT and AUDIT_LOG have no source data (they are filled later by
-- the procedures and triggers of Phases V and VI).
-- SRPE is a virtual column, so it is not inserted; Oracle computes it.

-- 0. Start empty so the script can be re-run (children first) ----------
DELETE FROM injury_location;
DELETE FROM injury_report;
DELETE FROM wellness_report;
DELETE FROM session_load;
DELETE FROM risk_alert;
DELETE FROM audit_log;
DELETE FROM player;
DELETE FROM team;
DELETE FROM body_location;
COMMIT;

-- 1. TEAM: the prefix of the player code before the first '-' ----------
INSERT INTO team (team_name)
SELECT DISTINCT SUBSTR(player_code, 1, INSTR(player_code, '-') - 1)
  FROM (SELECT player_code FROM stg_session
        UNION SELECT player_code FROM stg_wellness
        UNION SELECT player_code FROM stg_injury)
 ORDER BY 1;

-- 2. PLAYER: every distinct player code, linked to its team ------------
INSERT INTO player (player_code, team_id)
SELECT c.player_code, t.team_id
  FROM (SELECT player_code FROM stg_session
        UNION SELECT player_code FROM stg_wellness
        UNION SELECT player_code FROM stg_injury) c
  JOIN team t ON t.team_name = SUBSTR(c.player_code, 1, INSTR(c.player_code, '-') - 1)
 ORDER BY c.player_code;

-- 3. BODY_LOCATION: the distinct injury locations ----------------------
INSERT INTO body_location (location_code)
SELECT DISTINCT body_location FROM stg_injury ORDER BY 1;

-- 4. SESSION_LOAD ------------------------------------------------------
INSERT INTO session_load (player_id, session_date, rpe, duration_min)
SELECT p.player_id, s.session_dt, s.rpe_n, s.duration_n
  FROM stg_session s
  JOIN player p ON p.player_code = s.player_code
 ORDER BY p.player_id, s.session_dt;

-- 5. WELLNESS_REPORT (missing answers stay NULL) -----------------------
INSERT INTO wellness_report (player_id, report_date, fatigue, mood, readiness,
                             sleep_duration_h, sleep_quality, soreness, stress)
SELECT p.player_id, w.report_dt, w.fatigue_n, w.mood_n, w.readiness_n,
       w.sleep_duration_n, w.sleep_quality_n, w.soreness_n, w.stress_n
  FROM stg_wellness w
  JOIN player p ON p.player_code = w.player_code
 ORDER BY p.player_id, w.report_dt;

-- 6. INJURY_REPORT: one row per player and day -------------------------
INSERT INTO injury_report (player_id, report_date)
SELECT DISTINCT p.player_id, i.report_dt
  FROM stg_injury i
  JOIN player p ON p.player_code = i.player_code
 ORDER BY 1, 2;

-- 7. INJURY_LOCATION: one row per injured body part of a report --------
INSERT INTO injury_location (injury_id, location_id, severity)
SELECT r.injury_id, b.location_id, i.severity
  FROM stg_injury i
  JOIN player        p ON p.player_code   = i.player_code
  JOIN injury_report r ON r.player_id     = p.player_id AND r.report_date = i.report_dt
  JOIN body_location b ON b.location_code = i.body_location;

COMMIT;

-- 8. Evidence: rows in each table, and what they should be --------------
SELECT 'TEAM' AS table_name,
       (SELECT COUNT(*) FROM team) AS rows_loaded,
       (SELECT COUNT(DISTINCT SUBSTR(player_code, 1, INSTR(player_code, '-') - 1)) FROM stg_session) AS expected,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM dual
UNION ALL
SELECT 'PLAYER', (SELECT COUNT(*) FROM player),
       (SELECT COUNT(*) FROM (SELECT player_code FROM stg_session UNION SELECT player_code FROM stg_wellness
                              UNION SELECT player_code FROM stg_injury)),
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'BODY_LOCATION', (SELECT COUNT(*) FROM body_location),
       (SELECT COUNT(DISTINCT body_location) FROM stg_injury),
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'SESSION_LOAD', (SELECT COUNT(*) FROM session_load), (SELECT COUNT(*) FROM stg_session),
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'WELLNESS_REPORT', (SELECT COUNT(*) FROM wellness_report), (SELECT COUNT(*) FROM stg_wellness),
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'INJURY_REPORT', (SELECT COUNT(*) FROM injury_report),
       (SELECT COUNT(*) FROM (SELECT DISTINCT player_code, report_dt FROM stg_injury)),
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'INJURY_LOCATION', (SELECT COUNT(*) FROM injury_location), (SELECT COUNT(*) FROM stg_injury),
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'RISK_ALERT (Phase V)', (SELECT COUNT(*) FROM risk_alert), 0,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL
SELECT 'AUDIT_LOG (Phase VI)', (SELECT COUNT(*) FROM audit_log), 0,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM dual;

-- 9. Evidence: a few loaded rows (note SRPE is computed by Oracle) -----
SELECT * FROM team ORDER BY team_id;
SELECT load_id, player_id, session_date, rpe, duration_min, srpe
  FROM session_load ORDER BY load_id FETCH FIRST 5 ROWS ONLY;
SELECT * FROM wellness_report ORDER BY wellness_id FETCH FIRST 5 ROWS ONLY;
SELECT * FROM injury_location ORDER BY injury_id, location_id FETCH FIRST 5 ROWS ONLY;
