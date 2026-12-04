-- Run in a SQL notebook or SQL editor after each completed update.
USE CATALOG dbw_sales_iman01;
USE SCHEMA education_sql_lab;

-- Compare raw file-level counts. A rerun with no new files should keep these counts.
SELECT source_file, COUNT(*) AS raw_rows
FROM bronze_students
GROUP BY source_file
ORDER BY source_file;

-- One row per eligible student. COUNT(column) skips unknown (NULL) values.
SELECT COUNT(*) AS eligible, COUNT(continued) AS known,
       COUNT(*) - COUNT(continued) AS unknown
FROM silver_students;

-- Compare cohorts. Add the counts across age bands before dividing.
SELECT cohort, SUM(eligible) AS eligible, SUM(observed) AS known,
       SUM(positive) AS continued,
       ROUND(100.0 * SUM(positive) / NULLIF(SUM(observed), 0), 2) AS continuation_pct
FROM gold_outcomes
WHERE outcome = 'continuation'
GROUP BY cohort
ORDER BY cohort;
