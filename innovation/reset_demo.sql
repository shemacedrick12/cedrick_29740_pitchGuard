-- =====================================================================
-- Script   : reset_demo.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Phase VII. Puts the demonstration back to a clean start: removes the
--            alerts created by the dashboard demo and restores the real date.
--            The audit log is NOT touched (it is evidence).
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run when : before rehearsing or presenting the dashboard demo.
-- =====================================================================

-- The delete is itself a data change, so the Phase VI rule applies to it too.
-- Pretend it is a Saturday (open day) for the length of this script.
EXEC sp_set_test_date(DATE '2026-12-05');
COMMIT;

DELETE FROM risk_alert;
COMMIT;

-- Back to the real date.
EXEC sp_set_test_date(NULL);
COMMIT;

-- Evidence: no alerts, real date again
SELECT (SELECT COUNT(*) FROM risk_alert) AS alerts_left,
       fn_current_date                   AS effective_today,
       fn_day_status                     AS status,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM dual;
