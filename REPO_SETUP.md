# Repository Setup Guide (publishing checklist)

> This file is for you, Usen — NOT portfolio content. After you set the GitHub topics and
> confirm everything looks right, delete it (or keep it private). It explains where every
> file belongs, the topics to add, the screenshots to capture, and how to publish
> `oracle-performance-tuning`.

---

## 1. Where every file belongs

```
oracle-performance-tuning/                   <- repository root
├── README.md                                <- main landing page
├── LICENSE                                   <- MIT license (GitHub auto-detects at root)
├── .gitignore                               <- keeps logs, generated reports, credentials out
├── REPO_SETUP.md                             <- THIS file (delete before/after publishing)
│
├── scripts/                                  <- 11 read-only diagnostic scripts
│   ├── top_sql.sql
│   ├── sql_by_cpu.sql
│   ├── sql_by_elapsed_time.sql
│   ├── active_sessions.sql
│   ├── wait_events.sql
│   ├── segment_growth.sql
│   ├── index_usage.sql
│   ├── long_running_queries.sql
│   ├── undo_usage.sql
│   ├── awr_snapshot_report.sql               <- Diagnostics Pack
│   └── ash_analysis.sql                      <- Diagnostics Pack
│
├── sample_outputs/                           <- one fictional, sanitized sample per script
│   ├── top_sql_sample.txt
│   ├── sql_by_cpu_sample.txt
│   ├── sql_by_elapsed_time_sample.txt
│   ├── active_sessions_sample.txt
│   ├── wait_events_sample.txt
│   ├── segment_growth_sample.txt
│   ├── index_usage_sample.txt
│   ├── long_running_queries_sample.txt
│   ├── undo_usage_sample.txt
│   ├── awr_snapshot_report_sample.txt
│   └── ash_analysis_sample.txt
│
├── docs/
│   ├── Performance Tuning Procedure.md
│   ├── AWR and ASH Guide.md
│   └── Troubleshooting Guide.md
│
└── screenshots/
    └── README.md
```

Rationale: `README.md` and `LICENSE` at the root so GitHub renders/detects them;
executable scripts under `scripts/`; fictional results under `sample_outputs/` so a
reviewer reads outcomes without opening code; markdown docs render on GitHub.

---

## 2. GitHub topics (add via the ⚙️ next to "About")

```
oracle
oracle-database
performance-tuning
sql-tuning
awr
ash
dba
database-administration
oracle-19c
oracle-21c
wait-events
database-performance
database-engineering
diagnostics
```

Suggested **About** description:
> *Read-only SQL diagnostics for Oracle performance tuning (11g–21c) — top SQL, wait
> events, sessions, undo, segments, and AWR/ASH — with a top-down, DB-Time-first method.
> Sanitized.*

---

## 3. Screenshots to capture (optional, high-impact)

From a lab DB, sanitized, dark terminal. Priority order:

1. `wait_events.png` — wait-class summary
2. `ash_analysis.png` — top SQL/events by DB time (Diag-Pack lab only)
3. `top_sql.png` / `sql_by_elapsed_time.png` — heavy SQL ranking
4. `awr_snapshot_report.png` — AWR Top Timed Events
5. `active_sessions.png` — live sessions + blocking chain

See `screenshots/README.md`. A before/after tuning result image would be the strongest
addition later.

---

## 4. Publishing steps

```bash
cd oracle-performance-tuning
git init
git add .
git commit -m "Oracle performance-tuning diagnostic scripts, samples, and docs (11g-21c)"
git branch -M main
git remote add origin https://github.com/uusen01/oracle-performance-tuning.git
git push -u origin main
```

Then on github.com/uusen01/oracle-performance-tuning:
1. Add the **topics** from section 2 and set the **About** description.
2. Confirm `LICENSE` shows "MIT" in the sidebar.
3. (Optional) add screenshots and link them in the README.
4. **Pin** the repo on your profile.
5. Ensure the profile README "Featured" link points here as a clickable markdown link.

---

## 5. Final sanitization pass before pushing

- [ ] No real hostnames, IPs, SIDs, service names, or DBIDs (scripts use placeholders;
      `ORADEMO`, schema/SQL_ID values in samples are fictional).
- [ ] No credentials; no `tnsnames.ora`/`login.sql` committed (.gitignore covers these).
- [ ] No generated AWR/ASH `.html` reports committed (.gitignore covers these — they can
      contain real instance data).
- [ ] No USPS / AT&T / GM / employer identifiers in any file.
- [ ] Diagnostics Pack licensing note is present in the README and in
      awr_snapshot_report.sql / ash_analysis.sql.
- [ ] Sample outputs are clearly fictional and labeled in the README disclaimer.
- [ ] Delete this `REPO_SETUP.md` if you don't want it public.
