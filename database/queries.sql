USE netflix_db;

/* =====================================================================
   PART B - THE 10 QUESTIONS
   ===================================================================== */

/* ---------------------------------------------------------------------
   Q1. Catalog split & ratings
   Logic: GROUP BY type; SUM(COUNT(*)) OVER () gives the grand total so
   the percentage needs no second query.
   Expected: Movie 6132 (69.61%), TV Show 2677 (30.39%)
   --------------------------------------------------------------------- */
SELECT type,
       COUNT(*)  AS titles,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_share
FROM netflix_clean
GROUP BY type
ORDER BY titles DESC;

-- Q1b. ratings inside each type (+ share of that type)
-- NULL ratings (7 titles) are shown as 'Unknown' instead of disappearing.
SELECT type,
       COALESCE(rating, 'Unknown')                                  AS rating,
       COUNT(*)                                                     AS titles,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY type), 2) AS pct_of_type
FROM netflix_clean
GROUP BY type, COALESCE(rating, 'Unknown')
ORDER BY type, titles DESC, rating;


/* ---------------------------------------------------------------------
   Q2. Peak release years
   Logic: SUM(type = 'Movie') works because a true comparison is 1 in MySQL.
   Tie-break (year DESC) keeps the result deterministic.
   Expected top 3: 2018 (1147 = 767 + 380), 2017 (1032), 2019 (1030)
   --------------------------------------------------------------------- */
SELECT release_year,
       COUNT(*)                 AS total_titles,
       SUM(type = 'Movie')      AS movies,
       SUM(type = 'TV Show')    AS tv_shows
FROM netflix_clean
GROUP BY release_year
ORDER BY total_titles DESC, release_year DESC
LIMIT 10;


/* ---------------------------------------------------------------------
   Q3. Top 10 individual countries
   Logic: v_title_country already has ONE ROW PER (title, country).
   Expected top 3: United States 3691, India 1046, United Kingdom 806
   --------------------------------------------------------------------- */
SELECT country,
       COUNT(*)              AS total_titles,
       SUM(type = 'Movie')   AS movies,
       SUM(type = 'TV Show') AS tv_shows
FROM v_title_country
GROUP BY country
ORDER BY total_titles DESC, country
LIMIT 10;


/* ---------------------------------------------------------------------
   Q4. Genres
   --------------------------------------------------------------------- */
-- Q4a. Top 10 genres overall
-- Expected top 3: International Movies 2752, Dramas 2428, Comedies 1674
SELECT genre, COUNT(*) AS titles
FROM v_title_genre
GROUP BY genre
ORDER BY titles DESC, genre
LIMIT 10;

-- Q4b. Single most common genre per type (RANK keeps ties, if any)
-- Expected: Movie -> International Movies (2752); TV Show -> International TV Shows (1351)
WITH g AS (
    SELECT type, genre, COUNT(*) AS titles FROM v_title_genre GROUP BY type, genre
), r AS (
    SELECT g.*, RANK() OVER (PARTITION BY type ORDER BY titles DESC) AS rk FROM g
)
SELECT type, genre, titles FROM r WHERE rk = 1;

-- Q4c. Same, but skipping Netflix's catch-all "International ..." label,
-- which says where a title is from rather than what it is.
-- Expected: Movie -> Dramas (2428); TV Show -> TV Dramas (763)
WITH g AS (
    SELECT type, genre, COUNT(*) AS titles
    FROM v_title_genre
    WHERE genre NOT LIKE 'International%'
    GROUP BY type, genre
), r AS (
    SELECT g.*, RANK() OVER (PARTITION BY type ORDER BY titles DESC) AS rk FROM g
)
SELECT type, genre, titles FROM r WHERE rk = 1;


/* ---------------------------------------------------------------------
   Q5. Extreme runtimes & seasons
   Logic: REGEXP keeps only well-formed values ('90 min' / '2 Seasons'),
   SUBSTRING_INDEX(duration,' ',1) takes the number, CAST makes it numeric.
   --------------------------------------------------------------------- */
-- Q5a. 5 longest movies. Expected: Black Mirror: Bandersnatch 312, Headspace... 273,
--      The School of Mischief 253, No Longer kids 237, Lock Your Girls In 233
SELECT title, release_year,
       CAST(SUBSTRING_INDEX(duration, ' ', 1) AS UNSIGNED) AS minutes
