-- =====================================================================
-- Script   : 19_trg_session_load_compound.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : The ONE compound trigger, on session_load (the biggest table, loaded in
--            bulk). Checks the rule once per statement, counts the rows, and logs
--            ONE ALLOWED line with the number of rows after the statement succeeds.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- Run order: 4 of 4 in Phase VI step 2 (needs 17)
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_session_load_rule
  FOR INSERT OR UPDATE OR DELETE ON session_load
  COMPOUND TRIGGER

  -- Variables shared by all timing points of ONE statement.
  v_action audit_log.action%TYPE;
  v_rows   PLS_INTEGER := 0;

  BEFORE STATEMENT IS
  BEGIN
    v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_rows   := 0;
    sp_check_day('SESSION_LOAD', v_action);      -- denies and logs on weekday/holiday
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    v_rows := v_rows + 1;                        -- only counting: no query, no log, no mutating-table problem
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    -- Reached only when the statement worked, so the line tells the whole story.
    sp_log_attempt('SESSION_LOAD', v_action, 'ALLOWED',
                   'Passed the rule; ' || v_rows || ' row(s) processed');
  END AFTER STATEMENT;

END trg_session_load_rule;
/

-- Evidence: all rule triggers, their type and status ----------------------
SELECT trigger_name, table_name, trigger_type, triggering_event, status,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_triggers
 WHERE trigger_name LIKE 'TRG\_%\_RULE' ESCAPE '\'
 ORDER BY table_name;

-- Compile check: any errors?
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;
