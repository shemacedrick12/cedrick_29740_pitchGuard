-- =====================================================================
-- Script   : 00_app_config.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Phase V set-up. A small settings table so that business values
--            (risk thresholds, window lengths) are NOT written inside the code.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: first script of Phase V.
-- =====================================================================

BEGIN EXECUTE IMMEDIATE 'DROP TABLE app_config PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/

CREATE TABLE app_config (
  param_name   VARCHAR2(40)
               CONSTRAINT nn_app_config_param_name NOT NULL,
  param_value  NUMBER
               CONSTRAINT nn_app_config_param_value NOT NULL,
  description  VARCHAR2(200),
  CONSTRAINT pk_app_config PRIMARY KEY (param_name) USING INDEX TABLESPACE pitchguard_idx
) TABLESPACE pitchguard_data;

INSERT INTO app_config VALUES ('ACUTE_DAYS',    7,   'Length of the acute (recent) load window in days');
INSERT INTO app_config VALUES ('CHRONIC_DAYS',  28,  'Length of the chronic (background) load window in days');
INSERT INTO app_config VALUES ('RISK_RED',      1.5, 'Acute:chronic ratio at or above this is RED (high injury risk)');
INSERT INTO app_config VALUES ('RISK_AMBER',    1.3, 'Acute:chronic ratio at or above this (and below RED) is AMBER');
INSERT INTO app_config VALUES ('MAX_RPE',          10,  'Highest allowed rating of perceived exertion (matches ck_session_load_rpe)');
INSERT INTO app_config VALUES ('MAX_DURATION_MIN', 300, 'Longest allowed session in minutes (matches ck_session_load_duration_min)');
INSERT INTO app_config VALUES ('MIN_CHRONIC_SESSIONS', 4, 'Fewer sessions than this in the chronic window: ratio not reliable');
COMMIT;

-- Evidence: the settings and the time -----------------------------------
SELECT param_name, param_value, description,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM app_config ORDER BY param_name;
