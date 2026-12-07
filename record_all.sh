#!/usr/bin/env bash
# record_all.sh - one script for the whole video walkthrough (Team 2, AI Job Market).
#
# Run in Git Bash with the window maximized and a large font:
#     bash record_all.sh             everything, in order
#     bash record_all.sh join        one segment only: salary | hn | layoffs | join  (for retakes)
#
# Each screen has an ID in its title (S1, H2, L3, J4 ...) that matches the narration notes.
# Read the note for that ID, then press Enter for the next screen.
# Everything here can be rerun. Nothing is deleted except tables the pipelines rebuild themselves.
export MSYS_NO_PATHCONV=1
set -u

JOIN_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE="${REPOS_DIR:-$HOME/dfp/Data Engineering}"   # folder holding the three cloned team repos
HN_DIR="$BASE/95815_AI_Job_market_HackerNews_final"
LAY_DIR="$BASE/95815_AI_Job_market"

B=$'\033[1m'; Y=$'\033[1;33m'; DIM=$'\033[2m'; N=$'\033[0m'
COLS=$(tput cols 2>/dev/null || echo 160)

fit()   { cut -c1-$((COLS - 1)); }                       # no wrapped lines on screen
hl()    { sed -E "s/^.*($1).*$/${Y}&${N}/"; }            # highlight lines matching a pattern
stage() { clear; printf '\n%s=== %s  %s ===%s\n\n' "$B" "$1" "$2" "$N"; }
cmd()   { printf '%s$ %s%s\n' "$DIM" "$*" "$N"; }
pause() { echo; read -r -p "   [Enter for the next screen]" _ || true; }
open()  {                                                # open a URL or a file in its default app
    [ "${NOOPEN:-0}" = 1 ] && { echo "   (would open: $1)"; return; }
    case "$1" in http*) cmd.exe /c start "" "$1" ;; *) cmd.exe /c start "" "$(cygpath -w "$1")" ;; esac
}
de()    { docker exec -i de-postgres psql -U postgres -d ai_jobs -P pager=off "$@"; }
# print one labelled section (V3, E2, S3 ...) from the Layoffs example scripts
section() { awk -v s="$1" '/^=+$/ {next} /^ (V|E|S)[0-9]+[a-z]?[.] / || /BEFORE \/ AFTER/ { on = ($0 ~ "^ " s "[.] ") } on'; }

need() {
    for c in "$@"; do
        docker ps --format '{{.Names}}' | grep -qx "$c" || docker start "$c" >/dev/null 2>&1 || {
            echo "Container $c is not available. Open Docker Desktop and try again."; exit 1; }
    done
    for i in $(seq 1 30); do de -Atc "select 1" >/dev/null 2>&1 && return; sleep 1; done
    echo "PostgreSQL in de-postgres did not answer."; exit 1
}

