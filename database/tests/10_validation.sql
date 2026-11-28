-- =====================================================================
-- Script   : 10_validation.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Final Phase IV validation: counts, orphans, constraint
--            status, naming, computed column, and sample analytic queries.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================

-- V1. Staging versus table row counts (difference must be 0) -----------
SELECT 'SESSION_LOAD' AS table_name, (SELECT COUNT(*) FROM stg_session) AS staging,
       (SELECT COUNT(*) FROM session_load) AS loaded,
       (SELECT COUNT(*) FROM stg_session) - (SELECT COUNT(*) FROM session_load) AS difference,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM dual
UNION ALL SELECT 'WELLNESS_REPORT', (SELECT COUNT(*) FROM stg_wellness), (SELECT COUNT(*) FROM wellness_report),
       (SELECT COUNT(*) FROM stg_wellness) - (SELECT COUNT(*) FROM wellness_report),
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') FROM dual
UNION ALL SELECT 'INJURY_LOCATION', (SELECT COUNT(*) FROM stg_injury), (SELECT COUNT(*) FROM injury_location),
       (SELECT COUNT(*) FROM stg_injury) - (SELECT COUNT(*) FROM injury_location),
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') FROM dual;

-- V2. Orphan rows: children without a parent (every count must be 0) ----
SELECT 'player without team' AS check_name, COUNT(*) AS orphans
  FROM player p WHERE NOT EXISTS (SELECT 1 FROM team t WHERE t.team_id = p.team_id)
UNION ALL SELECT 'session without player', COUNT(*)
  FROM session_load s WHERE NOT EXISTS (SELECT 1 FROM player p WHERE p.player_id = s.player_id)
UNION ALL SELECT 'wellness without player', COUNT(*)
  FROM wellness_report w WHERE NOT EXISTS (SELECT 1 FROM player p WHERE p.player_id = w.player_id)
UNION ALL SELECT 'injury report without player', COUNT(*)
  FROM injury_report r WHERE NOT EXISTS (SELECT 1 FROM player p WHERE p.player_id = r.player_id)
UNION ALL SELECT 'injury location without report', COUNT(*)
  FROM injury_location l WHERE NOT EXISTS (SELECT 1 FROM injury_report r WHERE r.injury_id = l.injury_id)
UNION ALL SELECT 'injury location without body part', COUNT(*)
  FROM injury_location l WHERE NOT EXISTS (SELECT 1 FROM body_location b WHERE b.location_id = l.location_id);

-- V3. Constraint status summary (all must be ENABLED and VALIDATED) -----
SELECT constraint_type, status, validated, COUNT(*) AS constraints
  FROM user_constraints
 GROUP BY constraint_type, status, validated
 ORDER BY constraint_type;

-- V4. No system-generated names (must return 0 rows) --------------------
SELECT constraint_name, table_name FROM user_constraints WHERE constraint_name LIKE 'SYS\_C%' ESCAPE '\';

-- V5. Computed column: srpe = rpe x duration for every row (must be 0) ---
SELECT COUNT(*) AS wrong_srpe FROM session_load WHERE srpe <> rpe * duration_min;

-- V6. Objects valid ---------------------------------------------------------
SELECT object_type, COUNT(*) AS objects, SUM(CASE WHEN status = 'VALID' THEN 1 ELSE 0 END) AS valid
  FROM user_objects
 WHERE object_type IN ('TABLE','INDEX','VIEW')
 GROUP BY object_type ORDER BY object_type;

-- V7. Join + GROUP BY: sessions and average load per team ---------------------
SELECT t.team_name, COUNT(DISTINCT p.player_id) AS players, COUNT(*) AS sessions,
       ROUND(AVG(s.srpe), 1) AS avg_srpe
  FROM team t JOIN player p ON p.team_id = t.team_id
              JOIN session_load s ON s.player_id = p.player_id
 GROUP BY t.team_name ORDER BY t.team_name;

-- V8. Subquery: players whose total load is above the average player ----------
SELECT p.player_code, SUM(s.srpe) AS total_load
  FROM player p JOIN session_load s ON s.player_id = p.player_id
 GROUP BY p.player_code
HAVING SUM(s.srpe) > (SELECT AVG(total) FROM (SELECT SUM(srpe) AS total FROM session_load GROUP BY player_id))
 ORDER BY total_load DESC
 FETCH FIRST 10 ROWS ONLY;

-- V9. View check: weekly load of one player -----------------------------------
SELECT * FROM vw_weekly_load
 WHERE player_id = (SELECT MIN(player_id) FROM player)
 ORDER BY week_start FETCH FIRST 5 ROWS ONLY;
