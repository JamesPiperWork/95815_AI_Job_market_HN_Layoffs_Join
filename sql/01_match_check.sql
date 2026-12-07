-- 01_match_check.sql : company-matching evidence for the HN-layoffs join (read-only)
-- Needs: serve.layoff_companies_2025_26 (layoffs repo, 05_serve.sql)
--        clean.hn_postings              (HN repo, hn_02_clean.sql)
-- Read both lists by hand, then record decisions at the top of 02_join.sql.

\set ON_ERROR_STOP on
\pset pager off
\pset null '(null)'

\echo '=== M1: exact company_key matches. Is each one really the same company? ==='
\echo '    Short or common-word names are the risky ones. shut_down = t with later posts is a red flag.'
SELECT l.company_key, l.company_spellings, l.industry, l.country, l.shut_down, l.last_layoff_date,
       count(*)                                           AS hn_posts,
       max((p.posted_at AT TIME ZONE 'UTC')::date)        AS last_hn_post,
       (array_agg(DISTINCT left(p.company_raw, 40)))[1:3] AS hn_names,
       left(regexp_replace((array_agg(p.description ORDER BY p.posted_at DESC))[1], '\s+', ' ', 'g'), 160)
                                                          AS latest_hn_text
FROM serve.layoff_companies_2025_26 l
JOIN clean.hn_postings p ON p.company_key = l.company_key AND p.company_flag IS NULL
GROUP BY l.company_key
ORDER BY length(l.company_key), l.company_key;

\echo '=== M2: name variants the key misses. Candidates only: none of these join unless accepted ==='
\echo '    same_after_suffix = equal once Inc/Labs/.ai etc. are removed; word_prefix = one name starts with the other'
WITH norm AS (
    SELECT 'layoff' AS side, l.company_key, s.name,
           btrim(regexp_replace(lower(s.name), '[^a-z0-9]+', ' ', 'g')) AS words
    FROM serve.layoff_companies_2025_26 l, unnest(l.company_spellings) AS s(name)
    UNION
    SELECT 'hn', company_key, company_name,
           btrim(regexp_replace(lower(company_name), '[^a-z0-9]+', ' ', 'g'))
    FROM clean.hn_postings WHERE company_flag IS NULL
),
core AS (   -- strip trailing legal/descriptor words ("meta platforms inc" -> "meta")
    SELECT *, replace(regexp_replace(words,
        '( (inc|incorporated|llc|ltd|limited|gmbh|corp|corporation|co|company|plc|ag|sa|bv|platforms?|technologies|technology|tech|labs?|software|systems|group|holdings|com|ai|io|app|dev|org|net))+$',
        ''), ' ', '') AS core
    FROM norm
),
cand AS (
    SELECT l.company_key AS layoff_key, h.company_key AS hn_key,
           min(l.name) AS layoff_name, min(h.name) AS hn_name,
           bool_or(l.core = h.core) AS same_core
    FROM core l JOIN core h
      ON l.side = 'layoff' AND h.side = 'hn' AND l.company_key <> h.company_key
     AND (   l.core = h.core
          OR (length(l.words) >= 3 AND starts_with(h.words, l.words || ' '))
          OR (length(h.words) >= 3 AND starts_with(l.words, h.words || ' ')))
    GROUP BY 1, 2
)
SELECT CASE WHEN c.same_core THEN 'same_after_suffix' ELSE 'word_prefix' END AS rule,
       c.layoff_key, c.hn_key, c.layoff_name, c.hn_name, l.industry, l.last_layoff_date,
       p.hn_posts, p.ai_role_posts, p.last_hn_post, p.latest_hn_text
FROM cand c
JOIN serve.layoff_companies_2025_26 l ON l.company_key = c.layoff_key
JOIN LATERAL (
    SELECT count(*) AS hn_posts,
           count(*) FILTER (WHERE ai_category = 'ai_role') AS ai_role_posts,
           max((posted_at AT TIME ZONE 'UTC')::date)       AS last_hn_post,
           left(regexp_replace((array_agg(description ORDER BY posted_at DESC))[1], '\s+', ' ', 'g'), 120)
                                                           AS latest_hn_text
    FROM clean.hn_postings WHERE company_key = c.hn_key AND company_flag IS NULL
) p ON true
ORDER BY c.same_core DESC, c.layoff_key, c.hn_key;
