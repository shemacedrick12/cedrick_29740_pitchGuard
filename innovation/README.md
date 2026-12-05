# PitchGuard Innovation: live risk dashboard (Python, Streamlit, Oracle)

**Student:** SHEMA Mfizi Cedrick, ID 29740, Group C · **Course:** INSY 8311 Database Development with PL/SQL (AUCA) · **Instructor:** Eric Maniraguha
**PDB:** `c_29740_cedrick_pitchguard_db` · **Tool:** Python 3.13, Streamlit 1.68, python-oracledb 26.2, pandas, Plotly

## What it does

A web dashboard connected live to the Oracle database. A coach can:

| Tab | What the user sees or does | Where the data or rule comes from |
|---|---|---|
| Overview | KPIs, every player ranked by acute:chronic load ratio with RED / AMBER / GREEN status, squad chart, weekly load per team, injuries by body location | `fn_acwr`, `fn_risk_status`, views `vw_weekly_load`, `vw_injury_history`, `vw_open_alerts` |
| Player detail | One player's weekly load, ratio against the 1.3 and 1.5 lines, injury dates | `vw_weekly_load`, `fn_acwr`, `injury_report` |
| Actions | Record a session, register an injury, run the daily screening, record a coach decision | **Procedures** `sp_add_session`, `sp_register_injury`, `pg_risk_pkg.sp_run_daily_screening`, `sp_record_coach_decision` |
| Security and audit | Logged / allowed / denied attempts, denied attempts per user per day, latest audit lines, a SQL-injection test box | view `vw_audit_dashboard`, procedure `sp_search_players` |

The sidebar always shows the PDB name, the database user and the rule status of today (OPEN, WEEKDAY or HOLIDAY).

## Why this tool (change from the Phase 0 plan)

Phase 0 planned Power BI with Oracle APEX as a fallback. I used Python and Streamlit instead because:
- the exam asks that business rules stay in PL/SQL and that the tool can call procedures; Power BI only reads data, so it could not show the weekday trigger denying an insert from the tool;
- `python-oracledb` connects directly to the PDB without installing an Oracle client, which made the demo reliable on my laptop.

## How it stays safe (cannot bypass the PL/SQL rules)

- The app connects as **`coach_user`**, which has only `SELECT` on tables and views and `EXECUTE` on the procedures, package and two read-only functions. It has **no INSERT, UPDATE or DELETE on any table**, so every change must go through a procedure, and so through the Phase VI triggers.
- The app contains **no business rule**. It does not check the day, the ratio limits or the data ranges; the database does.
- The password is typed in the sidebar (or read from the `PG_PASSWORD` environment variable). It is not in any file in this repository.
- The only dynamic SQL is inside `sp_search_players` (bind variable, white list for the sort column, `DBMS_ASSERT`). The app passes the text as a parameter only.
- The audit log is exposed only through the read-only view `vw_audit_dashboard`.
- A user with no privileges (`intruder_user`) can log in but the app stops at once (ORA-00904): see screenshot 127.
- The app sets `CURRENT_SCHEMA` to the owner only so that names such as `player` resolve; this does not give any privilege.

## How to connect and run

1. Run the database scripts of Phases III to VI in the order given in the main README (the dashboard needs the tables, data, procedures, triggers and users).
2. As `CEDRICK_ADMIN`, run `plsql/security/25_dashboard_access.sql` (read-only audit view and EXECUTE on the risk functions).
3. Install Python 3.13 (tick "Add python.exe to PATH") and the packages:

   ```
   pip install -r requirements.txt
   ```

4. Start the dashboard from this folder:

   ```
   streamlit run app.py
   ```

5. In the sidebar keep host `localhost`, port `1521`, service `c_29740_cedrick_pitchguard_db`, user `coach_user`, and type the password you gave `coach_user` when you ran `22_security_setup.sql` (`<your_password>`).

To rehearse again from a clean start, run `reset_demo.sql` as `CEDRICK_ADMIN`: it removes the alerts created by the demo and restores the real date.

## Live demonstration order (about 4 minutes)

1. **Overview**: the data is live from the PDB named in the header; point at a RED player.
2. **Actions, allowed day** (a Saturday, or `EXEC sp_set_test_date(DATE '2026-12-05'); COMMIT;`): run the daily screening, then record a coach decision on an alert.
3. **Weekday denial**: `EXEC sp_set_test_date(DATE '2026-12-07'); COMMIT;`, press Refresh (tile turns WEEKDAY), press *Save session*: ORA-20020 with the clear message.
4. **Audit**: open *Security and audit*: the DENIED line is there with user, time, table and operation.
5. **Injection**: search `' OR 1=1 --` (0 rows) and sort by `PLAYER_CODE; DROP TABLE player` (ORA-20013).
6. **Access control**: change the user to `intruder_user`: blocked.
7. Reset the date: `EXEC sp_set_test_date(NULL); COMMIT;`.

## Screenshots (`screenshots/`)

| File | What it shows |
|---|---|
| 114_dashboard_overview.png | Overview with the KPIs, the risk table and the risk date 2021-10-01 |
| 115_dashboard_player_detail.png | Player detail: weekly load and ratio against the amber and red lines |
| 116_dashboard_screening.png | Daily screening called from the dashboard |
| 117_dashboard_coach_decision.png | Coach decision saved (alert now ACKNOWLEDGED) |
| 118_admin_test_date_weekday.png | Admin sets the test date to a Monday (WEEKDAY) |
| 119_dashboard_weekday_status.png | The dashboard shows the rule status WEEKDAY |
| 120_dashboard_denied_session.png | Session denied by the trigger (ORA-20020) |
| 121_dashboard_denied_injury.png | Injury denied by the trigger (ORA-20020) |
| 122_dashboard_audit_denied.png | The denied attempts in the audit log |
| 123_admin_test_date_reset.png | Real date restored (OPEN) |
| 124_dashboard_injection_literal.png | `' OR 1=1 --` returns 0 rows |
| 125_dashboard_injection_refused.png | Sort column attack refused (ORA-20013) |
| 126_dashboard_search_normal.png | A normal search still works (50 players) |
| 127_dashboard_intruder_blocked.png | A user without privileges is blocked |
| 128_dashboard_overview_alerts.png | Overview with open alerts after the screening |

## Honest notes and limits

- The dataset covers 2020 and 2021, so the dashboard lets the user choose the risk date; the default is 2021-10-01, a mid-season date where most players have enough history. On 31 December 2021 (off season) many players show UNKNOWN because there is too little recent load.
- The audit view shows every database user, so in a real club it should be limited to a manager role; here `coach_user` has it for the demonstration.
- The full Oracle error text (with the PL/SQL call chain) is shown on screen. It is useful for the defence; a production app would show only the first line to the user.
- The `TEST_DATE` setting lets me demonstrate weekday and holiday denial on any day. In production it would be removed or limited to a security role.