# ------------------------------------------------------------------ opener / closer
seg_open() {
    stage O1 "AI JOB MARKET  Team 2  pipeline walkthrough"
    # pipeline map: every number is counted from the databases when this screen loads
    local q='psql -U postgres -d ai_jobs -Atc' s h l j n
    s=$(docker exec de-postgres $q "SELECT concat_ws('|', (SELECT to_char(count(*),'FM9,999') FROM m2_ai_salaries.raw_jobs),
          (SELECT to_char(count(*),'FM9,999') FROM m2_ai_salaries.cleaned_jobs), (SELECT to_char(count(*),'FM9,999') FROM m3_ai_salaries.country_summary),
          (SELECT to_char(count(*),'FM9,999') FROM m3_ai_salaries.us_city_summary))")
    h=$(docker exec hn-postgres $q "SELECT concat_ws('|', (SELECT to_char(raw_posts::int,'FM9,999') FROM staging.hn_counts),
          (SELECT to_char(count(*),'FM9,999') FROM clean.hn_postings), (SELECT to_char(count(*),'FM9,999') FROM serve.hn_company_summary))")
    l=$(docker exec de-postgres $q "SELECT concat_ws('|', (SELECT to_char(count(*),'FM9,999') FROM raw.layoffs),
          (SELECT to_char(count(*),'FM9,999') FROM clean.layoffs), (SELECT to_char(count(*),'FM9,999') FROM serve.layoff_companies_2025_26))")
    j=$(docker exec de-postgres $q "SELECT concat_ws('|', to_char(count(*) FILTER (WHERE hn_posts > 0),'FM9,999'),
          to_char(count(*) FILTER (WHERE ai_role_posts_after > 0),'FM9,999')) FROM serve.q3_layoff_hiring")
    n() { echo "$1" | cut -d'|' -f"$2"; }
    local top='  +-------------------+   +-------+     +-------+     +----------------------------+'
    local row='  | %-17s |-->| %5s |---->| %5s |---->| %-26s |%s
'
    local jb='+------------------------+'
    echo  '   SOURCE                   RAW           CLEAN         SERVE'
    echo  "$top"
    printf "$row" 'Salaries     CSV'  "$(n "$s" 1)" "$(n "$s" 2)" "$(n "$s" 3) countries, $(n "$s" 4) US cities" ''
    echo  "$top"
    printf "$row" 'Hacker News  JSON' "$(n "$h" 1)" "$(n "$h" 2)" "$(n "$h" 3) companies" '--+'
    echo  "$top  |   $jb"
    printf "%-${#top}s  +-->| %-22s |
" '                          (MongoDB)' 'JOIN  (Question 3)'
    printf '%s  |   | %-22s |
' "$top" "$(n "$j" 1) found on HN"
    printf "$row" 'Layoffs      CSV'  "$(n "$l" 1)" "$(n "$l" 2)" "$(n "$l" 3) companies" "$(printf -- '--+   | %-22s |' "$(n "$j" 2) AI role after layoff")"
    echo  "$top      $jb"
    echo
    cmd "docker ps"
    docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
    pause
}
seg_close() {
    stage C1 "END  all four pipelines shown: raw -> clean -> serving, with their checks"
    de -c "SELECT table_schema AS schema, count(*) AS tables_and_views FROM information_schema.tables
           WHERE table_schema IN ('raw','staging','clean','serve','m2_ai_salaries','m3_ai_salaries')
           GROUP BY 1 ORDER BY 1;"
    pause
}

# ------------------------------------------------------------------ SALARIES (Tina's dataset)
seg_salary() {
    stage S1 "SALARIES  raw data: original records, every source column stored as text"
    de -c "SELECT job_id, job_title, annual_salary_usd, salary_min_usd, salary_max_usd, city, country
           FROM m2_ai_salaries.raw_jobs ORDER BY source_row LIMIT 5;" | fit
    de -c "SELECT column_name, data_type FROM information_schema.columns
           WHERE table_schema = 'm2_ai_salaries' AND table_name = 'raw_jobs'
             AND column_name IN ('job_id','annual_salary_usd','salary_min_usd','salary_max_usd','country');" | fit
    pause

    stage S2 "SALARIES  script running: build the analysis views, then counts at each stage"
    cmd "psql -f sql/03_m3_salary_views.sql"
    de -q -f /salaries/sql/03_m3_salary_views.sql 2>&1 | grep -v NOTICE | fit
    pause

    stage S3 "SALARIES  quality issue: salary outside its own range (kept and flagged, not replaced)"
    de -c "SELECT job_id, annual_salary_usd, salary_min_usd, salary_max_usd,
                  salary_range_consistent, annual_salary_usd_validated
           FROM m2_ai_salaries.cleaned_jobs WHERE job_id = 'AIJOB0003';" | fit
    pause

    stage S4 "SALARIES  serving: median salary by country"
    de -c "SELECT country_name, n, median_salary_usd FROM m3_ai_salaries.country_summary
           ORDER BY median_salary_usd DESC, country_name;" | fit
    pause

    stage S5 "SALARIES  serving: median salary by U.S. city"
    de -c "SELECT city, n, median_salary_usd FROM m3_ai_salaries.us_city_summary
           ORDER BY median_salary_usd DESC, city;" | fit
    pause

    stage S6 "SALARIES  effect of the range filter on the U.S. median"
    de -c "SELECT n_all AS all_us_records, median_salary_usd_all AS all_us_median,
                  n_range_consistent AS eligible_us_records,
                  median_salary_usd_range_consistent AS eligible_us_median, excluded_n
           FROM m3_ai_salaries.country_sensitivity WHERE country_iso2 = 'US';" | fit
    pause
}

