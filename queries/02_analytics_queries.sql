-- =====================================================================
-- Script   : 02_analytics_queries.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Example questions a coach asks, answered from the loaded tables.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================

-- Q1. Weekly load of each team (join + GROUP BY over a view) -----------
SELECT v.week_start, t.team_name, SUM(v.total_load) AS team_load
  FROM vw_weekly_load v
  JOIN player p ON p.player_id = v.player_id
  JOIN team   t ON t.team_id   = p.team_id
 GROUP BY v.week_start, t.team_name
 ORDER BY v.week_start, t.team_name
 FETCH FIRST 10 ROWS ONLY;

-- Q2. Injuries per body part and severity (4-table join through the view)
SELECT location_code, severity, COUNT(*) AS cases
  FROM vw_injury_history
 GROUP BY location_code, severity
 ORDER BY cases DESC;

-- Q3. Players with the lowest average sleep (aggregate + HAVING) --------
SELECT p.player_code, ROUND(AVG(w.sleep_duration_h), 2) AS avg_sleep_h, COUNT(*) AS reports
  FROM wellness_report w JOIN player p ON p.player_id = w.player_id
 WHERE w.sleep_duration_h IS NOT NULL
 GROUP BY p.player_code
HAVING COUNT(*) >= 100
 ORDER BY avg_sleep_h
 FETCH FIRST 5 ROWS ONLY;

-- Q4. Sessions harder than the player's own average (correlated subquery)
SELECT p.player_code, s.session_date, s.srpe
  FROM session_load s JOIN player p ON p.player_id = s.player_id
 WHERE s.srpe > 2 * (SELECT AVG(x.srpe) FROM session_load x WHERE x.player_id = s.player_id)
 ORDER BY s.srpe DESC
 FETCH FIRST 10 ROWS ONLY;

-- Q5. Load rank of every player inside the team (window function) -------
SELECT team_name, player_code, total_load,
       RANK() OVER (PARTITION BY team_name ORDER BY total_load DESC) AS rank_in_team
  FROM (SELECT t.team_name, p.player_code, SUM(s.srpe) AS total_load
          FROM session_load s JOIN player p ON p.player_id = s.player_id
                              JOIN team   t ON t.team_id   = p.team_id
         GROUP BY t.team_name, p.player_code)
 ORDER BY team_name, rank_in_team
 FETCH FIRST 10 ROWS ONLY;
