-- =====================================================================
-- Script   : 01_rank_load_by_team.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Business question : Which five players carry the heaviest total training load in each team?
-- Window function   : RANK() OVER (PARTITION BY team ORDER BY total load DESC)
-- Decision it helps : The coach reviews the highest-load players first for rest or rotation.

SELECT team_name, player_code, total_load, load_rank,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM (SELECT t.team_name, p.player_code, SUM(s.srpe) AS total_load,
               RANK() OVER (PARTITION BY t.team_name ORDER BY SUM(s.srpe) DESC) AS load_rank
          FROM session_load s
          JOIN player p ON p.player_id = s.player_id
          JOIN team   t ON t.team_id   = p.team_id
         GROUP BY t.team_name, p.player_code)
 WHERE load_rank <= 5
 ORDER BY team_name, load_rank;
