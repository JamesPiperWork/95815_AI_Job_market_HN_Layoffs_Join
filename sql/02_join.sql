-- 02_join.sql : HN-layoffs integration for Question 3 (rerunnable, all-or-nothing)
-- Inputs : serve.layoff_companies_2025_26 (one row per company; all 569, every industry)
--          clean.hn_postings              (one row per job post; "AI" = ai_category)
-- Outputs: serve.hn_layoff_map        which HN key belongs to which layoff company
--          serve.hn_layoff_posts      one row per matched HN post, with its timing
--          serve.q3_layoff_hiring     one row per layoff company, matched or not
-- "After the layoff" = UTC posting date strictly later than last_layoff_date.
-- Outputs are tables, not views, so the layoffs scripts can still be rerun.

\set ON_ERROR_STOP on
BEGIN;

DROP TABLE IF EXISTS serve.q3_layoff_hiring, serve.hn_layoff_posts, serve.hn_layoff_map;

-- ---------------------------------------------------------------------------
-- Manual decisions from 01_match_check.sql. One row per decision, for example:
--   ('meta', 'metaplatforms', 'accept', 'same company, legal name'),   <- variant from M2
--   ('open', 'open',          'reject', 'different companies'),        <- false match from M1
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE decisions (
    layoff_key text, hn_key text,
    decision   text NOT NULL CHECK (decision IN ('accept', 'reject')),
    note       text NOT NULL,
    PRIMARY KEY (layoff_key, hn_key)
) ON COMMIT DROP;
INSERT INTO decisions
SELECT * FROM (VALUES
    -- DECISIONS: add rows below this line, each ending in a comma
    -- Reviewed 2026-12-06 against match_check.txt (45 exact matches, 23 variant candidates).
    -- M1 false exact matches (same key, different company):
    ('beam',   'beam',   'reject', 'layoff = Beam Robotics (Bristol, shut down); HN = US stablecoin payments company'),
    ('clear',  'clear',  'reject', 'layoff = Clear, Bengaluru tax filing; HN = CLEAR (clearme.com, NYC identity)'),
    ('level',  'level',  'reject', 'layoff = NYC benefits startup shut down Jan 2025; HN = level.io IT monitoring'),
    ('loop',   'loop',   'reject', 'layoff = Loop (Austin, retail); HN = loop.com supply-chain payments (SF/Chicago)'),
    ('picnic', 'picnic', 'reject', 'layoff = Picnic Works (Seattle, food, shut down); HN = Picnic grocery delivery (Amsterdam)'),
    ('zepto',  'zepto',  'reject', 'layoff = Zepto quick commerce (Mumbai); HN = Zepto payments (Australia)'),
    -- M2 variants accepted (same company, team or legal name):
    ('rivian',     'rivianautomotive',              'accept', 'legal name; posts link to careers.rivian.com'),
    ('microsoft',  'microsoftai',                   'accept', 'Microsoft division'),
    ('microsoft',  'microsoftazuredata',            'accept', 'Microsoft team'),
    ('microsoft',  'microsoftresearch',             'accept', 'Microsoft division'),
    ('amazon',     'amazonbenchmarking',            'accept', 'Amazon team; links to amazon.jobs'),
    ('amazon',     'amazoneconomicdecisionscience', 'accept', 'Amazon team'),
    ('cloudflare', 'cloudflaredurableobjects',      'accept', 'Cloudflare product team'),
    ('intel',      'inteldevopspython',             'accept', 'Intel job; links to Intel Workday site'),
    ('oracle',     'oraclecloudvirtualmachineinfrastructure', 'accept', 'Oracle Cloud team'),
    ('cisco',      'ciscothousandeyes',             'accept', 'Cisco-owned business unit (judgement call)'),
    -- M2 variants rejected (recorded to show they were reviewed; they would not join anyway):
    ('eigenlabs',    'eigen',             'reject', 'layoff = EigenLayer crypto; HN Eigen = ed-tech AI products'),
    ('kraken',       'krakentech',        'reject', 'layoff = crypto exchange; HN = kraken.tech energy software'),
    ('alephalpha',   'aleph',             'reject', 'different company'),
    ('alephfarms',   'aleph',             'reject', 'different company'),
    ('beam',         'beamcloud',         'reject', 'beam.cloud is a YC cloud startup, not Beam Robotics'),
    ('blueorigin',   'blue',              'reject', 'HN Blue = AI startup (joinblueai.com)'),
    ('bolt',         'boltnewstackblitz', 'reject', 'layoff = Bolt payments; HN = StackBlitz Bolt.new'),
    ('hike',         'hikemedical',       'reject', 'layoff = Indian gaming/messaging company; HN = US medical startup'),
    ('level',        'level12',           'reject', 'different company'),
    ('loop',         'loopfinancial',     'reject', 'Toronto fintech, not the Austin retail company'),
    ('neofinancial', 'neo',               'reject', 'HN = Neo.Tax, not the Calgary fintech'),
    ('proofofplay',  'proof',             'reject', 'HN Proof = digital trust platform, not the game studio'),
    ('pumpfun',      'pump',              'reject', 'HN = Pump.co cloud-cost startup'),
    (NULL, NULL, NULL, NULL)
) AS v(layoff_key, hn_key, decision, note)
WHERE layoff_key IS NOT NULL;

