-- =====================================================================
-- Script   : 02_constraints.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Add every named constraint: PK, UNIQUE, CHECK, FOREIGN KEY with delete rules.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- All constraints are created ENABLED and VALIDATED (the Oracle default).
-- Naming: pk_<table>, uq_<table>_<column>, ck_<table>_<column>,
-- fk_<child>_<parent>. Primary-key and unique indexes are stored in the
-- Phase III index tablespace pitchguard_idx.
-- Referential actions (Oracle has no ON UPDATE CASCADE):
--   ON DELETE CASCADE   : fk_injury_location_injury_report, fk_risk_alert_player
--   ON DELETE SET NULL  : fk_audit_log_player
--   NO ACTION (default) : all the others (history must not be lost)

-- ---------- PRIMARY KEYS ----------
ALTER TABLE team            ADD CONSTRAINT pk_team            PRIMARY KEY (team_id)               USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE player          ADD CONSTRAINT pk_player          PRIMARY KEY (player_id)             USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE body_location   ADD CONSTRAINT pk_body_location   PRIMARY KEY (location_id)           USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE session_load    ADD CONSTRAINT pk_session_load    PRIMARY KEY (load_id)               USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE wellness_report ADD CONSTRAINT pk_wellness_report PRIMARY KEY (wellness_id)           USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE injury_report   ADD CONSTRAINT pk_injury_report   PRIMARY KEY (injury_id)             USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE injury_location ADD CONSTRAINT pk_injury_location PRIMARY KEY (injury_id, location_id) USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE risk_alert      ADD CONSTRAINT pk_risk_alert      PRIMARY KEY (alert_id)              USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE audit_log       ADD CONSTRAINT pk_audit_log       PRIMARY KEY (audit_id)              USING INDEX TABLESPACE pitchguard_idx;

-- ---------- UNIQUE ----------
ALTER TABLE team            ADD CONSTRAINT uq_team_team_name              UNIQUE (team_name)               USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE player          ADD CONSTRAINT uq_player_player_code          UNIQUE (player_code)             USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE body_location   ADD CONSTRAINT uq_body_location_location_code UNIQUE (location_code)           USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE wellness_report ADD CONSTRAINT uq_wellness_report_player_date UNIQUE (player_id, report_date)  USING INDEX TABLESPACE pitchguard_idx;
ALTER TABLE injury_report   ADD CONSTRAINT uq_injury_report_player_date   UNIQUE (player_id, report_date)  USING INDEX TABLESPACE pitchguard_idx;

-- ---------- CHECK ----------
ALTER TABLE session_load ADD CONSTRAINT ck_session_load_rpe          CHECK (rpe BETWEEN 0 AND 10);
ALTER TABLE session_load ADD CONSTRAINT ck_session_load_duration_min CHECK (duration_min BETWEEN 0 AND 300);
ALTER TABLE session_load ADD CONSTRAINT ck_session_load_session_date CHECK (session_date >= DATE '2020-01-01');

ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_report_date      CHECK (report_date >= DATE '2020-01-01');
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_fatigue          CHECK (fatigue BETWEEN 1 AND 5);
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_mood             CHECK (mood BETWEEN 1 AND 5);
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_readiness        CHECK (readiness BETWEEN 1 AND 10);
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_sleep_duration_h CHECK (sleep_duration_h BETWEEN 1 AND 12);
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_sleep_quality    CHECK (sleep_quality BETWEEN 1 AND 5);
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_soreness         CHECK (soreness BETWEEN 1 AND 5);
ALTER TABLE wellness_report ADD CONSTRAINT ck_wellness_report_stress           CHECK (stress BETWEEN 1 AND 5);

ALTER TABLE injury_report   ADD CONSTRAINT ck_injury_report_report_date CHECK (report_date >= DATE '2020-01-01');
ALTER TABLE injury_location ADD CONSTRAINT ck_injury_location_severity  CHECK (severity IN ('minor','major'));

ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_alert_type    CHECK (alert_type IN ('HIGH_LOAD','BLOCKED_ENTRY'));
ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_risk_status   CHECK (risk_status IN ('RED','AMBER'));
ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_load_ratio    CHECK (load_ratio >= 0);
ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_alert_status  CHECK (alert_status IN ('OPEN','ACKNOWLEDGED','ARCHIVED'));
ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_coach_decision CHECK (coach_decision IN ('REST','REDUCE_LOAD','MONITOR'));
-- a decision and its time go together: both empty or both filled
ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_decided_at
  CHECK ((coach_decision IS NULL AND decided_at IS NULL) OR (coach_decision IS NOT NULL AND decided_at IS NOT NULL));
-- a HIGH_LOAD alert must carry the load ratio that caused it
ALTER TABLE risk_alert ADD CONSTRAINT ck_risk_alert_high_load
  CHECK (alert_type = 'BLOCKED_ENTRY' OR load_ratio IS NOT NULL);

ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_action  CHECK (action IN ('INSERT','UPDATE','DELETE'));
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_outcome CHECK (outcome IN ('ALLOWED','DENIED'));

-- ---------- FOREIGN KEYS ----------
ALTER TABLE player          ADD CONSTRAINT fk_player_team            FOREIGN KEY (team_id)     REFERENCES team (team_id);
ALTER TABLE session_load    ADD CONSTRAINT fk_session_load_player    FOREIGN KEY (player_id)   REFERENCES player (player_id);
ALTER TABLE wellness_report ADD CONSTRAINT fk_wellness_report_player FOREIGN KEY (player_id)   REFERENCES player (player_id);
ALTER TABLE injury_report   ADD CONSTRAINT fk_injury_report_player   FOREIGN KEY (player_id)   REFERENCES player (player_id);
ALTER TABLE injury_location ADD CONSTRAINT fk_injury_location_injury_report
  FOREIGN KEY (injury_id)   REFERENCES injury_report (injury_id) ON DELETE CASCADE;
ALTER TABLE injury_location ADD CONSTRAINT fk_injury_location_body_location
  FOREIGN KEY (location_id) REFERENCES body_location (location_id);
ALTER TABLE risk_alert      ADD CONSTRAINT fk_risk_alert_player
  FOREIGN KEY (player_id)   REFERENCES player (player_id) ON DELETE CASCADE;
ALTER TABLE audit_log       ADD CONSTRAINT fk_audit_log_player
  FOREIGN KEY (player_id)   REFERENCES player (player_id) ON DELETE SET NULL;

-- ---------- Evidence: name, type, table, status, validated ----------
COL constraint_name FORMAT A36
COL table_name      FORMAT A16
SELECT constraint_name,
       DECODE(constraint_type,'P','PRIMARY KEY','U','UNIQUE','C','CHECK/NOT NULL','R','FOREIGN KEY') AS type,
       table_name, status, validated, delete_rule
FROM   user_constraints
ORDER  BY table_name, constraint_type, constraint_name;
