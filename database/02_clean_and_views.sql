
DROP TABLE IF EXISTS netflix_clean;
CREATE TABLE netflix_clean AS
SELECT  show_id, type, title, director, `cast`, country,
        STR_TO_DATE(date_added, '%M %e, %Y')                     AS date_added_dt,
        release_year,
        CASE WHEN rating LIKE '% min' THEN NULL ELSE rating END  AS rating,
        CASE WHEN duration IS NULL AND rating LIKE '% min'
             THEN rating ELSE duration END                       AS duration,
        listed_in, description
FROM netflix_raw;

ALTER TABLE netflix_clean ADD PRIMARY KEY (show_id);

DROP TABLE IF EXISTS numbers;
CREATE TABLE numbers (n INT PRIMARY KEY);
INSERT INTO numbers
WITH RECURSIVE seq AS (SELECT 1 AS n UNION ALL SELECT n + 1 FROM seq WHERE n < 60)
SELECT n FROM seq;


CREATE OR REPLACE VIEW v_title_country AS
SELECT DISTINCT show_id, type, rating, country
FROM (
    SELECT c.show_id, c.type, c.rating,
           TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(c.country, ',', n.n), ',', -1)) AS country
    FROM netflix_clean c
    JOIN numbers n
      ON n.n <= 1 + CHAR_LENGTH(c.country) - CHAR_LENGTH(REPLACE(c.country, ',', ''))
    WHERE c.country IS NOT NULL
) s
WHERE country <> '';

CREATE OR REPLACE VIEW v_title_genre AS
SELECT DISTINCT show_id, type, genre
FROM (
    SELECT show_id, type,
           CASE
             WHEN type = 'Movie'   AND g = 'Drama'    THEN 'Dramas'
             WHEN type = 'Movie'   AND g = 'Romance'  THEN 'Romantic Movies'
             WHEN type = 'Movie'   AND g = 'Thriller' THEN 'Thrillers'
             WHEN type = 'TV Show' AND g = 'Action'   THEN 'TV Action & Adventure'
             WHEN type = 'TV Show' AND g = 'Horror'   THEN 'TV Horror'
             WHEN type = 'TV Show' AND g = 'Sci-fi'   THEN 'TV Sci-Fi & Fantasy'
             ELSE g
           END AS genre
    FROM (
        SELECT c.show_id, c.type,
               TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(c.listed_in, ',', n.n), ',', -1)) AS g
        FROM netflix_clean c
        JOIN numbers n
          ON n.n <= 1 + CHAR_LENGTH(c.listed_in) - CHAR_LENGTH(REPLACE(c.listed_in, ',', ''))
        WHERE c.listed_in IS NOT NULL
    ) a
    WHERE g <> ''
) b;

CREATE OR REPLACE VIEW v_title_cast AS
SELECT DISTINCT show_id, type, actor
FROM (
    SELECT c.show_id, c.type,
           TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(c.`cast`, ',', n.n), ',', -1)) AS actor
    FROM netflix_clean c
    JOIN numbers n
      ON n.n <= 1 + CHAR_LENGTH(c.`cast`) - CHAR_LENGTH(REPLACE(c.`cast`, ',', ''))
    WHERE c.`cast` IS NOT NULL
) s
WHERE actor <> '';

CREATE OR REPLACE VIEW v_title_director AS
SELECT DISTINCT show_id, type, director
FROM (
    SELECT c.show_id, c.type,
           TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(c.director, ',', n.n), ',', -1)) AS director
    FROM netflix_clean c
    JOIN numbers n
      ON n.n <= 1 + CHAR_LENGTH(c.director) - CHAR_LENGTH(REPLACE(c.director, ',', ''))
    WHERE c.director IS NOT NULL
) s
WHERE director <> '';
