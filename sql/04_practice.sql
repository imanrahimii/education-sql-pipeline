-- Run these prompts one at a time. Fill in each TODO before running its query.
USE CATALOG dbw_sales_iman01;
USE SCHEMA education_sql_lab;

-- A. GROUP BY + HAVING. Which student IDs occur more than once in Bronze?
-- TODO: Add a HAVING clause so only IDs with more than one row are returned.
SELECT student_id, COUNT(*) AS raw_rows
FROM bronze_students
WHERE student_id IS NOT NULL AND TRIM(student_id) <> ''
GROUP BY student_id
ORDER BY raw_rows DESC, student_id;

-- B. Window function. Trace a real corrected student from the supplied data.
-- TODO: Add DENSE_RANK over student_id, highest revision first.
SELECT student_id, continued, revision, source_file
FROM bronze_students
WHERE student_id = 'S0000'
ORDER BY revision DESC;

-- C. Denominators. Report employment response rate and employment outcome rate.
-- TODO: Add the percentages using SUM(observed)/SUM(eligible)
-- and SUM(positive)/SUM(observed). Multiply by 100 and guard zero denominators.
SELECT cohort, SUM(eligible), SUM(observed), SUM(positive)
FROM gold_outcomes WHERE outcome = 'employment'
GROUP BY cohort;

-- D. Anti join. Find raw survey rows whose student ID is missing from Silver.
-- TODO: Add a NOT EXISTS subquery matching student_id in silver_students.
SELECT r.student_id, r.outcome
FROM bronze_survey AS r;

-- E. Optional. Calculate the domestic minus international employment gap in
-- percentage points using a grouped CTE and conditional aggregation.
