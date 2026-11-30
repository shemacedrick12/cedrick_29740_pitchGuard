-- =====================================================================
-- Script   : 04_moving_average_weekly_load.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Business question : How does one player's weekly load compare with their own recent 4-week average?
-- Window function   : AVG(total_load) OVER (PARTITION BY player ORDER BY week_start ROWS BETWEEN 3 PRECEDING AND CURRENT ROW)
-- Decision it helps : A week far above the moving average is a spike; a week far below shows the player is under-trained.

SELECT player_code, week_start, total_load,
       ROUND(AVG(total_load) OVER (PARTITION BY player_id ORDER BY week_start
                                   ROWS BETWEEN 3 PRECEDING AND CURRENT ROW), 0) AS avg_last_4_weeks,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM vw_weekly_load
 WHERE player_id = (SELECT MIN(player_id) FROM player)
 ORDER BY week_start
 FETCH FIRST 12 ROWS ONLY;