# ------------------------------------------------------------------ HACKER NEWS
seg_hn() {
    need hn-postgres hn-mongo
    stage H1 "HACKER NEWS  the source (opens in your browser: scroll past 2-3 job posts, then come back)"
    echo "   https://news.ycombinator.com/submitted?id=whoishiring"
    open "https://news.ycombinator.com/submitted?id=whoishiring"
    pause

    stage H2 "HACKER NEWS  quality log written by the flattening script"
    sed -n '4,8p;22,57p' "$HN_DIR/quality/hn_quality_log.md" | hl 'missing:salary|salary:implausible|job_seeker|company:normalized' | fit
    pause

    # H3-H7: the HN repo's own demo. It shows five screens (1 PIPELINE, 2 RAW, 3 STAGING,
    # 4 CLEAN, 5 SERVING) and waits for Enter after the first four.
    ( cd "$HN_DIR" && bash video_demo.sh )
    pause

    stage H8 "HACKER NEWS  Question 1 charts (two images open: show each, then come back)"
    open "$HN_DIR/charts/q1_skills_by_role_heatmap.png"
    open "$HN_DIR/charts/q1_ai_role_skill_change.png"
    pause
}

# ------------------------------------------------------------------ LAYOFFS
seg_layoffs() {
    stage L0 "LAYOFFS  the source (opens in your browser: show the Kaggle page, then come back)"
    echo "   https://www.kaggle.com/datasets/swaptr/layoffs-2022"
    open "https://www.kaggle.com/datasets/swaptr/layoffs-2022"
    pause

    stage L1 "LAYOFFS  raw file, then the load script running"
    cmd "head -3 layoffs.csv"
    head -3 "$LAY_DIR/layoffs.csv" | fit
    echo
    cmd "psql -f sql/01_raw.sql"
    de -f /layoffs/sql/01_raw.sql 2>&1 | grep -v -E "already exists|^(CREATE|DROP)" | hl 'raw.layoffs loaded' | fit
    pause

    stage L2 "LAYOFFS  quality issues found by profiling"
    de -f /layoffs/sql/04_verify_and_examples.sql 2>/dev/null > /tmp/_lay04.txt
    for s in V3 E2 E7 E10; do section "$s" < /tmp/_lay04.txt | grep -v '^$' | fit; echo; done
    pause

    stage L3 "LAYOFFS  clean script running (one transaction, raw = clean + rejected)"
    cmd "psql -f sql/03_clean.sql"
    de -f /layoffs/sql/03_clean.sql 2>&1 | grep -v -E "already exists|does not exist" | hl 'Reconciled' | fit
    pause

    stage L4 "LAYOFFS  clean table structure: real types, key, constraints"
    cmd "\\d clean.layoffs"
    de -c '\d clean.layoffs' | fit
    pause

    stage L5 "LAYOFFS  serving script running: one row per company"
    cmd "psql -f sql/05_serve.sql"
    de -f /layoffs/sql/05_serve.sql 2>&1 | grep -v -E "already exists|does not exist" | hl 'Serving table' | fit
    de -f /layoffs/sql/06_serve_examples.sql 2>/dev/null > /tmp/_lay06.txt
    echo; section S1 < /tmp/_lay06.txt | grep -v '^$' | fit
    pause

    stage L6 "LAYOFFS  grain change: Amazon's 14 layoff events become 1 company row"
    section S3 < /tmp/_lay06.txt | grep -v '^$' | fit
    pause

    stage L7 "LAYOFFS  charts drawn from the serving views (two images open, then come back)"
    cmd "python analysis/layoffs_charts.py"
    ( cd "$LAY_DIR" && .venv/Scripts/python analysis/layoffs_charts.py 2>&1 | sed 's/^/   /' )
    open "$LAY_DIR/figures/layoffs_by_stage_2025_26.png"
    open "$LAY_DIR/figures/layoffs_by_industry_2025_26.png"
    pause
}

