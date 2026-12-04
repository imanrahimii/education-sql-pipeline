"""Execute the portable view queries with synthetic fixtures in SQLite."""
import csv
import re
import sqlite3
import unittest
from contextlib import closing
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "sql/02_pipeline.sql").read_text(encoding="utf-8")


def insert_csv(db, path, table, width):
    with path.open(newline="", encoding="utf-8") as source:
        rows = csv.reader(source)
        next(rows)
        placeholders = ", ".join("?" for _ in range(width))
        db.executemany(f"INSERT INTO {table} VALUES ({placeholders})", rows)


class PipelineTests(unittest.TestCase):
    def test_batch_checkpoints_and_duplicate_delivery(self):
        with closing(sqlite3.connect(":memory:")) as db:
            db.executescript("""
                CREATE TABLE bronze_students(student_id TEXT, cohort TEXT, age_band TEXT,
                    field TEXT, continued TEXT, revision TEXT);
                CREATE TABLE bronze_survey(student_id TEXT, outcome TEXT, result TEXT);
            """)
            views = re.findall(r"CREATE OR REFRESH MATERIALIZED VIEW (\w+) AS\s*(.*?);", SOURCE, re.S)
            self.assertEqual(len(views), 4)
            for name, query in views:
                db.execute(f"CREATE VIEW {name} AS {query}")

            first = ROOT / "data/students/students_batch_1.csv"
            second = ROOT / "data/students/students_batch_2.csv"
            insert_csv(db, ROOT / "data/surveys/survey.csv", "bronze_survey", 3)
            totals = "SELECT COUNT(*), COUNT(continued) FROM silver_students"
            for path, expected in [(first, 738), (second, 769), (second, 769)]:
                insert_csv(db, path, "bronze_students", 6)
                self.assertEqual(db.execute(totals).fetchone(), (800, expected))

            self.assertEqual(db.execute("SELECT COUNT(*) FROM quarantine_students").fetchone(), (1,))
            self.assertEqual(db.execute("""
                SELECT cohort, SUM(eligible), SUM(observed), SUM(positive)
                FROM gold_outcomes WHERE outcome = 'employment'
                GROUP BY cohort ORDER BY cohort
            """).fetchall(), [("Domestic", 400, 155, 118), ("International", 400, 119, 72)])
