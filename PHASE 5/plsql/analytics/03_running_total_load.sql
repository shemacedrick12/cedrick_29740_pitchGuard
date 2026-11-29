-- =====================================================================
-- Script   : 03_running_total_load.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Business question : How much total load has one player accumulated session by session?
-- Window function   : SUM(srpe) OVER (PARTITION BY player ORDER BY date ROWS UNBOUNDED PRECEDING)
-- Decision it helps : Shows when a player nears a season load limit so rest can be planned.

SELECT player_id, session_date, srpe,
       SUM(srpe) OVER (PARTITION BY player_id ORDER BY session_date, load_id
                       ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM session_load
 WHERE player_id = (SELECT MIN(player_id) FROM player)
 ORDER BY session_date, load_id
 FETCH FIRST 15 ROWS ONLY;
