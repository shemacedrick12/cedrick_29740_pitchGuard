-- =====================================================================
-- Script   : 03_indexes.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Create the indexes: every foreign key column plus the columns searched most.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- All indexes are stored in the index tablespace pitchguard_idx.
-- Oracle does not index foreign key columns by itself. Foreign keys already
-- covered by the LEADING column of an index made in 02_constraints.sql or
-- below:
--   injury_report.player_id   -> uq_injury_report_player_date
--   wellness_report.player_id -> uq_wellness_report_player_date
--   injury_location.injury_id -> pk_injury_location
--   session_load.player_id    -> idx_session_load_player_date

-- FK: player.team_id (roster per team, join PLAYER-TEAM)
CREATE INDEX idx_player_team_id ON player (team_id) TABLESPACE pitchguard_idx;

-- FK + composite: one player's sessions in date order (load history, weekly load)
CREATE INDEX idx_session_load_player_date ON session_load (player_id, session_date) TABLESPACE pitchguard_idx;

-- FK: injury_location.location_id (which reports involve a body location)
CREATE INDEX idx_injury_location_location_id ON injury_location (location_id) TABLESPACE pitchguard_idx;

-- Searched: wellness reports of one day (squad-wide daily check)
CREATE INDEX idx_wellness_report_report_date ON wellness_report (report_date) TABLESPACE pitchguard_idx;

-- FK: risk_alert.player_id (alerts of a player, ON DELETE CASCADE scan)
CREATE INDEX idx_risk_alert_player_id ON risk_alert (player_id) TABLESPACE pitchguard_idx;

-- Composite: the dashboard asks for OPEN alerts, newest first
CREATE INDEX idx_risk_alert_status_date ON risk_alert (alert_status, alert_date) TABLESPACE pitchguard_idx;

-- FK: audit_log.player_id (log of one player, ON DELETE SET NULL scan)
CREATE INDEX idx_audit_log_player_id ON audit_log (player_id) TABLESPACE pitchguard_idx;

-- Function-based: audit entries per calendar day, ignoring the time of day
CREATE INDEX idx_audit_log_action_day ON audit_log (TRUNC(action_time)) TABLESPACE pitchguard_idx;

-- Evidence: every index, its columns and its tablespace.
COL index_name FORMAT A34
COL table_name FORMAT A16
COL columns    FORMAT A28
SELECT i.index_name, i.table_name, i.uniqueness, i.tablespace_name,
       (SELECT LISTAGG(c.column_name, ', ') WITHIN GROUP (ORDER BY c.column_position)
        FROM user_ind_columns c WHERE c.index_name = i.index_name) AS columns
FROM   user_indexes i
ORDER  BY i.table_name, i.index_name;
