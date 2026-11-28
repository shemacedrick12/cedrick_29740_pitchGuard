-- =====================================================================
-- Script   : 05_staging_load.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Load the raw (flattened) SoccerMon files into staging tables, all text.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Input : the three staging files made from the raw data by
--         data/scripts/make_staging.py, copied to C:\pitchguard_stage\
--         (stg_session.csv, stg_wellness.csv, stg_injury.csv).
-- Method: an EXTERNAL TABLE reads each file; a normal staging table (stg_*)
--         is then created from it so it can be cleaned in 06_clean.sql.
-- Every staging column is VARCHAR2 (text), so no row is rejected on load.
-- Safe to re-run: the staging objects are dropped first.

-- 1. Folder Oracle reads the files from.
CREATE OR REPLACE DIRECTORY pitchguard_stage AS 'C:\pitchguard_stage';
GRANT READ, WRITE ON DIRECTORY pitchguard_stage TO cedrick_admin;

-- 2. Clean up an earlier run.
BEGIN
  FOR t IN (SELECT column_value AS tname FROM TABLE(sys.odcivarchar2list(
              'STG_SESSION','STG_WELLNESS','STG_INJURY',
              'EXT_SESSION','EXT_WELLNESS','EXT_INJURY'))) LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP TABLE ' || t.tname || ' PURGE';
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE <> -942 THEN RAISE; END IF;   -- ORA-00942 = table did not exist
    END;
  END LOOP;
END;
/

-- 3. External tables (read the CSV files directly).
CREATE TABLE ext_session (
  player_code VARCHAR2(100), session_date VARCHAR2(30), rpe VARCHAR2(30),
  duration_min VARCHAR2(30), srpe VARCHAR2(30)
) ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY pitchguard_stage
  ACCESS PARAMETERS (RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' MISSING FIELD VALUES ARE NULL)
  LOCATION ('stg_session.csv')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_wellness (
  report_date VARCHAR2(30), player_code VARCHAR2(100), fatigue VARCHAR2(30), mood VARCHAR2(30),
  readiness VARCHAR2(30), sleep_duration_h VARCHAR2(30), sleep_quality VARCHAR2(30),
  soreness VARCHAR2(30), stress VARCHAR2(30)
) ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY pitchguard_stage
  ACCESS PARAMETERS (RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' MISSING FIELD VALUES ARE NULL)
  LOCATION ('stg_wellness.csv')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_injury (
  player_code VARCHAR2(100), report_date VARCHAR2(30), body_location VARCHAR2(60), severity VARCHAR2(30)
) ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY pitchguard_stage
  ACCESS PARAMETERS (RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' MISSING FIELD VALUES ARE NULL)
  LOCATION ('stg_injury.csv')
) REJECT LIMIT UNLIMITED;

-- 4. Staging tables (real tables in the data tablespace, still all text).
CREATE TABLE stg_session  TABLESPACE pitchguard_data AS SELECT * FROM ext_session;
CREATE TABLE stg_wellness TABLESPACE pitchguard_data AS SELECT * FROM ext_wellness;
CREATE TABLE stg_injury   TABLESPACE pitchguard_data AS SELECT * FROM ext_injury;

-- 5. Evidence: rows loaded per staging table (expected 16265, 17008, 306).
SELECT 'STG_SESSION' AS staging_table, COUNT(*) AS rows_loaded,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at FROM stg_session
UNION ALL SELECT 'STG_WELLNESS', COUNT(*), TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') FROM stg_wellness
UNION ALL SELECT 'STG_INJURY',   COUNT(*), TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') FROM stg_injury;

-- 6. Evidence: a few raw rows, still text (dates dd.mm.yyyy, player code with team prefix).
SELECT * FROM stg_session  FETCH FIRST 5 ROWS ONLY;
SELECT * FROM stg_wellness FETCH FIRST 5 ROWS ONLY;
SELECT * FROM stg_injury   FETCH FIRST 5 ROWS ONLY;
