# HN-layoffs join (Question 3)

Which companies with a 2025-2026 layoff posted AI roles on Hacker News after their last layoff?

| File | Purpose |
|---|---|
| `sql/01_match_check.sql` | Lists exact key matches and possible name variants for manual review (read-only) |
| `sql/02_join.sql` | Builds `serve.hn_layoff_map`, `serve.hn_layoff_posts`, `serve.q3_layoff_hiring`; manual match decisions go at the top |
| `sql/03_q3_results.sql` | Counts overall, by funding stage and by industry, plus the posts behind them (read-only) |
| `match_check.txt`, `q3_results.txt` | Saved output of `01_match_check.sql` and `03_q3_results.sql` |
| `video_notes.md` | Script for the join segment of the video walkthrough |
| `record_all.sh`, `RECORDING_NOTES.md` | One script that steps through all four video segments, and the narration for each screen |

The two source pipelines are in
[95815_AI_Job_market_HackerNews](https://github.com/nivider777/95815_AI_Job_market_HackerNews) and
[95815_AI_Job_market](https://github.com/YuXuanL1/95815_AI_Job_market) (Layoffs).

## Results

Of 569 companies with a 2025-2026 layoff, 44 appear on Hacker News, 19 posted a job after their last
layoff, and 6 posted an AI role after it (Justworks, Okta, Redfin, Refurbed, Riskified, Rivian).
Counts by funding stage and industry are in `q3_results.txt`.

## Run order

Run everything in one PostgreSQL database (`ai_jobs`):

1. HN repo: `hn_01_staging.sql`, `hn_02_clean.sql`
2. Layoffs repo: `01_raw.sql`, `03_clean.sql`, `05_serve.sql` (needs the 4,675-row `layoffs.csv`)
3. This folder: `01_match_check.sql`, then record decisions in `02_join.sql`, then `02_join.sql`, `03_q3_results.sql`

This replaces `hn_04_layoffs_join.sql` in the HN repo, which fails because `clean.layoffs` has no `date` column.

## Rules

- Joins `serve.layoff_companies_2025_26` on `company_key`. All 569 companies are kept, matched or not.
- "AI" comes from the HN post: `ai_category = 'ai_role'` (AI term in the role title). `ai_adjacent` is counted separately.
- "After" means the UTC posting date is strictly later than `last_layoff_date`.
- HN names flagged as sentences or anonymous (`company_flag`) are excluded.
- Name variants join only if accepted by hand. False exact matches can be rejected the same way.
- The script rolls back if companies are lost, posts are counted twice, or a decision uses an unknown key.

## Limitations

- A company missing from HN is not evidence that it stopped hiring. Many large companies do not post there.
- Using the last layoff date is strict: a company with a recent layoff has had little time to post afterward.
- The HN key drops endings such as `.ai` and `Inc`, and the layoffs key does not, so `Character.ai` becomes
  `character` in one and `characterai` in the other. `01_match_check.sql` lists these cases.