FROM netflix_clean
WHERE type = 'Movie' AND duration REGEXP '^[0-9]+ min$'
ORDER BY minutes DESC, title
LIMIT 5;

-- Q5b. 5 TV shows with most seasons.
-- Expected: Grey's Anatomy 17, NCIS 15, Supernatural 15, then a 3-way tie at 13.
-- 'Seasons?' also accepts the singular '1 Season'.
SELECT title, release_year,
       CAST(SUBSTRING_INDEX(duration, ' ', 1) AS UNSIGNED) AS seasons
FROM netflix_clean
WHERE type = 'TV Show' AND duration REGEXP '^[0-9]+ Seasons?$'
ORDER BY seasons DESC, title
LIMIT 5;

-- Q5c. Tie-aware version of 5b (returns 6 rows because of the 3-way tie at 13)
WITH s AS (
    SELECT title, CAST(SUBSTRING_INDEX(duration, ' ', 1) AS UNSIGNED) AS seasons
    FROM netflix_clean
    WHERE type = 'TV Show' AND duration REGEXP '^[0-9]+ Seasons?$'
), r AS (SELECT s.*, RANK() OVER (ORDER BY seasons DESC) AS rk FROM s)
SELECT title, seasons FROM r WHERE rk <= 5 ORDER BY seasons DESC, title;


/* ---------------------------------------------------------------------
   Q6. Time-to-Netflix lag
   Logic: date_added_dt was parsed once in netflix_clean (TRIM handles the
   leading spaces; the 10 NULL dates are skipped).
   lag = YEAR(date_added) - release_year.
   --------------------------------------------------------------------- */
-- Q6a. Average lag per type. Expected: Movie 5.73 (6132 titles), TV Show 2.30 (2667 titles)
SELECT type,
       COUNT(*)                                       AS titles_with_date,
       ROUND(AVG(YEAR(date_added_dt) - release_year), 2) AS avg_lag_years
FROM netflix_clean
WHERE date_added_dt IS NOT NULL
GROUP BY type;

-- Q6b. 10 longest waits. Expected #1: Pioneers: First Women Filmmakers* (93 years)
-- (ties exist at the 10th place, so release_year/title keep the order stable)
SELECT title, type, release_year, date_added_dt,
       YEAR(date_added_dt) - release_year AS lag_years
FROM netflix_clean
WHERE date_added_dt IS NOT NULL
ORDER BY lag_years DESC, release_year, title
LIMIT 10;


/* ---------------------------------------------------------------------
   Q7. Growth & seasonality
   --------------------------------------------------------------------- */
-- Q7a. Titles added per year + year-over-year % change.
-- LAG() looks at the previous row. The data has NO additions in 2022-2023,
-- so 2024 would otherwise be compared with 2021 and show a misleading -99.87%.
-- The CASE only computes % change when the previous row really is year-1.
WITH y AS (
    SELECT YEAR(date_added_dt) AS yr, COUNT(*) AS titles
    FROM netflix_clean
    WHERE date_added_dt IS NOT NULL
    GROUP BY YEAR(date_added_dt)
), z AS (
    SELECT yr, titles,
           LAG(yr)     OVER (ORDER BY yr) AS prev_yr,
           LAG(titles) OVER (ORDER BY yr) AS prev_titles
    FROM y
)
SELECT yr AS year_added, titles, prev_titles,
       CASE WHEN prev_yr = yr - 1
            THEN ROUND(100 * (titles - prev_titles) / prev_titles, 2) END AS yoy_pct_change
FROM z
ORDER BY yr;
-- Expected: 2019 = 2016 (+22.26%), 2020 = 1879 (-6.80%), 2021 = 1498 (-20.28%), 2024 = 2 (NULL)

-- Q7b. Month with most additions, all years pooled.
-- Expected: July (827) is #1, then December (813).
SELECT MONTH(date_added_dt)     AS month_no,
       MONTHNAME(date_added_dt) AS month_name,
       COUNT(*)                 AS titles_added
FROM netflix_clean
WHERE date_added_dt IS NOT NULL
GROUP BY MONTH(date_added_dt), MONTHNAME(date_added_dt)
ORDER BY titles_added DESC;


/* ---------------------------------------------------------------------
   Q8. Talent
   --------------------------------------------------------------------- */
