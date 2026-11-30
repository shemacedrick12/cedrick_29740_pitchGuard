-- =====================================================================
-- Script   : 00_compile_check.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Prove that every PL/SQL object compiled without errors.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================

-- 1. Every PL/SQL object must be VALID --------------------------------
SELECT object_type, object_name, status,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;

-- 2. Count per type and how many are valid -----------------------------
SELECT object_type, COUNT(*) AS objects,
       SUM(CASE WHEN status = 'VALID' THEN 1 ELSE 0 END) AS valid
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 GROUP BY object_type ORDER BY object_type;

-- 3. The compiler error list must be empty (no rows) --------------------
SELECT name, type, line, position, text FROM user_errors ORDER BY name, sequence;
