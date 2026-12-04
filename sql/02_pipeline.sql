-- Paste into a SQL transformation file inside Lakeflow ETL Pipeline.
-- The pipeline's default catalog/schema determine where these outputs are published.
-- Auto Loader tracks files it has already processed. Deliver new files under new names.
CREATE OR REFRESH STREAMING TABLE bronze_students AS
SELECT student_id, cohort, age_band, field, continued, revision,
       _metadata.file_name AS source_file
FROM STREAM read_files(
  '/Volumes/dbw_sales_iman01/education_sql_lab/incoming/students',
  format => 'csv', header => true,
  schema => 'student_id STRING, cohort STRING, age_band STRING, field STRING, continued STRING, revision STRING'
);

CREATE OR REFRESH STREAMING TABLE bronze_survey AS
SELECT student_id, outcome, result
FROM STREAM read_files(
  '/Volumes/dbw_sales_iman01/education_sql_lab/incoming/surveys',
  format => 'csv', header => true,
  schema => 'student_id STRING, outcome STRING, result STRING'
);

-- Keep malformed rows available for investigation.
CREATE OR REFRESH MATERIALIZED VIEW quarantine_students AS
SELECT * FROM bronze_students WHERE NOT (
student_id IS NOT NULL AND TRIM(student_id) <> ''
AND cohort IS NOT NULL AND cohort IN ('Domestic', 'International')
AND age_band IS NOT NULL AND age_band IN ('Under 25', '25+')
AND field IS NOT NULL AND TRIM(field) <> ''
AND (continued IS NULL OR continued IN ('', '0', '1'))
AND revision IS NOT NULL AND revision IN ('1', '2')
);

-- Collapse identical records. Rank by revision within each student.
-- Keep only a unique latest valid revision. Conflicts at that revision are excluded.
CREATE OR REFRESH MATERIALIZED VIEW silver_students AS
WITH dedup AS (
  SELECT DISTINCT student_id, cohort, age_band, field, continued, revision
  FROM bronze_students
  WHERE 
student_id IS NOT NULL AND TRIM(student_id) <> ''
AND cohort IS NOT NULL AND cohort IN ('Domestic', 'International')
AND age_band IS NOT NULL AND age_band IN ('Under 25', '25+')
AND field IS NOT NULL AND TRIM(field) <> ''
AND (continued IS NULL OR continued IN ('', '0', '1'))
AND revision IS NOT NULL AND revision IN ('1', '2')

), ranked AS (
  SELECT *, DENSE_RANK() OVER (PARTITION BY student_id ORDER BY revision DESC) AS priority
  FROM dedup
), latest AS (
  SELECT *, COUNT(*) OVER (PARTITION BY student_id) AS candidates
  FROM ranked WHERE priority = 1
)
SELECT student_id, cohort, age_band, field,
       CAST(NULLIF(continued, '') AS INTEGER) AS continued
FROM latest WHERE candidates = 1;

-- Match valid responses to students. Collapse duplicates per student and outcome.
-- Exclude conflicting answers so each join key contributes at most one response.
CREATE OR REFRESH MATERIALIZED VIEW silver_survey AS
SELECT r.student_id, r.outcome, MIN(CAST(r.result AS INTEGER)) AS result
FROM bronze_survey r
JOIN silver_students s ON r.student_id = s.student_id
WHERE r.outcome IN ('experience', 'employment') AND r.result IN ('0', '1')
GROUP BY r.student_id, r.outcome
HAVING COUNT(DISTINCT r.result) = 1;

-- Make one row per student and outcome before aggregating. A left join preserves nonrespondents.
-- COUNT(result) counts known outcomes. NULLIF protects against a zero denominator.
CREATE OR REFRESH MATERIALIZED VIEW gold_outcomes AS
WITH outcomes AS (
  SELECT 'continuation' AS outcome
  UNION ALL SELECT 'experience'
  UNION ALL SELECT 'employment'
), measures AS (
  SELECT o.outcome, s.cohort, s.age_band,
         CASE WHEN o.outcome = 'continuation' THEN s.continued
              ELSE r.result END AS result
  FROM silver_students s CROSS JOIN outcomes o
  LEFT JOIN silver_survey r ON r.student_id = s.student_id AND r.outcome = o.outcome
)
SELECT outcome, cohort, age_band, COUNT(*) AS eligible, COUNT(result) AS observed,
       SUM(CASE WHEN result = 1 THEN 1 ELSE 0 END) AS positive,
       100.0 * SUM(CASE WHEN result = 1 THEN 1 ELSE 0 END)
             / NULLIF(COUNT(result), 0) AS rate_pct
FROM measures GROUP BY outcome, cohort, age_band;