-- Q8a. Top 10 actors in titles that list India among their countries.
-- Matches the exact country token 'India' (not LIKE '%India%').
-- Expected: Anupam Kher 40, Shah Rukh Khan 34, Naseeruddin Shah 31, ...
SELECT a.actor, COUNT(DISTINCT a.show_id) AS india_titles
FROM v_title_cast a
JOIN v_title_country c ON c.show_id = a.show_id AND c.country = 'India'
GROUP BY a.actor
ORDER BY india_titles DESC, a.actor
LIMIT 10;

-- Q8b. Top 5 directors who made BOTH Movies and TV Shows.
-- HAVING keeps directors with at least one of each.
-- Expected: Marcus Raboy 15+1, Anurag Kashyap 8+1, Quentin Tarantino 7+1,
--           Ryan Polito 7+1, Priyadarshan 6+1
SELECT director,
       SUM(type = 'Movie')   AS movies,
       SUM(type = 'TV Show') AS tv_shows,
       COUNT(*)              AS total
FROM v_title_director
GROUP BY director
HAVING movies > 0 AND tv_shows > 0
ORDER BY total DESC, director
LIMIT 5;


/* ---------------------------------------------------------------------
   Q9. Top 2 ratings for each of the top 5 countries
   Logic: top5 -> rating counts per country -> ROW_NUMBER per country ->
   keep rank 1 and 2. Percent share uses the country's TOTAL titles
   (including titles with no rating) as denominator.
   Expected: US  TV-MA 1101 (29.83%), R 660 (17.88%)
             India TV-14 572 (54.68%), TV-MA 266 (25.43%)
   --------------------------------------------------------------------- */
WITH top5 AS (
    SELECT country, COUNT(*) AS total_titles
    FROM v_title_country
    GROUP BY country
    ORDER BY total_titles DESC, country
    LIMIT 5
), rc AS (
    SELECT c.country, c.rating, COUNT(*) AS titles
    FROM v_title_country c
    JOIN top5 t ON t.country = c.country
    WHERE c.rating IS NOT NULL
    GROUP BY c.country, c.rating
), ranked AS (
    SELECT rc.country, rc.rating, rc.titles, t.total_titles,
           ROW_NUMBER() OVER (PARTITION BY rc.country ORDER BY rc.titles DESC, rc.rating) AS rating_rank
    FROM rc
    JOIN top5 t ON t.country = rc.country
)
SELECT country, rating_rank, rating, titles, total_titles,
       ROUND(100 * titles / total_titles, 2) AS pct_of_country_catalog
FROM ranked
WHERE rating_rank <= 2
ORDER BY total_titles DESC, country, rating_rank;


/* ---------------------------------------------------------------------
   Q10. DATA QUALITY AUDIT  (runs on netflix_raw so nothing is hidden)
   --------------------------------------------------------------------- */

-- Q10a. Duplicate titles, with enough columns to judge them.
-- same_key_rows counts rows that also share type + year + director:
-- if same_key_rows > 1 the rows are almost certainly true duplicates.
-- Expected: 6 rows - '15-Aug', '22-Jul', 'Feb-09', each appearing twice with
-- different show_ids but identical type/year/director/duration -> true duplicates.
-- (These odd titles look like text that Excel turned into dates.)
WITH t AS (
    SELECT show_id, title, type, director, country, release_year, date_added, rating, duration,
           COUNT(*) OVER (PARTITION BY LOWER(TRIM(title))) AS same_title_rows,
           COUNT(*) OVER (PARTITION BY LOWER(TRIM(title)), type, release_year,
                                       COALESCE(director, '')) AS same_key_rows
    FROM netflix_raw
)
SELECT t.*,
       CASE WHEN same_key_rows > 1 THEN 'LIKELY TRUE DUPLICATE'
            ELSE 'SAME TITLE, DIFFERENT TITLE (remake/other)' END AS verdict
FROM t
WHERE same_title_rows > 1
ORDER BY title, show_id;

-- Q10b. Added to Netflix in an earlier calendar year than the release year.
-- Expected: 14 rows (e.g. Hilda: released 2021, added Dec 14 2020).
-- Usually pre-releases / Netflix originals with a wrong year - not necessarily errors.
SELECT show_id, title, type, release_year, date_added,
       YEAR(date_added_dt) AS year_added,
       release_year - YEAR(date_added_dt) AS years_early