DO $$
DECLARE bad text;
BEGIN   -- a typo in a decision must not be ignored silently
    SELECT string_agg(layoff_key || ' / ' || hn_key, ', ') INTO bad
    FROM decisions d
    WHERE NOT EXISTS (SELECT 1 FROM serve.layoff_companies_2025_26 l WHERE l.company_key = d.layoff_key)
       OR NOT EXISTS (SELECT 1 FROM clean.hn_postings p WHERE p.company_key = d.hn_key AND p.company_flag IS NULL);
    IF bad IS NOT NULL THEN RAISE EXCEPTION 'decision uses a key that does not exist: %', bad; END IF;
END $$;

-- UNIQUE on hn_company_key: one HN employer can never count for two layoff companies.
CREATE TABLE serve.hn_layoff_map (
    layoff_company_key text NOT NULL,
    hn_company_key     text NOT NULL UNIQUE,
    match_type         text NOT NULL CHECK (match_type IN ('exact_key', 'manual_variant')),
    note               text,
    PRIMARY KEY (layoff_company_key, hn_company_key)
);
INSERT INTO serve.hn_layoff_map
SELECT l.company_key, l.company_key, 'exact_key', NULL
FROM serve.layoff_companies_2025_26 l
WHERE EXISTS (SELECT 1 FROM clean.hn_postings p WHERE p.company_key = l.company_key AND p.company_flag IS NULL)
  AND NOT EXISTS (SELECT 1 FROM decisions d
                  WHERE d.layoff_key = l.company_key AND d.hn_key = l.company_key AND d.decision = 'reject')
UNION ALL
SELECT layoff_key, hn_key, 'manual_variant', note
FROM decisions WHERE decision = 'accept' AND layoff_key <> hn_key;

CREATE TABLE serve.hn_layoff_posts AS
SELECT p.post_id, m.layoff_company_key AS company_key, m.hn_company_key, m.match_type,
       l.company, p.company_raw AS hn_company_raw, p.role_title, p.ai_category,
       (p.posted_at AT TIME ZONE 'UTC')::date                      AS posted_date,
       l.first_layoff_date, l.last_layoff_date,
       (p.posted_at AT TIME ZONE 'UTC')::date - l.last_layoff_date AS days_after_last_layoff,
       (p.posted_at AT TIME ZONE 'UTC')::date > l.last_layoff_date AS after_last_layoff
FROM serve.hn_layoff_map m
JOIN serve.layoff_companies_2025_26 l ON l.company_key = m.layoff_company_key
JOIN clean.hn_postings p ON p.company_key = m.hn_company_key AND p.company_flag IS NULL;
ALTER TABLE serve.hn_layoff_posts ADD PRIMARY KEY (post_id);   -- fails if the join fans out

CREATE TABLE serve.q3_layoff_hiring AS
SELECT l.company_key, l.company, l.industry, l.stage, l.stage_group, l.country, l.shut_down,
       l.first_layoff_date, l.last_layoff_date, l.n_layoff_records, l.total_laid_off_reported,
       count(p.post_id)                                    AS hn_posts,
       count(p.post_id) FILTER (WHERE p.after_last_layoff) AS posts_after,
       count(p.post_id) FILTER (WHERE p.after_last_layoff AND p.ai_category = 'ai_role')     AS ai_role_posts_after,
       count(p.post_id) FILTER (WHERE p.after_last_layoff AND p.ai_category = 'ai_adjacent') AS ai_adjacent_posts_after,
       min(p.posted_date) FILTER (WHERE p.after_last_layoff AND p.ai_category = 'ai_role')   AS first_ai_role_post_after,
       -- FALSE: last layoff is on/after the newest HN post, so "after" was impossible to observe
       l.last_layoff_date < (SELECT max((posted_at AT TIME ZONE 'UTC')::date) FROM clean.hn_postings) AS has_followup
FROM serve.layoff_companies_2025_26 l
LEFT JOIN serve.hn_layoff_posts p ON p.company_key = l.company_key
GROUP BY l.company_key;
ALTER TABLE serve.q3_layoff_hiring ADD PRIMARY KEY (company_key);

DO $$
DECLARE n_lay int; n_out int; n_posts int; n_counted int; n_expected int;
BEGIN
    SELECT count(*) INTO n_lay FROM serve.layoff_companies_2025_26;
    SELECT count(*), sum(hn_posts) INTO n_out, n_counted FROM serve.q3_layoff_hiring;
    SELECT count(*) INTO n_posts FROM serve.hn_layoff_posts;
    SELECT count(*) INTO n_expected FROM clean.hn_postings
    WHERE company_flag IS NULL AND company_key IN (SELECT hn_company_key FROM serve.hn_layoff_map);
    IF n_lay <> 569 THEN RAISE EXCEPTION 'expected 569 layoff companies, found %', n_lay; END IF;
    IF n_out <> n_lay THEN RAISE EXCEPTION 'companies lost or repeated: % in, % out', n_lay, n_out; END IF;
    IF n_posts <> n_expected OR n_counted <> n_posts THEN
        RAISE EXCEPTION 'posts not reconciled: expected %, joined %, counted %', n_expected, n_posts, n_counted;
    END IF;
    RAISE NOTICE 'Join OK: % layoff companies kept, % matched HN posts, each counted once', n_out, n_posts;
END $$;

COMMIT;
