# PitchGuard live demo script (INSY 8311, SHEMA Mfizi Cedrick, 29740)

Everything runs live on my own PDB `c_29740_cedrick_pitchguard_db`. No passwords are stored in the repository.

## Before the exam (10 minutes)
1. Start Oracle listener and the PDB (`ALTER PLUGGABLE DATABASE c_29740_cedrick_pitchguard_db OPEN;` if needed).
2. As CEDRICK_ADMIN on an open day run `innovation/reset_demo.sql` (clears demo alerts).
3. `cd innovation`, then `streamlit run app.py`; log in as `coach_user` in the sidebar (password typed, never saved).
4. Open SQL Developer (PITCHGUARD_ADMIN) with the PDB name visible.

## Demo order (about 8 minutes)
| Step | What I do | What I say |
|---|---|---|
| 1 | Open the GitHub repo and README | Identity, structure, how to run |
| 2 | `SELECT SYS_CONTEXT('USERENV','CON_NAME') FROM dual;` | This is my own PDB |
| 3 | `SELECT fn_acwr(<player_id>, DATE '2021-10-01') FROM dual;` then `fn_risk_status(...)` | Function result and the RED/AMBER/GREEN meaning |
| 4 | `EXEC sp_add_session(...)` on an open day, then `SELECT` from SESSION_LOAD; `ROLLBACK` or keep | Procedure writes through the rules, caller owns the commit |
| 5 | `EXEC sp_set_test_date(DATE '2026-12-07'); COMMIT;` then repeat step 4 | Trigger denies: ORA-20020 |
| 6 | `SELECT * FROM audit_log ORDER BY 1 DESC FETCH FIRST 5 ROWS ONLY;` | DENIED line survived (autonomous transaction) |
| 7 | Dashboard: Overview, Player detail, Actions, Security and audit | Dashboard shows and calls only; rules stay in PL/SQL |
| 8 | Injection box: `' OR 1=1 --`, then `DROP TABLE player` | Bind variable, white list, DBMS_ASSERT |
| 9 | Sidebar user `intruder_user` | Access control blocks it |
| 10 | `EXEC sp_set_test_date(NULL); COMMIT;` | Restore real date |
| 11 | Show `docs/pipeline/data_pipeline.png` | Eight stages, source to results |

## Question cheat sheet
- **Why a ratio of 1.5?** Common sport-science warning level; both limits live in `app_config` (RISK_RED 1.5, RISK_AMBER 1.3), windows 7 and 28 days.
- **Why does the DENIED row survive?** `sp_log_attempt` is an autonomous transaction, called before `RAISE_APPLICATION_ERROR`.
- **Why no COMMIT in procedures?** The caller owns the transaction; allows savepoints and rollback.
- **Where are business rules?** Triggers, procedures, package; the app has none.
- **Why does the dashboard use CURRENT_SCHEMA?** coach_user must resolve unqualified names; it grants no privilege.
- **What is TEST_DATE?** A setting so the weekday/holiday rule can be demonstrated on any day.
- **Data limits?** Covers 2020-2021, so the dashboard has an as-of date (default 2021-10-01).
