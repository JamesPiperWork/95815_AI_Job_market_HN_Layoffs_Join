-- 03_q3_results.sql : Question 3 answers from the joined tables (read-only)

\set ON_ERROR_STOP on
\pset pager off
\pset null '(null)'

\echo '=== J1: funnel, all layoff companies ==='
SELECT count(*)                                         AS layoff_companies,
       count(*) FILTER (WHERE has_followup)             AS with_followup_time,
       count(*) FILTER (WHERE hn_posts > 0)             AS found_on_hn,
       count(*) FILTER (WHERE posts_after > 0)          AS posted_after_layoff,
       count(*) FILTER (WHERE ai_role_posts_after > 0)  AS posted_ai_role_after,
       count(*) FILTER (WHERE ai_role_posts_after + ai_adjacent_posts_after > 0) AS posted_ai_role_or_adjacent_after
FROM serve.q3_layoff_hiring;

\echo '=== J2: match types ==='
SELECT match_type, count(*) AS hn_keys FROM serve.hn_layoff_map GROUP BY 1 ORDER BY 1;

\echo '=== J3: companies that posted an AI role after their last layoff ==='
SELECT company, industry, stage_group, last_layoff_date, first_ai_role_post_after,
       first_ai_role_post_after - last_layoff_date AS days_to_first_ai_post,
       ai_role_posts_after, posts_after, shut_down
FROM serve.q3_layoff_hiring
WHERE ai_role_posts_after > 0
ORDER BY ai_role_posts_after DESC, company;

\echo '=== J4: by funding stage (read the counts before the percentages) ==='
SELECT stage_group, count(*) AS n_companies,
       count(*) FILTER (WHERE hn_posts > 0)            AS found_on_hn,
       count(*) FILTER (WHERE posts_after > 0)         AS posted_after,
       count(*) FILTER (WHERE ai_role_posts_after > 0) AS posted_ai_role_after,
       round(100.0 * count(*) FILTER (WHERE ai_role_posts_after > 0) / count(*), 1) AS pct_of_all,
       round(100.0 * count(*) FILTER (WHERE ai_role_posts_after > 0)
             / nullif(count(*) FILTER (WHERE hn_posts > 0), 0), 1)                  AS pct_of_found_on_hn
FROM serve.q3_layoff_hiring GROUP BY 1 ORDER BY n_companies DESC;

\echo '=== J5: by industry (read the counts before the percentages) ==='
SELECT coalesce(industry, '(missing)') AS industry, count(*) AS n_companies,
       count(*) FILTER (WHERE hn_posts > 0)            AS found_on_hn,
       count(*) FILTER (WHERE posts_after > 0)         AS posted_after,
       count(*) FILTER (WHERE ai_role_posts_after > 0) AS posted_ai_role_after,
       round(100.0 * count(*) FILTER (WHERE ai_role_posts_after > 0) / count(*), 1) AS pct_of_all
FROM serve.q3_layoff_hiring GROUP BY 1 ORDER BY posted_ai_role_after DESC, n_companies DESC;

\echo '=== J6: the posts behind J3, for checking ==='
SELECT company, hn_company_raw, last_layoff_date, posted_date, days_after_last_layoff,
       left(role_title, 70) AS role_title, 'https://news.ycombinator.com/item?id=' || post_id AS link
FROM serve.hn_layoff_posts
WHERE after_last_layoff AND ai_category = 'ai_role'
ORDER BY company, posted_date;
