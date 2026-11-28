-- =====================================================================
-- Script   : 01_explain_plan_demo.sql
-- Student  : SHEMA Mfizi Cedrick   (ID 29740)
-- Group    : C
-- Project  : PitchGuard - Football Player Training-Load and Injury
--            Monitoring System
-- Course   : INSY 8311 Database Development with PL/SQL (AUCA)
-- Purpose  : Show with execution plans what an index does. The same query
--            is explained with idx_session_load_player_date INVISIBLE
--            (before) and VISIBLE (after). Nothing is dropped or created.
-- Run as   : CEDRICK_ADMIN, connected to c_29740_cedrick_pitchguard_db
-- =====================================================================
-- The query: one player's sessions in one month (what a coach opens daily).
-- Player 51 is the first player loaded; the rows of one player sit together
-- in the table, which is why the index is cheap to use here.
-- (A query over one WEEK of ALL players was tried first: Oracle correctly
--  kept a full scan, because those rows are spread over every block.)

-- 1. BEFORE: hide the index from the optimiser ---------------------------
ALTER INDEX idx_session_load_player_date INVISIBLE;
BEGIN DBMS_STATS.GATHER_TABLE_STATS(USER, 'SESSION_LOAD'); END;
/
EXPLAIN PLAN SET STATEMENT_ID = 'before' FOR
SELECT session_date, rpe, duration_min, srpe
  FROM session_load
 WHERE player_id = 51 AND session_date BETWEEN DATE '2021-09-01' AND DATE '2021-09-30';

SELECT 'BEFORE (index invisible)' AS stage, plan_table_output
  FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'before', 'BASIC +COST +ROWS'));

-- 2. AFTER: make the index visible again ----------------------------------
ALTER INDEX idx_session_load_player_date VISIBLE;
EXPLAIN PLAN SET STATEMENT_ID = 'after' FOR
SELECT session_date, rpe, duration_min, srpe
  FROM session_load
 WHERE player_id = 51 AND session_date BETWEEN DATE '2021-09-01' AND DATE '2021-09-30';

SELECT 'AFTER (index visible)' AS stage, plan_table_output
  FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'after', 'BASIC +COST +ROWS'));

-- 3. The index is back and valid -------------------------------------------
SELECT index_name, visibility, status, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
  FROM user_indexes WHERE index_name = 'IDX_SESSION_LOAD_PLAYER_DATE';

-- 4. Rows the query returns, against the whole table -----------------------
SELECT (SELECT COUNT(*) FROM session_load
         WHERE player_id = 51 AND session_date BETWEEN DATE '2021-09-01' AND DATE '2021-09-30') AS rows_returned,
       (SELECT COUNT(*) FROM session_load) AS rows_in_table
  FROM dual;
