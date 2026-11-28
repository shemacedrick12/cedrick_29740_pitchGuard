# Data dictionary: PitchGuard (physical design, Oracle 21c)

Project: PitchGuard, by SHEMA Mfizi Cedrick (ID 29740), Group C, INSY 8311 (AUCA).
This is the Phase II logical design (Third Normal Form, see `normalization.md`) turned into real Oracle tables in Phase IV. The picture is `erd.png` (source `erd.dot`). The scripts are in `database/ddl/`.

Keys: PK primary key, FK foreign key, UQ unique, CK check rule, NN not null (every NOT NULL has its own name, `nn_<table>_<column>`). Names follow one pattern: `pk_`, `fk_`, `uq_`, `ck_`, `idx_`, `vw_`. All tables sit in tablespace PITCHGUARD_DATA and all indexes in PITCHGUARD_IDX.

## 1. Tables

| Table | Purpose | Rows loaded |
|---|---|---|
| TEAM | The two anonymous teams | 2 |
| PLAYER | One anonymised player | 50 |
| BODY_LOCATION | Allowed body locations for injuries | 11 |
| SESSION_LOAD | One training session of one player | 16,265 |
| WELLNESS_REPORT | One player's wellness answers for one day | 17,008 |
| INJURY_REPORT | One injury report of one player on one day | 156 |
| INJURY_LOCATION | Which body locations a report lists, and the severity | 299 |
| RISK_ALERT | A warning raised for a player (filled by Phase V procedures) | 0 |
| AUDIT_LOG | Record of every action and every refused action (filled by Phase VI triggers) | 0 |

## 2. Columns

### TEAM
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| team_id | NUMBER(10) | PK | identity | Surrogate key, never changes |
| team_name | VARCHAR2(30) | UQ | NN | The dataset labels teams TeamA and TeamB |

### PLAYER
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| player_id | NUMBER(10) | PK | identity | Surrogate key |
| player_code | VARCHAR2(60) | UQ | NN | Anonymised code from the dataset (about 42 characters); 60 leaves room. No real name stored |
| team_id | NUMBER(10) | FK | NN | Every player belongs to one team |

### BODY_LOCATION
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| location_id | NUMBER(10) | PK | identity | Surrogate key |
| location_code | VARCHAR2(30) | UQ | NN | Name of the body part, lower case |

### SESSION_LOAD
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| load_id | NUMBER(10) | PK | identity | A player can have identical sessions on one day, so no natural key |
| player_id | NUMBER(10) | FK | NN | Who trained |
| session_date | DATE | | NN, CK >= 2020-01-01 | Day of the session; no date before the study period |
| rpe | NUMBER(2) | | NN, CK 0 to 10 | Rating of perceived exertion; the scale ends at 10 |
| duration_min | NUMBER(3) | | NN, CK 0 to 300 | Minutes; the data has at most 190, 300 leaves a safe margin |
| srpe | NUMBER(5) | | VIRTUAL rpe x duration_min | Session load. Calculated by Oracle, so it can never disagree with its inputs (3NF) |

### WELLNESS_REPORT
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| wellness_id | NUMBER(10) | PK | identity | Surrogate key |
| player_id | NUMBER(10) | FK, UQ with report_date | NN | One report per player per day |
| report_date | DATE | UQ with player_id | NN, CK >= 2020-01-01 | Day of the report |
| fatigue, mood | NUMBER(1) | | CK 1 to 5 | 5-point scales. NULL allowed: 77 reports have a missing answer in the source and are kept, not invented |
| readiness | NUMBER(2) | | CK 1 to 10 | 10-point scale |
| sleep_duration_h | NUMBER(4,2) | | CK 1 to 12 | Hours slept; 2 decimals (5 values were averages with 15 decimals and were rounded) |
| sleep_quality, soreness, stress | NUMBER(1) | | CK 1 to 5 | 5-point scales |

### INJURY_REPORT
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| injury_id | NUMBER(10) | PK | identity | Surrogate key |
| player_id | NUMBER(10) | FK, UQ with report_date | NN | Injured player |
| report_date | DATE | UQ with player_id | NN, CK >= 2020-01-01 | One report per player per day |

### INJURY_LOCATION
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| injury_id | NUMBER(10) | PK part, FK | NN | The report |
| location_id | NUMBER(10) | PK part, FK | NN | The body part (the pair is the key: a body part is listed once per report) |
| severity | VARCHAR2(5) | | NN, CK minor or major | Only two values exist in the data; 5 characters fit both |

