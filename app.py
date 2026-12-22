"""Netflix Compare - Flask backend. Run:  python app.py  then open http://127.0.0.1:5000"""
import mysql.connector
from flask import Flask, jsonify, request

from config import DB_CONFIG, DB_NAME

app = Flask(__name__, static_folder="static", static_url_path="/static")


def query(sql, params=()):
    """Run a SELECT and return a list of dicts. Always pass user input via params (%s)."""
    con = mysql.connector.connect(**DB_CONFIG, database=DB_NAME, charset="utf8mb4")
    try:
        cur = con.cursor(dictionary=True)
        cur.execute(sql, params)
        return cur.fetchall()
    finally:
        con.close()


@app.get("/")
def home():
    return app.send_static_file("index.html")


@app.get("/api/search")
def search():
    """Autocomplete: titles containing the typed text."""
    q = request.args.get("q", "").strip()
    if len(q) < 2:
        return jsonify([])
    rows = query(
        """SELECT show_id, title, type, release_year
           FROM netflix_clean
           WHERE title LIKE %s
           ORDER BY title
           LIMIT 10""",
        (f"%{q}%",),
    )
    return jsonify(rows)


COMPARE_SQL = """SELECT show_id, title, type, release_year, rating, duration,
                        country, listed_in, director, `cast`, description,
                        DATE_FORMAT(date_added_dt, '%%d %%b %%Y') AS date_added
                 FROM netflix_clean
                 WHERE show_id = %s"""


@app.get("/api/compare")
def compare():
    """Full details of two titles (?a=s1&b=s2)."""
    a = query(COMPARE_SQL, (request.args.get("a", ""),))
    b = query(COMPARE_SQL, (request.args.get("b", ""),))
    if not a or not b:
        return jsonify({"error": "title not found"}), 404
    return jsonify({"a": a[0], "b": b[0]})


@app.get("/api/stats")
def stats():
    """Numbers for the dashboard charts."""
    return jsonify(
        {
            "types": query("SELECT type, COUNT(*) AS titles FROM netflix_clean GROUP BY type"),
            "countries": query(
                """SELECT country, COUNT(*) AS titles FROM v_title_country
                   GROUP BY country ORDER BY titles DESC, country LIMIT 10"""
            ),
            "genres": query(
                """SELECT genre, COUNT(*) AS titles FROM v_title_genre
                   GROUP BY genre ORDER BY titles DESC, genre LIMIT 10"""
            ),
            "years": query(
                """SELECT YEAR(date_added_dt) AS year, COUNT(*) AS titles
                   FROM netflix_clean WHERE date_added_dt IS NOT NULL
                   GROUP BY YEAR(date_added_dt) ORDER BY year"""
            ),
        }
    )


if __name__ == "__main__":
    app.run(debug=True)
