-- =====================================================================
-- Script   : 16_sp_log_attempt.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Writes ONE line in audit_log in its own (autonomous) transaction.
--            Because it commits by itself, the line survives even when the
--            user's statement is cancelled by a ROLLBACK afterwards.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 1 of 4 in Phase VI step 2 (needs Phase IV audit_log)
-- =====================================================================

CREATE OR REPLACE PROCEDURE sp_log_attempt (
  p_table   IN audit_log.table_name%TYPE,
  p_action  IN audit_log.action%TYPE,
  p_outcome IN audit_log.outcome%TYPE,
  p_details IN audit_log.details%TYPE DEFAULT NULL
)
IS
  PRAGMA AUTONOMOUS_TRANSACTION;      -- own transaction: its COMMIT does not touch the caller's work
BEGIN
  INSERT INTO audit_log (db_user, action, table_name, outcome, details)
  VALUES (SYS_CONTEXT('USERENV', 'SESSION_USER'),   -- the real login, even when a trigger or procedure runs it
          p_action, UPPER(p_table), p_outcome, SUBSTR(p_details, 1, 200));
  COMMIT;                              -- an autonomous transaction MUST end with COMMIT or ROLLBACK
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20099, 'sp_log_attempt failed: ' || SQLERRM);
END sp_log_attempt;
/

SELECT object_name, object_type, status, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_objects WHERE object_name = 'SP_LOG_ATTEMPT';
