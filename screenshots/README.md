# Screenshots

Optional terminal and AWR/ASH report captures used in the main README and for portfolio
presentation. Images are not required for the scripts to work — they exist to show
recruiters and hiring managers real diagnostic output at a glance.

## Capture guidance

- Run each script against a **non-production / lab** database and capture the output in a
  clean terminal (dark theme, monospaced font, wide enough that columns don't wrap).
- For AWR/ASH, capture only on a **Diagnostics Pack–licensed** lab database, or render
  the sample output. Crop the report header so no real host/DB identity is visible.
- **Sanitize before capturing.** Confirm no real hostnames, IPs, service names,
  schema/user names, or company identifiers appear. Use a demo database (e.g.,
  `ORADEMO`) so visible names are generic, as in `sample_outputs/`.
- Save as PNG named to match the script, e.g. `wait_events.png`, `ash_analysis.png`.

## Recommended screenshots (highest portfolio signal first)

1. **`wait_events.png`** — the wait-class summary. Shows you tune by DB Time / wait
   profile, the senior approach.
2. **`ash_analysis.png`** — top SQL/events by DB time. ASH fluency is a strong
   differentiator; few candidates show it.
3. **`top_sql.png`** (or `sql_by_elapsed_time.png`) — heavy SQL ranking that leads to a
   tuning target.
4. **`awr_snapshot_report.png`** — the Top Timed Events section of a generated AWR
   report. Signals you read AWR top-down.
5. **`active_sessions.png`** — live sessions with a blocking chain. Recognizable real-
   incident triage.

Five well-chosen, sanitized screenshots beat capturing all eleven. A captured
**before/after tuning result** (e.g., elapsed 29s → 0.4s) would be the single strongest
image to add later.
