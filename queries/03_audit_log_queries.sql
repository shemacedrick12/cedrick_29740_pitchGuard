-- =====================================================================
-- Script   : 03_audit_log_queries.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Phase VI audit-log queries: who tried what, when, and what happened.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================

-- 1. Every attempt, newest first (user, time, table, operation, result)
SELECT audit_id, db_user, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time,
       table_name, action, outcome, details
  FROM audit_log ORDER BY audit_id DESC;

-- 2. How many attempts each user made, allowed against denied
SELECT db_user, outcome, COUNT(*) AS attempts
  FROM audit_log GROUP BY db_user, outcome ORDER BY db_user, outcome;

-- 3. Denied attempts per table and operation
SELECT table_name, action, COUNT(*) AS denied
  FROM audit_log WHERE outcome = 'DENIED'
 GROUP BY table_name, action ORDER BY denied DESC, table_name, action;

-- 4. Denied attempts of the coach (shows the rule reaching a non-owner user)
SELECT audit_id, db_user, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time,
       table_name, action, SUBSTR(details, 1, 120) AS details
  FROM audit_log WHERE db_user = 'COACH_USER' ORDER BY audit_id;

-- 5. Activity per day
SELECT TRUNC(action_time) AS day, COUNT(*) AS attempts,
       SUM(CASE WHEN outcome = 'DENIED' THEN 1 ELSE 0 END) AS denied
  FROM audit_log GROUP BY TRUNC(action_time) ORDER BY day;