# ------------------------------------------------------------------ HN x LAYOFFS JOIN (Question 3)
seg_join() {
    docker cp "$(cygpath -w "$JOIN_DIR/sql")" de-postgres:/join/ >/dev/null 2>&1 || true
    de -f /join/sql/01_match_check.sql 2>/dev/null > /tmp/_match.txt

    stage J1 "JOIN  quality issue: same key, different company (exact matches listed for review)"
    cmd "psql -f sql/01_match_check.sql"
    awk '/^=== M2/ {exit} NR > 2' /tmp/_match.txt | cut -c1-118 | hl '^ clear ' | fit
    pause

    stage J2 "JOIN  name variants the key misses (none join unless accepted by hand)"
    awk '/^=== M2/ {on = 1} on' /tmp/_match.txt | cut -c1-150 | hl 'rivianautomotive|krakentech' | fit
    pause

    stage J3 "JOIN  recorded decisions, then the join script running"
    cmd "grep the decisions block of sql/02_join.sql"
    grep -E "^    \('(clear|zepto|rivian|kraken|cisco)'" "$JOIN_DIR/sql/02_join.sql" | fit
    echo "    ... 29 decisions in total, each with a reason"
    echo
    cmd "psql -f sql/02_join.sql"
    de -f /join/sql/02_join.sql 2>&1 | grep -v -E "does not exist" | hl 'Join OK' | fit
    pause

    stage J4 "JOIN  the joined table: structure and sample rows"
    de -c '\d serve.q3_layoff_hiring' | grep -v -E "^Indexes|PRIMARY KEY" | fit
    de -c "SELECT company, last_layoff_date, hn_posts, posts_after, ai_role_posts_after
           FROM serve.q3_layoff_hiring WHERE hn_posts > 0
           ORDER BY hn_posts DESC, company LIMIT 5;" | fit
    pause

    de -f /join/sql/03_q3_results.sql 2>/dev/null > /tmp/_q3.txt
    stage J5 "JOIN  query results: the funnel and the six companies"
    cmd "psql -f sql/03_q3_results.sql"
    awk '/^=== J1/ {on = 1} /^=== J2/ {on = 0} /^=== J3/ {on = 1} /^=== J4/ {on = 0} on' /tmp/_q3.txt | fit
    echo "=== the posts behind those six, for checking ==="
    de -c "SELECT company, last_layoff_date, posted_date, left(role_title, 45) AS role_title,
                  'news.ycombinator.com/item?id=' || post_id AS link
           FROM serve.hn_layoff_posts WHERE after_last_layoff AND ai_category = 'ai_role'
           ORDER BY company, posted_date;" | fit
    pause
}

# ------------------------------------------------------------------ main
need de-postgres
case "${1:-all}" in
    all)     seg_open; seg_salary; seg_hn; seg_layoffs; seg_join; seg_close ;;
    salary)  seg_salary ;;
    hn)      seg_hn ;;
    layoffs) seg_layoffs ;;
    join)    seg_join ;;
    intro)   need hn-postgres hn-mongo; seg_open ;;
    outro)   seg_close ;;
    *) echo "usage: bash record_all.sh [all|intro|salary|hn|layoffs|join|outro]"; exit 1 ;;
esac
clear; echo; echo "   Done. Stop the recording."
