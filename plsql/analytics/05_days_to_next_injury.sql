-- =====================================================================
-- Script   : 05_days_to_next_injury.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Business question : How many days pass between a player's injury report and the next one?
-- Window function   : LEAD(report_date) OVER (PARTITION BY player ORDER BY report_date)
-- Decision it helps : Very short gaps suggest players return too early; the medical team can extend recovery.

-- Reports on consecutive days are the same injury reported again, not a new one,
-- so only gaps of 7 days or more are counted as a new injury episode.
SELECT player_code, report_date, next_report_date, days_to_next,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM (SELECT p.player_code, r.report_date,
               LEAD(r.report_date) OVER (PARTITION BY r.player_id ORDER BY r.report_date) AS next_report_date,
               LEAD(r.report_date) OVER (PARTITION BY r.player_id ORDER BY r.report_date) - r.report_date AS days_to_next
          FROM injury_report r JOIN player p ON p.player_id = r.player_id)
 WHERE days_to_next >= 7
 ORDER BY days_to_next, player_code
 FETCH FIRST 10 ROWS ONLY;
