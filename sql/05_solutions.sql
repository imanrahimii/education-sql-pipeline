USE CATALOG dbw_sales_iman01;
USE SCHEMA education_sql_lab;

-- A. HAVING filters grouped results.
SELECT student_id, COUNT(*) AS raw_rows
FROM bronze_students
WHERE student_id IS NOT NULL AND TRIM(student_id) <> ''
GROUP BY student_id HAVING COUNT(*) > 1
ORDER BY raw_rows DESC, student_id;

-- B. A window function labels each input row and preserves duplicates for inspection.
SELECT student_id, continued, revision, source_file,
       DENSE_RANK() OVER (PARTITION BY student_id ORDER BY CAST(revision AS INT) DESC) AS revision_rank
FROM bronze_students WHERE student_id = 'S0000'
ORDER BY revision_rank;

-- C. Response coverage and outcome rates answer different questions.
SELECT cohort, SUM(eligible) AS eligible, SUM(observed) AS respondents,
       SUM(positive) AS positive,
       ROUND(100.0 * SUM(observed) / NULLIF(SUM(eligible), 0), 2) AS response_pct,
       ROUND(100.0 * SUM(positive) / NULLIF(SUM(observed), 0), 2) AS outcome_pct
FROM gold_outcomes WHERE outcome = 'employment'
GROUP BY cohort ORDER BY cohort;

-- D. NOT EXISTS returns the raw records with no eligible match.
SELECT r.student_id, r.outcome
FROM bronze_survey AS r
WHERE NOT EXISTS (SELECT 1 FROM silver_students AS s WHERE s.student_id = r.student_id);

-- E. This is an unadjusted difference among survey respondents.
WITH rates AS (
  SELECT cohort, 100.0 * SUM(positive) / NULLIF(SUM(observed), 0) AS pct
  FROM gold_outcomes WHERE outcome = 'employment'
  GROUP BY cohort
)
SELECT ROUND(MAX(CASE WHEN cohort = 'Domestic' THEN pct END)
           - MAX(CASE WHEN cohort = 'International' THEN pct END), 2) AS gap_pp
FROM rates;
