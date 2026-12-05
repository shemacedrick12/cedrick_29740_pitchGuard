# =====================================================================
# Script   : app.py  (PitchGuard live dashboard)
# Student  : SHEMA Mfizi Cedrick   (ID 29740)
# Group    : C
# Project  : PitchGuard - Football Player Training-Load and Injury
#            Monitoring System
# Course   : INSY 8311 Database Development with PL/SQL (AUCA)
# Purpose  : Phase VII innovation. A Streamlit dashboard connected live to the
#            Oracle PDB c_29740_cedrick_pitchguard_db. It READS data and CALLS the
#            Phase V procedures; it never writes to a table itself, so the Phase VI
#            weekday/holiday triggers and the audit log still apply to every action.
# Run as   : COACH_USER (read + EXECUTE only). Password is typed in the sidebar or
#            set in the PG_PASSWORD environment variable. Never stored in this file.
# Run with : streamlit run app.py
# =====================================================================
import os
import datetime as dt

import oracledb
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
import streamlit as st

PDB_NAME = "c_29740_cedrick_pitchguard_db"
STATUS_COLORS = {"RED": "#d62728", "AMBER": "#ff9f1c", "GREEN": "#2ca02c", "UNKNOWN": "#9aa0a6"}

st.set_page_config(page_title="PitchGuard", page_icon="⚽", layout="wide")
st.markdown(
    """
    <style>
      .block-container {padding-top: 1.4rem;}
      div[data-testid="stMetric"] {background:#f4f6f8; border-radius:10px; padding:10px 14px;}
      @media (prefers-color-scheme: dark) {div[data-testid="stMetric"] {background:#1f2630;}}
    </style>
    """,
    unsafe_allow_html=True,
)

# ---------------------------------------------------------------- connection
with st.sidebar:
    st.title("⚽ PitchGuard")
    st.caption("Football training-load and injury monitoring")
    st.subheader("Database connection")
    host = st.text_input("Host", os.getenv("PG_HOST", "localhost"))
    port = st.text_input("Port", os.getenv("PG_PORT", "1521"))
    service = st.text_input("Service (PDB)", os.getenv("PG_SERVICE", PDB_NAME))
    user = st.text_input("User", os.getenv("PG_USER", "coach_user"))
    password = st.text_input("Password", os.getenv("PG_PASSWORD", ""), type="password")


@st.cache_resource(show_spinner=False)
def get_pool(host, port, service, user, password):
    def init_session(conn, requested_tag):
        # Names are looked up in the owner's schema. This changes only name lookup:
        # the user keeps exactly the privileges the roles give him.
        conn.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = CEDRICK_ADMIN")

    return oracledb.create_pool(
        user=user, password=password, dsn=f"{host}:{port}/{service}", min=1, max=4, increment=1,
        session_callback=init_session,
    )


