-- =====================================================================
-- Script   : 04_views.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Create four views: reporting, summary, read-only and check-option.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- vw_session_report : REPORTING view, joins TEAM, PLAYER and SESSION_LOAD
--                     into one readable list for the coach.
-- vw_weekly_load    : SUMMARY view (GROUP BY), total load per player per week.
-- vw_injury_history : PROTECTED view WITH READ ONLY. Medical history must be
--                     read, never changed through a view.
-- vw_open_alerts    : PROTECTED view WITH CHECK OPTION. The dashboard may
--                     update open alerts, but no row can be changed so that it
--                     leaves the view (an alert cannot be closed through it).

CREATE OR REPLACE VIEW vw_session_report AS
SELECT t.team_name, p.player_id, p.player_code,
       s.session_date, s.rpe, s.duration_min, s.srpe
FROM   session_load s
JOIN   player p ON p.player_id = s.player_id
JOIN   team   t ON t.team_id   = p.team_id;

CREATE OR REPLACE VIEW vw_weekly_load AS
SELECT p.player_id, p.player_code,
       TRUNC(s.session_date, 'IW')  AS week_start,
       COUNT(*)                     AS sessions,
       SUM(s.srpe)                  AS total_load,
       ROUND(AVG(s.rpe), 1)         AS avg_rpe
FROM   session_load s
JOIN   player p ON p.player_id = s.player_id
GROUP  BY p.player_id, p.player_code, TRUNC(s.session_date, 'IW');

CREATE OR REPLACE VIEW vw_injury_history AS
SELECT t.team_name, p.player_code, r.injury_id, r.report_date,
       b.location_code, l.severity
FROM   injury_report r
JOIN   injury_location l ON l.injury_id   = r.injury_id
JOIN   body_location   b ON b.location_id = l.location_id
JOIN   player          p ON p.player_id   = r.player_id
JOIN   team            t ON t.team_id     = p.team_id
WITH READ ONLY CONSTRAINT ro_vw_injury_history;

CREATE OR REPLACE VIEW vw_open_alerts AS
SELECT alert_id, player_id, alert_date, alert_type, risk_status,
       load_ratio, alert_status, coach_decision, decided_at
FROM   risk_alert
WHERE  alert_status = 'OPEN'
WITH CHECK OPTION CONSTRAINT ck_vw_open_alerts;

-- Evidence: the views exist and are valid.
SELECT view_name, read_only,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   user_views
ORDER  BY view_name;
SELECT object_name, status FROM user_objects WHERE object_type = 'VIEW' ORDER BY object_name;