FROM netflix_clean
WHERE date_added_dt IS NOT NULL
  AND YEAR(date_added_dt) < release_year
ORDER BY years_early DESC, title;

-- Q10c. Missing / misplaced duration or rating.
-- Expected: 8 rows -> 3 Louis C.K. rows (runtime sitting in rating),
--           4 rows with no rating, 1 row with rating 'A' (Serena) not in the valid list.
SELECT show_id, title, type, rating, duration,
       CASE
         WHEN rating REGEXP '^[0-9]+ min$'                         THEN 'duration value stored in rating column'
         WHEN rating IS NULL                                       THEN 'rating missing'
         WHEN rating NOT IN ('G','PG','PG-13','R','NC-17','NR','UR',
                             'TV-Y','TV-Y7','TV-Y7-FV','TV-G','TV-PG','TV-14','TV-MA')
                                                                   THEN 'rating not a recognised value'
         WHEN duration IS NULL                                     THEN 'duration missing'
         WHEN type = 'Movie'   AND duration NOT REGEXP '^[0-9]+ min$'       THEN 'movie duration not in minutes'
         WHEN type = 'TV Show' AND duration NOT REGEXP '^[0-9]+ Seasons?$'  THEN 'tv duration not in seasons'
       END AS issue
FROM netflix_raw
WHERE rating IS NULL
   OR duration IS NULL
   OR rating REGEXP '^[0-9]+ min$'
   OR rating NOT IN ('G','PG','PG-13','R','NC-17','NR','UR',
                     'TV-Y','TV-Y7','TV-Y7-FV','TV-G','TV-PG','TV-14','TV-MA')
   OR (type = 'Movie'   AND duration NOT REGEXP '^[0-9]+ min$')
   OR (type = 'TV Show' AND duration NOT REGEXP '^[0-9]+ Seasons?$')
ORDER BY issue, title;

-- Q10d. Missing-value counts by type (+ an ALL row from WITH ROLLUP).
-- Expected: Movie  -> director 188, cast 475, country 440, date_added 0,  rating 2
--           TV Show-> director 2446, cast 350, country 391, date_added 10, rating 2
-- (rating is counted on the raw column; Q10c shows 3 more rows hiding a bad value there)
SELECT IF(GROUPING(type), 'ALL', type)              AS type,
       COUNT(*)                                     AS total_rows,
       SUM(director   IS NULL)                      AS missing_director,
       SUM(`cast`     IS NULL)                      AS missing_cast,
       SUM(country    IS NULL)                      AS missing_country,
       SUM(date_added IS NULL)                      AS missing_date_added,
       SUM(rating     IS NULL)                      AS missing_rating,
       ROUND(100 * SUM(director IS NULL) / COUNT(*), 1) AS pct_missing_director,
       ROUND(100 * SUM(country  IS NULL) / COUNT(*), 1) AS pct_missing_country
FROM netflix_raw
GROUP BY type WITH ROLLUP;

-- Q10e. One-screen summary of every check (handy for a dashboard / cron job)
SELECT 'duplicate title rows' AS check_name, COUNT(*) AS rows_flagged
FROM (SELECT LOWER(TRIM(title)) AS t FROM netflix_raw GROUP BY LOWER(TRIM(title)) HAVING COUNT(*) > 1) d
UNION ALL
SELECT 'added before release year', COUNT(*) FROM netflix_clean
 WHERE date_added_dt IS NOT NULL AND YEAR(date_added_dt) < release_year
UNION ALL
SELECT 'runtime stored in rating column', COUNT(*) FROM netflix_raw WHERE rating REGEXP '^[0-9]+ min$'
UNION ALL
SELECT 'rating missing or unrecognised', COUNT(*) FROM netflix_raw
 WHERE rating IS NULL OR (rating NOT REGEXP '^[0-9]+ min$' AND rating NOT IN
   ('G','PG','PG-13','R','NC-17','NR','UR','TV-Y','TV-Y7','TV-Y7-FV','TV-G','TV-PG','TV-14','TV-MA'))
UNION ALL
SELECT 'date_added missing', COUNT(*) FROM netflix_raw WHERE date_added IS NULL;
-- Note: the first line counts duplicated TITLES (3), not rows (6).
