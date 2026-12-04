<!--
Script   : trace_comparison.md
Student  : SHEMA Mfizi Cedrick (ID 29740)   Group: C
Project  : PitchGuard - Football Player Training-Load and Injury Monitoring System
Course   : INSY 8311 Database Development with PL/SQL (AUCA)
Purpose  : Phase VI - comparison of the two TKPROF outputs
-->
# TKPROF comparison: two ways to save the same 50 training sessions

Both transactions saved 50 rows in `session_load` on a pretended Saturday (so the weekday rule allowed them) and were rolled back. Each ran in its own fresh session and was traced with event 10046 (level 12). Files: `t1_row_by_row.txt` (trace `xe_ora_3376_PG_T1_ROWBYROW.trc`) and `t2_set_based.txt` (trace `xe_ora_27616_PG_T2_RUN2.trc`).

| | T1: 50 calls of `sp_add_session` | T2: one `INSERT ... SELECT` |
|---|---|---|
| Rows saved | 50 | 50 |
| **Parse** count (user + recursive) | 13 | 7 |
| **Execute** count | 608 | 13 |
| **Fetch** count | 401 | 6 |
| Total calls | 1,022 | 26 |
| CPU (s), all statements | 0.45 | 0.01 |
| Elapsed (s), all statements | 0.48 | 0.02 |
| Logical reads (query + current) | 1,486 | 189 |
| Physical reads (disk) | 0 | 4 |
| Audit-log inserts | 50 | 1 |
| COMMITs (autonomous, from the audit procedure) | 50 | 1 |
| `app_config` lookups | 200 | 2 |
| Holiday checks | 50 | 1 |

## What the numbers say

- **Parse:** almost the same, because each distinct statement is parsed once and then reused. The library cache had 0 misses. Parsing is not the problem.
- **Execute:** this is the big difference, 608 against 13. The rule and the audit run once per statement. With 50 separate calls, every row repeats the whole chain: player lookup, risk-alert check, savepoint, insert, sRPE read, holiday check, 4 setting lookups, audit insert and an autonomous COMMIT. The set-based insert runs the rule once and writes one audit line ("50 row(s) processed").
- **Fetch:** 401 against 6, because every `SELECT ... INTO` is one fetch and the row-by-row version does 8 of them per row.
- **Time:** about 24 times faster set-based (0.02 s against 0.48 s), and about 39 times fewer calls.
- **Disk reads:** T2 shows 4 physical reads and T1 none. This is not a cost of the set-based method: T2 ran in a fresh session and read the index and table blocks from disk the first time. Elapsed time is still far smaller.
- **Cost per row** in T1: 12 executes and about 30 logical reads per saved row, mostly spent re-reading the same 4 setting rows (200 lookups, 400 buffers) and committing the audit line 50 times.

## What I would change

1. **Use the set-based path for bulk loads** (imports, back-filling a month). Keep `sp_add_session` for single entries from the coach, where one row at a time is normal.
2. **Read the settings once per call**, not once per row (a package variable or a cached value), which removes 150 of the 200 lookups in T1.
3. **Add a bulk version of the procedure** using `FORALL`, so a batch is still validated by `sp_add_session`'s rules but costs one pass.
4. **Keep the audit write autonomous** (it must survive a rollback) but write one line per statement, which the compound trigger already does for set-based statements.

## Honest note

My first pair of traces ran both scripts in the same session. T2 then showed zero recursive SQL, because the cursors had already been opened during T1 and TKPROF could not attribute them. I re-ran both in fresh sessions (different process numbers) and used only the second pair for this comparison.
