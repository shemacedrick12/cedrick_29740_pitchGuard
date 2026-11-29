-- =====================================================================
-- Script   : 02_week_over_week_change.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Business question : Which players had the biggest jump in weekly load compared with the week before?
-- Window function   : LAG(total_load) OVER (PARTITION BY player ORDER BY week_start)
-- Decision it helps : A jump of more than 50% in one week is a warning sign; the coach lowers next week's plan.

-- Only weeks with at least 3 sessions are compared: a week with one session
-- would give a huge percentage that says nothing about real load.
SELECT player_code, week_start, total_load, previous_week_load,
       ROUND(100 * (total_load - previous_week_load) / previous_week_load, 1) AS change_pct,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM (SELECT player_code, week_start, total_load, sessions,
               LAG(total_load) OVER (PARTITION BY player_id ORDER BY week_start) AS previous_week_load,
               LAG(sessions)   OVER (PARTITION BY player_id ORDER BY week_start) AS previous_sessions
          FROM vw_weekly_load)
 WHERE previous_week_load > 0 AND sessions >= 3 AND previous_sessions >= 3
 ORDER BY change_pct DESC
 FETCH FIRST 10 ROWS ONLY;
