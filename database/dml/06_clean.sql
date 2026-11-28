-- =====================================================================
-- Script   : 06_clean.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Clean the staging tables. Every step writes the number of
--            rows it changed or found into STAGING_CLEAN_LOG.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- Note : sleep_duration values are averages with up to 15 decimals (e.g. 8.333333333333334),
--        so its number format allows 20 decimals; step 12 then rounds to 2.
-- Rules: nothing is invented. A step that finds 0 rows is logged as 0.
--        Exact duplicate injury rows are removed. Identical sessions are
--        only COUNTED (two training sessions on one day can be legitimate).

-- 1. Log table ---------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP TABLE staging_clean_log PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF; END;
/
CREATE TABLE staging_clean_log (
  step_no      NUMBER(3),
  step         VARCHAR2(80),
  table_name   VARCHAR2(30),
  rows_changed NUMBER,
  logged_at    TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pitchguard_data;

-- 2. Typed columns (the raw text columns are kept untouched beside them) -
-- Re-runnable: ignore "column already exists" (ORA-01430).
BEGIN
  FOR s IN (SELECT column_value AS stmt FROM TABLE(sys.odcivarchar2list(
    'ALTER TABLE stg_session  ADD (session_dt DATE, rpe_n NUMBER, duration_n NUMBER, srpe_n NUMBER)',
    'ALTER TABLE stg_wellness ADD (report_dt DATE, fatigue_n NUMBER, mood_n NUMBER, readiness_n NUMBER, sleep_duration_n NUMBER, sleep_quality_n NUMBER, soreness_n NUMBER, stress_n NUMBER)',
    'ALTER TABLE stg_injury   ADD (report_dt DATE)'))) LOOP
    BEGIN EXECUTE IMMEDIATE s.stmt;
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -1430 THEN RAISE; END IF; END;
  END LOOP;
END;
/

-- 3. Cleaning steps ---------------------------------------------------
DECLARE
  v_n    NUMBER;
  v_step NUMBER := 0;
  PROCEDURE lg(p_step VARCHAR2, p_table VARCHAR2, p_rows NUMBER) IS
  BEGIN
    v_step := v_step + 1;
    INSERT INTO staging_clean_log (step_no, step, table_name, rows_changed)
    VALUES (v_step, p_step, p_table, p_rows);
  END;
BEGIN
  -- A. Trim leading/trailing spaces in every text column
  UPDATE stg_session SET player_code = TRIM(player_code), session_date = TRIM(session_date),
         rpe = TRIM(rpe), duration_min = TRIM(duration_min), srpe = TRIM(srpe)
   WHERE player_code <> TRIM(player_code) OR session_date <> TRIM(session_date)
      OR rpe <> TRIM(rpe) OR duration_min <> TRIM(duration_min) OR srpe <> TRIM(srpe);
  lg('Trim spaces', 'STG_SESSION', SQL%ROWCOUNT);

  UPDATE stg_wellness SET report_date = TRIM(report_date), player_code = TRIM(player_code),
         fatigue = TRIM(fatigue), mood = TRIM(mood), readiness = TRIM(readiness),
         sleep_duration_h = TRIM(sleep_duration_h), sleep_quality = TRIM(sleep_quality),
         soreness = TRIM(soreness), stress = TRIM(stress)
   WHERE report_date <> TRIM(report_date) OR player_code <> TRIM(player_code)
      OR fatigue <> TRIM(fatigue) OR mood <> TRIM(mood) OR readiness <> TRIM(readiness)
      OR sleep_duration_h <> TRIM(sleep_duration_h) OR sleep_quality <> TRIM(sleep_quality)
      OR soreness <> TRIM(soreness) OR stress <> TRIM(stress);
  lg('Trim spaces', 'STG_WELLNESS', SQL%ROWCOUNT);

  UPDATE stg_injury SET player_code = TRIM(player_code), report_date = TRIM(report_date),
         body_location = TRIM(body_location), severity = TRIM(severity)
   WHERE player_code <> TRIM(player_code) OR report_date <> TRIM(report_date)
      OR body_location <> TRIM(body_location) OR severity <> TRIM(severity);
  lg('Trim spaces', 'STG_INJURY', SQL%ROWCOUNT);

  -- B. Standard spelling: lower case, spaces -> underscore
  UPDATE stg_injury
     SET severity = LOWER(severity),
         body_location = REPLACE(LOWER(body_location), ' ', '_')
   WHERE severity <> LOWER(severity)
      OR body_location <> REPLACE(LOWER(body_location), ' ', '_');
  lg('Standardise severity / body_location spelling', 'STG_INJURY', SQL%ROWCOUNT);

  -- C. Convert text to DATE / NUMBER (a bad value becomes NULL and is counted)
  UPDATE stg_session SET
    session_dt  = TO_DATE(session_date DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY'),
    rpe_n       = TO_NUMBER(rpe DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    duration_n  = TO_NUMBER(duration_min DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    srpe_n      = TO_NUMBER(srpe DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,''');
  lg('Convert text to DATE/NUMBER (rows processed)', 'STG_SESSION', SQL%ROWCOUNT);
  SELECT COUNT(*) INTO v_n FROM stg_session
   WHERE (session_date IS NOT NULL AND session_dt IS NULL)
      OR (rpe IS NOT NULL AND rpe_n IS NULL)
      OR (duration_min IS NOT NULL AND duration_n IS NULL)
      OR (srpe IS NOT NULL AND srpe_n IS NULL);
  lg('Conversion failures (expected 0)', 'STG_SESSION', v_n);

  UPDATE stg_wellness SET
    report_dt         = TO_DATE(report_date DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY'),
    fatigue_n         = TO_NUMBER(fatigue DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    mood_n            = TO_NUMBER(mood DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    readiness_n       = TO_NUMBER(readiness DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    sleep_duration_n  = TO_NUMBER(sleep_duration_h DEFAULT NULL ON CONVERSION ERROR, '999999.99999999999999999999', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    sleep_quality_n   = TO_NUMBER(sleep_quality DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    soreness_n        = TO_NUMBER(soreness DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,'''),
    stress_n          = TO_NUMBER(stress DEFAULT NULL ON CONVERSION ERROR, '999999.99', 'NLS_NUMERIC_CHARACTERS=''.,''');
  lg('Convert text to DATE/NUMBER (rows processed)', 'STG_WELLNESS', SQL%ROWCOUNT);
  SELECT COUNT(*) INTO v_n FROM stg_wellness
   WHERE (report_date IS NOT NULL AND report_dt IS NULL)
      OR (fatigue IS NOT NULL AND fatigue_n IS NULL)
      OR (mood IS NOT NULL AND mood_n IS NULL)
      OR (readiness IS NOT NULL AND readiness_n IS NULL)
      OR (sleep_duration_h IS NOT NULL AND sleep_duration_n IS NULL)
      OR (sleep_quality IS NOT NULL AND sleep_quality_n IS NULL)
      OR (soreness IS NOT NULL AND soreness_n IS NULL)
      OR (stress IS NOT NULL AND stress_n IS NULL);
  lg('Conversion failures (expected 0)', 'STG_WELLNESS', v_n);

  UPDATE stg_injury SET
    report_dt = TO_DATE(report_date DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY');
  lg('Convert text to DATE (rows processed)', 'STG_INJURY', SQL%ROWCOUNT);
  SELECT COUNT(*) INTO v_n FROM stg_injury WHERE report_date IS NOT NULL AND report_dt IS NULL;
  lg('Conversion failures (expected 0)', 'STG_INJURY', v_n);

  -- D. Missing wellness answers (kept as NULL, because the column allows NULL)
  SELECT COUNT(*) INTO v_n FROM stg_wellness
   WHERE fatigue_n IS NULL OR mood_n IS NULL OR readiness_n IS NULL OR sleep_duration_n IS NULL
      OR sleep_quality_n IS NULL OR soreness_n IS NULL OR stress_n IS NULL;
  lg('Wellness rows with at least one missing answer (kept as NULL)', 'STG_WELLNESS', v_n);

  -- E. Round sleep duration to 2 decimals (column is NUMBER(4,2))
  UPDATE stg_wellness SET sleep_duration_n = ROUND(sleep_duration_n, 2)
   WHERE sleep_duration_n <> ROUND(sleep_duration_n, 2);
  lg('Round sleep_duration to 2 decimals', 'STG_WELLNESS', SQL%ROWCOUNT);

  -- F. Remove exact duplicate injury rows (keep the first one)
  DELETE FROM stg_injury
   WHERE ROWID NOT IN (SELECT MIN(ROWID) FROM stg_injury
                        GROUP BY player_code, report_dt, body_location, severity);
  lg('Delete exact duplicate rows', 'STG_INJURY', SQL%ROWCOUNT);

  -- G. Checks that only count (nothing is changed)
  SELECT COUNT(*) - COUNT(DISTINCT player_code || '|' || TO_CHAR(report_dt,'YYYYMMDD') || '|' || body_location)
    INTO v_n FROM stg_injury;
  lg('Same player/date/location with different severity (expected 0)', 'STG_INJURY', v_n);

  SELECT COUNT(*) INTO v_n FROM (SELECT 1 FROM stg_wellness
                                  GROUP BY player_code, report_dt HAVING COUNT(*) > 1);
  lg('Duplicate player+date wellness reports (expected 0)', 'STG_WELLNESS', v_n);

  SELECT COUNT(*) - COUNT(DISTINCT player_code || '|' || TO_CHAR(session_dt,'YYYYMMDD') || '|' || rpe_n || '|' || duration_n)
    INTO v_n FROM stg_session;
  lg('Identical sessions - flagged, kept (repeat sessions)', 'STG_SESSION', v_n);

  SELECT COUNT(*) INTO v_n FROM stg_session WHERE srpe_n <> rpe_n * duration_n;
  lg('Staged srpe differs from rpe x duration (expected 0)', 'STG_SESSION', v_n);

  -- H. Values outside the rules the tables will enforce (expected 0)
  SELECT COUNT(*) INTO v_n FROM stg_session
   WHERE rpe_n NOT BETWEEN 0 AND 10 OR duration_n NOT BETWEEN 0 AND 300
      OR session_dt < DATE '2020-01-01';
  lg('Session rows outside allowed ranges (expected 0)', 'STG_SESSION', v_n);

  SELECT COUNT(*) INTO v_n FROM stg_wellness
   WHERE fatigue_n NOT BETWEEN 1 AND 5 OR mood_n NOT BETWEEN 1 AND 5
      OR readiness_n NOT BETWEEN 1 AND 10 OR sleep_duration_n NOT BETWEEN 1 AND 12
      OR sleep_quality_n NOT BETWEEN 1 AND 5 OR soreness_n NOT BETWEEN 1 AND 5
      OR stress_n NOT BETWEEN 1 AND 5;
  lg('Wellness rows outside allowed ranges (expected 0)', 'STG_WELLNESS', v_n);

  SELECT COUNT(*) INTO v_n FROM stg_injury WHERE severity NOT IN ('minor','major');
  lg('Injury rows with unknown severity (expected 0)', 'STG_INJURY', v_n);

  COMMIT;
END;
/

-- 4. Evidence: the cleaning log and the rows left in each staging table --
SELECT step_no, step, table_name, rows_changed,
       TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at
  FROM staging_clean_log ORDER BY step_no;

SELECT 'STG_SESSION' AS staging_table, COUNT(*) AS rows_after_cleaning FROM stg_session
UNION ALL SELECT 'STG_WELLNESS', COUNT(*) FROM stg_wellness
UNION ALL SELECT 'STG_INJURY',   COUNT(*) FROM stg_injury;