### RISK_ALERT
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| alert_id | NUMBER(10) | PK | identity | Surrogate key |
| player_id | NUMBER(10) | FK | NN | Player the alert is about |
| alert_date | DATE | | NN, default SYSDATE | When raised |
| alert_type | VARCHAR2(15) | | NN, CK HIGH_LOAD or BLOCKED_ENTRY | The two alert kinds of the system |
| risk_status | VARCHAR2(6) | | NN, CK RED or AMBER | Traffic-light level |
| load_ratio | NUMBER(5,2) | | CK >= 0; required for HIGH_LOAD | Ratio that caused the alert |
| alert_status | VARCHAR2(12) | | NN, default OPEN, CK OPEN / ACKNOWLEDGED / ARCHIVED | Life cycle of the alert |
| coach_decision | VARCHAR2(12) | | CK REST / REDUCE_LOAD / MONITOR | Decision of the coach |
| decided_at | TIMESTAMP | | CK: set together with coach_decision | A decision always has a time |

### AUDIT_LOG
| Column | Type | Key | Rule | Why |
|---|---|---|---|---|
| audit_id | NUMBER(10) | PK | identity | Surrogate key |
| player_id | NUMBER(10) | FK | NULL allowed | The log row must survive when a player is deleted |
| action_time | TIMESTAMP | | NN, default SYSTIMESTAMP | When it happened |
| db_user | VARCHAR2(30) | | NN, default USER | Who did it |
| action | VARCHAR2(10) | | NN, CK INSERT / UPDATE / DELETE | Kind of action |
| table_name | VARCHAR2(30) | | NN | Table touched |
| outcome | VARCHAR2(7) | | NN, CK ALLOWED or DENIED | Allowed or refused |
| details | VARCHAR2(200) | | | Free text |

## 3. Foreign keys and what happens on delete

Result of `09_cascade_tests.sql` (12 of 12 tests passed).

| Foreign key | Child -> parent | Delete rule | Reason |
|---|---|---|---|
| fk_player_team | PLAYER -> TEAM | NO ACTION | A team with players must not disappear |
| fk_session_load_player | SESSION_LOAD -> PLAYER | NO ACTION | Training history is medical-sports evidence; deleting a player must be a deliberate step |
| fk_wellness_report_player | WELLNESS_REPORT -> PLAYER | NO ACTION | Same reason |
| fk_injury_report_player | INJURY_REPORT -> PLAYER | NO ACTION | Same reason |
| fk_injury_location_body_location | INJURY_LOCATION -> BODY_LOCATION | NO ACTION | A body part in use cannot be removed |
| fk_injury_location_injury_report | INJURY_LOCATION -> INJURY_REPORT | CASCADE | A location line means nothing without its report |
| fk_risk_alert_player | RISK_ALERT -> PLAYER | CASCADE | Alerts are generated data about a player |
| fk_audit_log_player | AUDIT_LOG -> PLAYER | SET NULL | The audit trail must be kept even when the player is gone |

Oracle has no RESTRICT; NO ACTION is its default and refuses the delete with ORA-02292.

## 4. Changing a key value

Oracle has no ON UPDATE CASCADE. Changing a parent key that children use fails with ORA-02292 (shown in test 4 of `09_cascade_tests.sql`). The design avoids the problem: every key is a meaningless identity number that is never edited. Anything that can change in real life, such as a team label, is a normal column and not a key. If a key ever had to change, the safe way is to insert the new parent row, move the children to it, and delete the old parent.

## 5. Views

| View | Purpose | Option |
|---|---|---|
| vw_session_report | Sessions with team and player | none |
| vw_weekly_load | Sessions, total load and average RPE per player per week | none (aggregate) |
| vw_injury_history | Injury history with team, body part and severity | WITH READ ONLY (`ro_vw_injury_history`) |
| vw_open_alerts | Alerts that are still OPEN | WITH CHECK OPTION (`ck_vw_open_alerts`) |

## 6. Indexes

22 indexes in PITCHGUARD_IDX: 14 are created by the primary and unique keys, 8 are extra (`03_indexes.sql`): foreign key columns that queries join on, the (player, date) pair for session look-ups, the alert status and date pair, and a function-based index on the day of an audit entry.
