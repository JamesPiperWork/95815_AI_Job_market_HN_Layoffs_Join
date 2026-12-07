# Recording notes — read from your phone

Run `bash record_all.sh` in Git Bash (window maximized, large font) and start recording.
Every screen shows an ID in its title. Find that ID below, read the paragraph, press **Enter**.
Yellow lines on screen are the ones the narration mentions. About 13 minutes in total.

Retake one segment: `bash record_all.sh salary` (or `hn`, `layoffs`, `join`).

---

## Opener

**O1** — title and running containers

> This is Team 2's walkthrough of our AI job market pipeline. We have three datasets, salaries, Hacker News hiring posts and layoffs, plus a join between the last two. Everything runs in PostgreSQL and MongoDB in Docker, and you can see the containers running here. For each dataset we show the data at every stage and the scripts running.

---

## Salaries

**S1** — five raw records, then column types

> Our salary question is how pay varies across countries and U.S. cities. We used the AI Jobs Market Salaries dataset from Kaggle: fifteen hundred records and twenty-five columns, covering January 2025 to March 2026. These are five original records, with the job title, annual salary, salary range and location. The raw source fields are stored as text to preserve the original values.

**S2** — views script runs, then the five counts

> This script builds the analysis views, and these counts check each stage. Raw and cleaned tables both have fifteen hundred rows. Cleaning converts data types, standardizes countries and adds quality flags. For the main comparison we keep salaries that fall within their listed range, leaving 1,212 records. We then remove records labelled Global, which leaves 1,155 records across thirteen countries, including 319 U.S. records. These are filters in views; the original rows are all retained.

**S3** — the conflict example (one row)

> Here is a quality issue. The annual salary is 360,000 dollars, but the listed range ends at 300,000. We do not guess a replacement. We keep the original salary, mark the range check as false and leave the validated salary field null.

**S4** — median by country

> The serving layer groups eligible records by country. The United States has the highest median at 184,000 dollars, based on 319 records. The UAE follows at 181,000, based on 58 records.

**S5** — median by U.S. city

> Across seven U.S. cities, New York has the highest median at 207,000 dollars and Los Angeles the lowest at 165,500. These are sample-level comparisons.

**S6** — filter sensitivity (one row)

> Finally, the effect of the salary filter. Across all 515 U.S. records the median is 219,000 dollars. After excluding 196 records with range conflicts it becomes 184,000. We show both, because the source ranges may be role benchmarks rather than strict limits.

---

## Hacker News

**H1** — browser opens the "Who is hiring?" page; click one thread, scroll past 2–3 posts, return to the terminal

> Our semi-structured dataset is Hacker News' monthly "Who is hiring?" thread, where companies post one free-text comment per job. We collected 23 threads, from January 2025 to November 2026: 7,180 job posts.

**H2** — quality log

> A Python script turns that text into columns and writes this quality log. The biggest problem is that salary is missing in 76 percent of posts. Funding amounts like "we raised 50 million" looked like salaries, so implausible amounts are set to null. About 1,400 company names needed normalizing, and some posts were not jobs at all, like people looking for work. We never guess missing values.

**1. PIPELINE** — the pipeline runs (wait for the four OK lines)

> The pipeline runs end to end, and each step checks its own counts: 7,180 raw posts become 7,056 clean plus 124 rejected, and 6,704 posts are served.

**2. RAW** — one MongoDB document

> The raw layer is MongoDB: 7,180 documents, exactly as the API returned them. Everything useful is buried in one HTML text field, with replies nested inside each post.

**3. STAGING** — column types and five rows

> Staging stores every column as text, so nothing is rejected on load.

**4. CLEAN** — types, five rows, constraints, counts, reject reasons

> The clean table has real types, a primary key and check constraints. Here are a few cleaned posts, and every rejected post is kept with its reason. The numbers add up: 7,180 raw equals 7,056 clean plus 124 rejected.

**5. SERVING** — company table and skills table

> These are the tables the analysis reads. One has a row per company, 2,964 of them, for the layoffs join. The other gives the share of each role's posts that name each skill, for Question 1.

**H8** — two chart images open; show each, return to the terminal

