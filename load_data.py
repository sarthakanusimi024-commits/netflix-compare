"""One-time setup: creates the database, loads the CSV, builds the clean table and views.

Run:  python load_data.py
Needs MySQL 8.0+ running and your password in the .env file.
"""
import csv
from pathlib import Path

import mysql.connector

from config import DB_CONFIG, DB_NAME

ROOT = Path(__file__).parent
CSV_FILE = ROOT / "data" / "netflix_titles.csv"


def run_sql_file(cursor, path):
    """Run every statement in a .sql file (lines starting with -- are skipped)."""
    text = path.read_text(encoding="utf-8")
    text = "\n".join(l for l in text.splitlines() if not l.strip().startswith("--"))
    for statement in text.split(";"):
        statement = statement.strip()
        if statement:
            cursor.execute(statement)


def clean(value):
    """Trim text; empty text becomes NULL (None)."""
    value = value.strip()
    return value if value else None


def read_rows():
    # The file is ISO-8859-1 (latin1). newline="" lets csv handle line breaks inside quotes.
    with open(CSV_FILE, encoding="iso-8859-1", newline="") as f:
        reader = csv.reader(f)
        next(reader)  # skip header
        for r in reader:
            if not r or not r[0].strip():
                continue
            r = r[:12]  # the file has 14 extra empty columns, ignore them
            row = [clean(v) for v in r]
            row[7] = int(row[7]) if row[7] else None  # release_year
            yield tuple(row)


def main():
    print("1/4 Creating database and raw table...")
    con = mysql.connector.connect(**DB_CONFIG, charset="utf8mb4")
    cur = con.cursor()
    run_sql_file(cur, ROOT / "database" / "01_schema.sql")
    con.commit()

    print("2/4 Loading CSV rows...")
    insert = """INSERT INTO netflix_raw
        (show_id, type, title, director, `cast`, country, date_added,
         release_year, rating, duration, listed_in, description)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)"""
    batch, total = [], 0
    for row in read_rows():
        batch.append(row)
        if len(batch) == 500:
            cur.executemany(insert, batch)
            total += len(batch)
            batch = []
    if batch:
        cur.executemany(insert, batch)
        total += len(batch)
    con.commit()
    print(f"    inserted {total} rows")

    print("3/4 Building clean table, numbers table and views...")
    run_sql_file(cur, ROOT / "database" / "02_clean_and_views.sql")
    con.commit()

    print("4/4 Checking...")
    cur.execute("SELECT COUNT(*) FROM netflix_clean")
    print("    netflix_clean rows:", cur.fetchone()[0])
    cur.execute("SELECT COUNT(*) FROM v_title_genre")
    print("    v_title_genre rows:", cur.fetchone()[0])
    cur.close()
    con.close()
    print("Done. Now run:  python app.py")


if __name__ == "__main__":
    main()