def query(sql, params=None):
    with POOL.acquire() as conn:
        cur = conn.cursor()
        cur.execute(sql, params or {})
        cols = [c[0].lower() for c in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


def call(fn):
    """Runs fn(cursor) in one transaction. Commit on success, rollback on a database error."""
    with POOL.acquire() as conn:
        cur = conn.cursor()
        try:
            result = fn(cur)
            conn.commit()
            return True, result
        except oracledb.DatabaseError as exc:
            conn.rollback()
            return False, str(exc.args[0].message if exc.args and hasattr(exc.args[0], "message") else exc)


if not password:
    st.info("Type the database password in the sidebar to connect (it is never saved in the code).")
    st.stop()
try:
    POOL = get_pool(host, port, service, user, password)
    ident = query(
        "SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, SYS_CONTEXT('USERENV','SESSION_USER') AS usr, "
        "fn_current_date() AS today, fn_day_status(NULL) AS day_status FROM dual"
    ).iloc[0]
except Exception as exc:  # connection or privilege problem
    st.error(f"Could not connect: {exc}")
    st.stop()

with st.sidebar:
    st.success(f"Connected to {ident['pdb']}\n\nas {ident['usr']}")
    st.metric("Rule check for today", ident["day_status"], help="WEEKDAY or HOLIDAY: changes are denied. OPEN: allowed.")
    if st.button("Refresh data"):
        st.cache_data.clear()

latest = query("SELECT MAX(session_date) AS d FROM session_load").iloc[0]["d"].date()
first = query("SELECT MIN(session_date) AS d FROM session_load").iloc[0]["d"].date()
with st.sidebar:
    st.subheader("Risk as-of date")
    as_of = st.date_input("Data covers 2020-2021", max(first, min(dt.date(2021, 10, 1), latest)), min_value=first, max_value=latest)

st.title("PitchGuard: player load and injury risk")
st.caption(f"Live from {ident['pdb']} · connected as {ident['usr']} · risk as of {as_of}")


@st.cache_data(ttl=300, show_spinner=False)
def risk_table(as_of_date, _key):
    return query(
        """SELECT x.player_code, x.team_name, x.ratio, fn_risk_status(x.ratio) AS status
             FROM (SELECT p.player_id, p.player_code, t.team_name, fn_acwr(p.player_id, :d) AS ratio
                     FROM player p JOIN team t ON t.team_id = p.team_id) x
            ORDER BY x.ratio DESC NULLS LAST""",
        {"d": dt.datetime.combine(as_of_date, dt.time())},
    )


tab_over, tab_player, tab_act, tab_sec = st.tabs(
    ["Overview", "Player detail", "Actions (call PL/SQL)", "Security and audit"]
)

# ------------------------------------------------------------------ overview
with tab_over:
    risk = risk_table(as_of, (host, service, user))
    counts = query(
        """SELECT (SELECT COUNT(*) FROM player) AS players,
                  (SELECT COUNT(*) FROM session_load) AS sessions,
                  (SELECT COUNT(*) FROM injury_report) AS injuries,
                  (SELECT COUNT(*) FROM vw_open_alerts) AS open_alerts FROM dual"""
    ).iloc[0]
    k = st.columns(6)
    k[0].metric("Players", int(counts["players"]))
    k[1].metric("Sessions", f"{int(counts['sessions']) / 1000:.1f}k")
    k[2].metric("Injury reports", int(counts["injuries"]))
    k[3].metric("Open alerts", int(counts["open_alerts"]))
    k[4].metric("RED players", int((risk["status"] == "RED").sum()))
    k[5].metric("AMBER players", int((risk["status"] == "AMBER").sum()))

    left, right = st.columns([3, 2])
    with left:
        st.subheader("Players ranked by acute:chronic load ratio")
        show = risk.copy()
        show["player"] = show["player_code"].str.slice(0, 14)   # short label; full code is in the database
        show["ratio"] = show["ratio"].astype(float).round(2)
        show = show[["player", "team_name", "ratio", "status"]]
        st.dataframe(
            show.style.map(lambda s: f"background-color:{STATUS_COLORS.get(s, '')}; color:white", subset=["status"]),
            width="stretch", height=420, hide_index=True,
            column_config={"ratio": st.column_config.NumberColumn("ratio", format="%.2f")},
        )
    with right:
        st.subheader("Risk status of the squad")
        dist = risk["status"].value_counts().reset_index()
        dist.columns = ["status", "players"]
        fig = px.bar(dist, x="status", y="players", color="status", color_discrete_map=STATUS_COLORS)
        fig.update_layout(showlegend=False, height=420, margin=dict(t=10))
        st.plotly_chart(fig, width="stretch")

    c1, c2 = st.columns(2)
    with c1:
        st.subheader("Weekly training load per team")
        wk = query(
            """SELECT t.team_name, w.week_start, SUM(w.total_load) AS load
                 FROM vw_weekly_load w JOIN player p ON p.player_id = w.player_id
                 JOIN team t ON t.team_id = p.team_id
                GROUP BY t.team_name, w.week_start ORDER BY w.week_start"""
        )
        st.plotly_chart(px.line(wk, x="week_start", y="load", color="team_name").update_layout(height=340),
                        width="stretch")
    with c2:
        st.subheader("Injuries by body location and severity")
        inj = query(
            "SELECT location_code, severity, COUNT(*) AS n FROM vw_injury_history GROUP BY location_code, severity"
        )
        st.plotly_chart(
            px.bar(inj, x="location_code", y="n", color="severity",
                   color_discrete_map={"minor": "#4c78a8", "major": "#d62728"}).update_layout(height=340),
            width="stretch",
        )

# --------------------------------------------------------------- player detail
with tab_player:
    players = query("SELECT player_id, player_code FROM player ORDER BY player_code")
    pick = st.selectbox("Player", players["player_code"])
    pid = int(players.loc[players["player_code"] == pick, "player_id"].iloc[0])
    trend = query(
        """SELECT week_start + 6 AS week_end, total_load, sessions,
                  fn_acwr(:p, week_start + 6) AS ratio
             FROM vw_weekly_load WHERE player_id = :p ORDER BY week_start""",
        {"p": pid},
    )
    injuries = query("SELECT report_date FROM injury_report WHERE player_id = :p", {"p": pid})
    cc = st.columns(2)
    with cc[0]:
        st.subheader("Weekly load")
        st.plotly_chart(px.bar(trend, x="week_end", y="total_load").update_layout(height=340), width="stretch")
    with cc[1]:
        st.subheader("Acute:chronic ratio (amber 1.3, red 1.5) and injuries")
        f = go.Figure()
        f.add_scatter(x=trend["week_end"], y=trend["ratio"].astype(float), mode="lines+markers", name="ratio")
        f.add_hline(y=1.3, line_dash="dash", line_color=STATUS_COLORS["AMBER"])
        f.add_hline(y=1.5, line_dash="dash", line_color=STATUS_COLORS["RED"])
        for d in injuries["report_date"]:
            f.add_vline(x=d, line_color="#d62728", opacity=0.5)
        f.update_layout(height=340, showlegend=False)
        st.plotly_chart(f, width="stretch")
    st.caption(f"{len(injuries)} injury report(s) for {pick}, shown as red vertical lines.")

# ----------------------------------------------------------------- actions
with tab_act:
    st.write(
        "Every button below **calls a PL/SQL procedure**. The app has no table privileges: the "
        "procedures and the Phase VI triggers decide. On a weekday or holiday the trigger denies the change, "
        "and the attempt is written to the audit log."
    )
    a1, a2 = st.columns(2)
    with a1:
        st.subheader("Record a training session")
        code = st.selectbox("Player code", players["player_code"], key="sess_player")
        sdate = st.date_input("Session date", as_of, key="sess_date")
        rpe = st.slider("RPE (effort 1-10)", 1, 10, 6)
        dur = st.number_input("Minutes", 1, 300, 60)
        if st.button("Save session  (sp_add_session)"):
            def run(cur):
                lid, srpe, stt = cur.var(int), cur.var(int), cur.var(str)
                cur.callproc("sp_add_session", [code, dt.datetime.combine(sdate, dt.time()), rpe, dur, lid, srpe, stt])
                return lid.getvalue(), srpe.getvalue(), stt.getvalue()
            ok, res = call(run)
            if ok:
                st.success(f"Status {res[2]} · load id {res[0]} · session load {res[1]}")
            else:
                st.error(f"Denied by the database:\n\n{res}")
    with a2:
        st.subheader("Register an injury")
        icode = st.selectbox("Player code", players["player_code"], key="inj_player")
        idate = st.date_input("Injury date", as_of, key="inj_date")
        locs = query("SELECT location_code FROM body_location ORDER BY location_code")["location_code"]
        loc = st.selectbox("Body location", locs)
        sev = st.radio("Severity", ["minor", "major"], horizontal=True)
        if st.button("Save injury  (sp_register_injury)"):
            def run(cur):
                iid = cur.var(int)
                cur.callproc("sp_register_injury", [icode, dt.datetime.combine(idate, dt.time()), loc, sev, None, None, iid])
                return iid.getvalue()
            ok, res = call(run)
            if ok:
                st.success(f"Injury saved, id {res}")
            else:
                st.error(f"Denied by the database:\n\n{res}")

    st.divider()
    b1, b2 = st.columns(2)
    with b1:
        st.subheader("Run the daily screening")
        st.caption("pg_risk_pkg.sp_run_daily_screening screens every player and saves an alert for AMBER and RED.")
        if st.button("Run screening for the as-of date"):
            def run(cur):
                n, m = cur.var(int), cur.var(int)
                cur.callproc("pg_risk_pkg.sp_run_daily_screening", [dt.datetime.combine(as_of, dt.time()), n, m])
                return n.getvalue(), m.getvalue()
            ok, res = call(run)
            if ok:
                st.success(f"{res[0]} players screened, {res[1]} alerts raised")
            else:
                st.error(f"Denied by the database:\n\n{res}")
    with b2:
        st.subheader("Record a coach decision on an open alert")
        alerts = query(
            """SELECT a.alert_id, p.player_code, a.risk_status, a.load_ratio, a.alert_date
                 FROM vw_open_alerts a JOIN player p ON p.player_id = a.player_id
                ORDER BY a.alert_date DESC, a.alert_id DESC FETCH FIRST 50 ROWS ONLY"""
        )
        if alerts.empty:
            st.write("No open alerts.")
        else:
            labels = alerts.apply(lambda r: f"#{r.alert_id} · {r.player_code} · {r.risk_status} · {r.load_ratio}", axis=1)
            chosen = st.selectbox("Open alert", labels)
            aid = int(alerts.iloc[list(labels).index(chosen)]["alert_id"])
            decision = st.selectbox("Decision", ["REST", "REDUCE_LOAD", "MONITOR"])
            if st.button("Save decision  (sp_record_coach_decision)"):
                def run(cur):
                    stt = cur.var(str)
                    stt.setvalue(0, "ACKNOWLEDGED")
                    cur.callproc("sp_record_coach_decision", [aid, decision, stt])
                    return stt.getvalue()
                ok, res = call(run)
                if ok:
                    st.success(f"Alert now {res}")
                else:
                    st.error(f"Denied by the database:\n\n{res}")

# ---------------------------------------------------------------- security
with tab_sec:
    audit = query(
        "SELECT audit_id, action_time, db_user, action, table_name, outcome, details FROM vw_audit_dashboard"
    )
    s = st.columns(3)
    s[0].metric("Logged attempts", len(audit))
    s[1].metric("ALLOWED", int((audit["outcome"] == "ALLOWED").sum()))
    s[2].metric("DENIED", int((audit["outcome"] == "DENIED").sum()))
    cols = st.columns(2)
    with cols[0]:
        st.subheader("Denied attempts per user per day")
        den = audit[audit["outcome"] == "DENIED"].copy()
        if den.empty:
            st.write("No denied attempts yet.")
        else:
            den["day"] = pd.to_datetime(den["action_time"]).dt.date
            g = den.groupby(["day", "db_user"]).size().reset_index(name="denied")
            st.plotly_chart(px.bar(g, x="day", y="denied", color="db_user").update_layout(height=320),
                            width="stretch")
    with cols[1]:
        st.subheader("Audit log by table and outcome")
        if not audit.empty:
            g2 = audit.groupby(["table_name", "outcome"]).size().reset_index(name="n")
            st.plotly_chart(px.bar(g2, x="table_name", y="n", color="outcome",
                                   color_discrete_map={"ALLOWED": "#2ca02c", "DENIED": "#d62728"}).update_layout(height=320),
                            width="stretch")
    st.subheader("Latest audit lines")
    st.dataframe(audit.sort_values("audit_id", ascending=False).head(50), width="stretch", hide_index=True)

    st.divider()
    st.subheader("SQL-injection test: player search")
    st.caption("Calls sp_search_players. The text is a bind variable and the sort column is a white list, "
               "so an attack is treated as plain text or refused.")
    q1, q2 = st.columns([3, 1])
    text = q1.text_input("Player code starts with", "' OR 1=1 --")
    sort = q2.text_input("Sort by", "PLAYER_CODE")
    if st.button("Search  (sp_search_players)"):
        def run(cur):
            rc = cur.var(oracledb.DB_TYPE_CURSOR)
            cur.callproc("sp_search_players", [text, sort, rc])
            return pd.DataFrame(rc.getvalue().fetchall(), columns=["player_id", "player_code", "team_id"])
        ok, res = call(run)
        if ok:
            st.write(f"{len(res)} row(s) returned: the attack text was searched as a literal prefix.")
            st.dataframe(res, hide_index=True)
        else:
            st.error(f"Refused by the database:\n\n{res}")
    st.caption("Try Sort by: PLAYER_CODE; DROP TABLE player  (refused with ORA-20013).")
