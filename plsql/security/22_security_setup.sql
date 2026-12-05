-- =====================================================================
-- Script   : 22_security_setup.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Access control. Two roles and three users with the least rights they need:
--            coach reads everything and changes data ONLY through the procedures;
--            analyst only reads; intruder has no rights at all (only may log in).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 2 of 3 in Phase VI step 4 (needs Phase V and 21)
-- =====================================================================

-- Who can do what
--   CEDRICK_ADMIN  : owner (DBA). Only user that can read audit_log, change the
--                    holidays and the TEST_DATE setting, or create objects.
--   COACH_USER     : role PG_COACH_ROLE. SELECT on the data and views, EXECUTE on the
--                    procedures and the package. NO INSERT/UPDATE/DELETE on any table,
--                    so every change goes through a procedure, and so through the
--                    weekday/holiday triggers (the procedures run with the owner's rights).
--   ANALYST_USER   : role PG_ANALYST_ROLE. SELECT only (tables and views) and the
--                    search procedure.
--   INTRUDER_USER  : may only log in. Used to prove that a user without privileges is blocked.
-- Passwords: the script asks for them (substitution variables &&coach_password,
-- &&analyst_password, &&intruder_password). No password is stored in the repository.

-- Clean start (the script can be run again) ------------------------------
BEGIN
  FOR u IN (SELECT username FROM dba_users
             WHERE username IN ('COACH_USER','ANALYST_USER','INTRUDER_USER')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles WHERE role IN ('PG_COACH_ROLE','PG_ANALYST_ROLE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
END;
/

CREATE ROLE pg_coach_role;
CREATE ROLE pg_analyst_role;

-- Read rights ------------------------------------------------------------
GRANT SELECT ON team            TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON player          TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON body_location   TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON session_load    TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON wellness_report TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON injury_report   TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON injury_location TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON risk_alert      TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON vw_session_report TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON vw_weekly_load    TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON vw_injury_history TO pg_coach_role, pg_analyst_role;
GRANT SELECT ON vw_open_alerts    TO pg_coach_role, pg_analyst_role;

-- Write rights: only by running the procedures (coach) ---------------------
GRANT EXECUTE ON sp_add_session            TO pg_coach_role;
GRANT EXECUTE ON sp_evaluate_player_risk   TO pg_coach_role;
GRANT EXECUTE ON sp_record_coach_decision  TO pg_coach_role;
GRANT EXECUTE ON sp_register_injury        TO pg_coach_role;
GRANT EXECUTE ON pg_risk_pkg               TO pg_coach_role;
GRANT EXECUTE ON fn_day_status             TO pg_coach_role;
GRANT EXECUTE ON sp_search_players         TO pg_coach_role, pg_analyst_role;

-- Users -------------------------------------------------------------------
CREATE USER coach_user    IDENTIFIED BY "&&coach_password";
CREATE USER analyst_user  IDENTIFIED BY "&&analyst_password";
CREATE USER intruder_user IDENTIFIED BY "&&intruder_password";
GRANT CREATE SESSION TO coach_user, analyst_user, intruder_user;
GRANT pg_coach_role   TO coach_user;
GRANT pg_analyst_role TO analyst_user;
-- intruder_user: no role, no other privilege.

-- Evidence 1: the users ----------------------------------------------------
SELECT username, account_status, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM dba_users
 WHERE username IN ('COACH_USER','ANALYST_USER','INTRUDER_USER') ORDER BY username;

-- Evidence 2: roles and system privileges of each user ---------------------
SELECT grantee, 'ROLE' AS kind, granted_role AS granted
  FROM dba_role_privs WHERE grantee IN ('COACH_USER','ANALYST_USER','INTRUDER_USER')
UNION ALL
SELECT grantee, 'SYSTEM PRIVILEGE', privilege
  FROM dba_sys_privs WHERE grantee IN ('COACH_USER','ANALYST_USER','INTRUDER_USER')
 ORDER BY 1, 2;

-- Evidence 3: what each role may do on the owner's objects -----------------
SELECT grantee, privilege, table_name
  FROM dba_tab_privs
 WHERE owner = 'CEDRICK_ADMIN' AND grantee IN ('PG_COACH_ROLE','PG_ANALYST_ROLE')
 ORDER BY grantee, privilege, table_name;