> Every role has its own skill signature: data engineers stand out on Airflow and dbt, DevOps on Terraform and Kubernetes, and ML engineers on PyTorch and RAG. In AI roles, mentions of AI agents rose from 21 to 31 percent of posts in one year.

---

## Layoffs

**L0** — browser opens the Kaggle dataset page; show it, return to the terminal

> Our third dataset is the Layoffs dataset from Kaggle, compiled from Layoffs.fyi, which tracks layoffs reported by outlets like Bloomberg and TechCrunch. It gives us the layoff side of our third question: which companies laid people off in 2025 and 2026, and their industry and funding stage.

**L1** — first rows of the CSV, then the load script

> The raw file has 4,675 layoff events and 11 columns. Notice the counts are stored as decimals like 1500.0, dates are month/day/year text, and many fields are empty. We load it with every column stored as text and no constraints, so no record can be rejected or changed on load. The script fails if the loaded row count does not match the file, and here it matches: 4,675 rows.

**L2** — four quality tables

> We profiled every column and logged 43 issues. The biggest is missing size data: about 35 percent of rows have no headcount, and we kept those as missing rather than guessing. Percentages carry floating-point artifacts. Thirty-one rows have a location that contradicts their country, and 23 companies appear under more than one spelling.

**L3** — clean script runs

> The clean script runs as one transaction. It converts the text into dates, integers and decimals, turns the placeholder "Unknown" into a real missing value, and removes two events that were entered twice. Every raw row ends up in the clean table or in a rejected table with its reason, and the script checks they add back up to 4,675.

**L4** — clean table structure

> The clean table has proper types, a primary key and check constraints. Conflicts we cannot resolve, like the location and country mismatches, are flagged instead of being changed.

**L5** — serve script runs, then pipeline counts

> The clean table has one row per layoff event, but our question is about companies. The serving step builds one row per company for layoffs in 2025 and 2026. The counts reconcile through the pipeline: 4,675 raw, 4,673 clean, 740 in our window, 569 companies.

**L6** — Amazon: 14 rows, then 1 row

> Here are Amazon's 14 layoff events in the clean table, and the single Amazon row in the serving table, with its first and last layoff date, funding stage and total reported headcount. Joining events directly to job posts would have counted Amazon fourteen times. The last layoff date is what the join uses.

**L7** — chart script runs, two images open; show each, return to the terminal

> The charts read straight from the serving views. Public companies are 29 percent of the companies with layoffs but 82 percent of the employees laid off, and layoffs are spread across industries.

---

## Join (Question 3)

**J1** — exact matches, `clear` row in yellow

> The join matches the 569 layoff companies to Hacker News posts on a normalized company key. Matching on the key alone is not safe, so this script lists every match for review. Of 45 exact key matches, six were different companies with the same name. "Clear" in the layoffs data is a tax-filing company in Bengaluru, but "CLEAR" on Hacker News is the identity company in New York.

**J2** — name variants, Rivian and Kraken rows in yellow

> The script also lists 23 name variants the key misses. We accepted 10, such as "Rivian Automotive" for Rivian, and rejected 13, such as Kraken Tech, an energy software company that is not the Kraken crypto exchange.

**J3** — decisions, then the join script runs ("Join OK" in yellow)

> Every decision is recorded in the join script with its reason. The script runs as one transaction, keeps all 569 companies whether matched or not, and counts a post as "after" only if its date is later than the company's last layoff date. It rolls back if a company is lost or a post is counted twice. Here it passes: 569 companies and 97 matched posts.

**J4** — table structure and five sample rows

> This is the table ready to serve: one row per layoff company, with its layoff columns first and its Hacker News post counts after. Apple has 14 posts but none after its last layoff. Justworks has six after, one of them an AI role.

**J5** — the funnel, the six companies, the posts

> The results give the answer as a funnel: of 569 companies, 44 appear on Hacker News, 19 posted after their last layoff, and six posted an AI role after it. Each qualifying post is listed with its link so it can be checked. This is a small sample, and the report discusses its limits.

---

## Closer

**C1** — tables per schema

> That is all four parts: each dataset kept raw, cleaned with checks that the counts add up, and served as tables and views the analysis reads. The code is in our repositories and the findings are in the report.
