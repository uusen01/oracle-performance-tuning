## Operational Screenshots (Proof of Work)

"The database is slow" is a complaint, not a diagnosis. This section shows the scripts in this repository turning that complaint into a precise, defensible root cause — captured against a sanitized demo database (`ORADEMO`). Every value is fictional; there are no real hostnames, SIDs, schemas, or company data.

These five captures are deliberately one continuous investigation, read the way a principal DBA actually works: **top-down, DB-Time-first.** Start at the instance level (which wait class dominates?), narrow to the live sessions, rank the SQL, confirm with history — and watch every tool point at the *same* statement: `sql_id 8gk2yq3m1xr4a`, a full-scan `COUNT(*)` behind an uncommitted batch. Converging five independent views on one root cause is what separates tuning from guessing.

---

### 1 · Start at DB Time, not the symptom (`wait_events.sql`)

![Wait-event profile on ORADEMO showing the instance is I/O-bound, with db file scattered read dominating User I/O at 52.8%](screenshots/wait_events.png)

**Problem demonstrated.** Before touching any single query, the first question is *where is database time actually going?* Tuning a random slow query while the instance is bottlenecked elsewhere wastes effort on a symptom.

**What an experienced DBA concludes.** The instance is I/O-bound: 52.8% of DB Time is `User I/O`, and the single largest event is `db file scattered read` — multiblock reads, the fingerprint of **full table scans**. CPU (28%) and row-lock `Application` waits (12.6%) are secondary. That one screen sets the entire direction of the investigation: find what's full-scanning. The high average wait on `enq: TX` (33 ms) is also flagged as a concurrency thread to pull later.

**Troubleshooting takeaway.** Always classify the bottleneck by wait class before naming a culprit — I/O, CPU, concurrency, and commit waits each lead to completely different fixes. `db file scattered read` at the top almost always means a missing index or a plan that flipped to a full scan.

---

### 2 · Pin the spike to one SQL and one session (`ash_analysis.sql`)

![ASH analysis on ORADEMO attributing 44.5% of DB time in the last 30 minutes to a single SQL_ID run by one BATCH_USER session](screenshots/ash_analysis.png)

**Problem demonstrated.** A wait profile tells you *what* kind of time is being spent; it doesn't tell you *who*. ASH closes that gap — attributing DB time to specific statements and sessions inside a tight, recent window.

**What an experienced DBA concludes.** This is the differentiator. In the last 30 minutes, one statement — `8gk2yq3m1xr4a` — accounts for **44.5% of all DB time**, run by one session (`BATCH_USER 330,1145`), and the dominant event is the same full-scan I/O seen in screenshot 1. ASH converts "the system is slow" into "this exact SQL, this session, this wait, in this window" — the precise, time-bounded evidence you attach to a tuning recommendation and defend in a change review.

**Troubleshooting takeaway.** Reach for ASH when you need *who and when*, not just *what* — it's purpose-built for "what happened in those 30 minutes." (Note the licensing: ASH/AWR need the Diagnostics Pack; on unlicensed systems, Statspack plus the live V$ scripts here cover the same ground.)

---

### 3 · Rank the SQL and find the biggest win (`top_sql.sql`)

![Top SQL by blended cost on ORADEMO showing one statement with 21 million buffer gets per execution from a FULL hint](screenshots/top_sql.png)

**Problem demonstrated.** With the bottleneck class and the suspect session known, the next step is a hard ranking of the heaviest SQL — so effort goes to the one statement that actually moves the needle, not the ten that don't.

**What an experienced DBA concludes.** `8gk2yq3m1xr4a` dominates again, and now the *mechanism* is visible: **21 million buffer gets per execution** driven by an explicit `/*+ FULL(f) */` hint on `mail_event_fact`. That's not a database problem; it's one statement forcing a full scan on a large table. The fix is concrete — pull the plan with `DBMS_XPLAN`, confirm the scan, and add/repair the index or remove the hint. The script even hands you the next command to run.

**Troubleshooting takeaway.** Rank by a blended cost (gets, reads, elapsed) and read *per-execution* numbers, not just totals — a query run 142 times at 21M gets each is a very different fix from one run 400,000 times. Buffer gets per execution is often the fastest tell of a bad plan.

---

### 4 · Confirm with history before you recommend (`awr_snapshot_report.sql`)

![AWR report excerpt for ORADEMO showing DB Time far exceeding elapsed time, full-scan I/O at 45% of DB time, and the same SQL_ID ranked #1 by elapsed](screenshots/awr_snapshot_report.png)

**Problem demonstrated.** Live diagnostics show *now*; a recommendation needs *sustained, time-bounded evidence*. AWR provides the authoritative second opinion over a defined window — the numbers you put in front of a change board.

**What an experienced DBA concludes.** Read top-down, the report corroborates everything: DB Time of 3,640 minutes against 120 minutes elapsed means the system is heavily loaded (roughly 30 average active sessions); `db file scattered read` is 45% of DB Time in *Top Timed Events*; and `8gk2yq3m1xr4a` is #1 in *SQL ordered by Elapsed Time*. Three independent AWR sections agree with the live V$ and ASH findings. That convergence is what makes a tuning case bulletproof.

**Troubleshooting takeaway.** Read AWR in order — load profile, then Top Timed Events, then SQL ordered by Elapsed — and check DB Time against elapsed time first; a huge ratio tells you the system is saturated before you read a single SQL line. Use AWR to *confirm* a live finding, not to go fishing.

---

### 5 · Connect the slow query to the contention (`active_sessions.sql`)

![Live active sessions on ORADEMO showing two APP_USER sessions blocked by a BATCH_USER session that is ON CPU running the heavy query](screenshots/active_sessions.png)

**Problem demonstrated.** Two separate complaints — "reports are slow" and "the app is frozen" — often share one cause. This live view ties the performance problem and the contention problem together.

**What an experienced DBA concludes.** The whole story resolves on one screen: session `330,1145` (`BATCH_USER`) is `ON CPU` running the heavy `8gk2yq3m1xr4a`, and it is **also** the root blocker holding two `APP_USER` sessions in `enq: TX - row lock contention` for 12+ minutes — an uncommitted batch. So the I/O-bound instance and the row-lock waits aren't two incidents; they're one. The action is sequenced: resolve the blocker (commit/kill 330 with the owner's sign-off) to free the app *now*, then tune the query to stop it recurring.

**Troubleshooting takeaway.** Always check whether your top resource consumer is *also* a blocker — a single runaway session can degrade the whole instance and freeze applications at the same time. Fix the urgent contention first, then the underlying SQL; treating them as one root cause is the senior move.

---

> **All screenshots are fully sanitized and fictional.** `ORADEMO`, `BATCH_USER`, `mail_event_fact`, SQL_IDs like `8gk2yq3m1xr4a`, and every metric are illustrative demo data created for this portfolio — no production, employer, or confidential information is shown. The samples deliberately trace one incident across all five tools. Each capture mirrors the annotated output in [`sample_outputs/`](sample_outputs/), where every example ends with a **"Read:"** note explaining the diagnosis and next action. AWR/ASH captures require the Diagnostics Pack; see the licensing note above.
