-- =====================================================================
-- Script   : 25_dashboard_access.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Phase VII. Lets the dashboard (Python/Streamlit) connect safely
--            as COACH_USER: read-only access to the audit log through a view,
--            and EXECUTE on the risk functions. No table privileges are added,
--            so every change still goes through a procedure and the Phase VI triggers.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: after 22_security_setup.sql
-- =====================================================================

-- Read-only view of the audit log. The table itself stays private to the owner.
CREATE OR REPLACE VIEW vw_audit_dashboard AS
SELECT audit_id, action_time, db_user, action, table_name, outcome, details
FROM   audit_log
WITH READ ONLY CONSTRAINT ro_vw_audit_dashboard;

GRANT SELECT ON vw_audit_dashboard   TO pg_coach_role;
GRANT SELECT ON vw_upcoming_holidays TO pg_coach_role;

-- Read-only calculation functions used by the risk table.
GRANT EXECUTE ON fn_acwr           TO pg_coach_role, pg_analyst_role;
GRANT EXECUTE ON fn_risk_status    TO pg_coach_role, pg_analyst_role;
GRANT EXECUTE ON fn_current_date   TO pg_coach_role, pg_analyst_role;
GRANT EXECUTE ON fn_day_status     TO pg_analyst_role;

-- Evidence: what the coach role can now use
SELECT grantee, privilege, table_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM dba_tab_privs
 WHERE owner = 'CEDRICK_ADMIN' AND grantee = 'PG_COACH_ROLE'
 ORDER BY table_name;
