# Final walkthrough video — HN–Layoffs join segment (Question 3)

**Length:** about 2 minutes 15 seconds (~300 words of narration at a normal pace).
**Covers:** what the video brief asks for: the joined data (structure, sample rows, the matching quality issue) and evidence that the scripts run. Findings and limitations are kept to one sentence each because the report covers them.
**Starts from:** the end of the Layoffs segment ("Next, we join this company table with the Hacker News job postings").

Each scene lists **what to show** and the **narration**. Narration in quotes is meant to be read as written; adjust the wording freely.

---

## Before recording

1. Start the database if it is stopped: `docker start de-postgres`.
2. The join scripts are already copied into the container at `/join/sql/`, and all three have been run once, so the recording shows clean output. If you edit a script, copy it in again from this folder:
   ```bash
   docker cp sql de-postgres:/join/
   ```
3. Open in your editor: `sql/02_join.sql`, `match_check.txt`.

Commands below are run from this folder. Use a large terminal font. All of them can be rerun safely.

---

## Scene 1 — Quality issue: matching company names (≈45 s)

**Show:** run the match check:
```bash
docker exec -i de-postgres psql -U postgres -d ai_jobs -f /join/sql/01_match_check.sql
```
Then open `match_check.txt` (same output, easier to read). Point at the `clear` row in section **M1** (line 16), then the `rivian` / `rivianautomotive` row in section **M2**.

> "The join matches the 569 layoff companies to Hacker News posts on a normalized company key. Matching on the key alone is not safe, so this script lists every match for review. Of 45 exact key matches, six were different companies with the same name. For example, 'Clear' in the layoffs data is a tax-filing company in Bengaluru, but 'CLEAR' on Hacker News is the identity company in New York. The script also lists 23 name variants the key misses, such as 'Rivian Automotive' for Rivian. We accepted 10 and rejected 13."

## Scene 2 — The join running (≈35 s)

**Show:** `sql/02_join.sql`, the decisions block near the top (each row has a reason), then run it:
```bash
docker exec -i de-postgres psql -U postgres -d ai_jobs -f /join/sql/02_join.sql
```
Point at `NOTICE: Join OK: 569 layoff companies kept, 97 matched HN posts, each counted once`.

> "Every decision is recorded in the join script with its reason. The script runs as one transaction, keeps all 569 companies whether matched or not, and counts a post as 'after' only if its date is later than the company's last layoff date. It rolls back if a company is lost or a post is counted twice. Here it passes: 569 companies and 97 matched posts."

## Scene 3 — The joined table: structure and sample rows (≈25 s)

**Show:** run:
```bash
docker exec de-postgres psql -U postgres -d ai_jobs -c '\d serve.q3_layoff_hiring' -c "SELECT company, last_layoff_date, hn_posts, posts_after, ai_role_posts_after FROM serve.q3_layoff_hiring WHERE hn_posts > 0 ORDER BY hn_posts DESC, company LIMIT 5"
```
Point at the layoffs columns, then the HN count columns, then the Apple and Justworks rows.

> "This is the table ready to serve: one row per layoff company, with its layoff columns on the left and its Hacker News post counts on the right. Apple has 14 posts but none after its last layoff. Justworks has six after, one of them an AI role."

## Scene 4 — Query results (≈30 s)

**Show:** run the results script:
```bash
docker exec -i de-postgres psql -U postgres -d ai_jobs -f /join/sql/03_q3_results.sql
```
Point at section **J1** (the funnel), then **J3** (the six companies), then **J6** (the posts and links).

> "The results query gives the answer as a funnel: of 569 companies, 44 appear on Hacker News, 19 posted after their last layoff, and six posted an AI role after it. Each qualifying post is listed with its link so it can be checked. Only 44 of 569 companies are on Hacker News at all, so the report treats this as a small sample; the limitations are discussed there."

---

## Optional extras (add only if you want a longer segment)

- **By funding stage:** show section **J4**. "Four of the six are public companies, but public companies are also 23 of the 44 found on Hacker News, so we report counts and do not compare rates."
- **Rejected variant:** show the `kraken` / `krakentech` row in **M2** (line 59). "Kraken Tech is an energy software company, not the Kraken crypto exchange, so it was rejected."

---

## Key numbers (all from executed queries; for checking the narration)

| Metric | Value | Where |
|---|---|---|
| Layoff companies (2025–2026) | 569 | J1, `02_join` NOTICE |
| HN postings in the clean table | 7,056 in the final HN pipeline (7,072 in the older copy in `de-postgres`); the join results are identical on both | `clean.hn_postings` |
| Exact key matches reviewed / rejected | 45 / 6 | `match_check.txt` M1, `02_join.sql` |
| Name variants reviewed / accepted / rejected | 23 / 10 / 13 | `match_check.txt` M2, `02_join.sql` |
| HN keys joined (exact / manual variant) | 39 / 10 | J2 |
| Matched HN posts | 97 | `02_join` NOTICE |
| Companies found on HN | 44 | J1 |
| Posted any job after last layoff | 19 | J1 |
| Posted an AI role after last layoff | 6 | J1, J3 |
| Posted an AI role or AI-adjacent role after | 12 | J1 |
| Apple: HN posts / posts after last layoff | 14 / 0 | Scene 3 query |
| Justworks: HN posts / after / AI role after | 6 / 6 / 1 | Scene 3 query |
| Public companies: found on HN / AI role after | 23 / 4 | J4 |
