# Netflix Compare

A small website to compare Netflix movies and TV shows, built from the public
`netflix_titles.csv` dataset. Python (Flask) backend, MySQL database, plain
HTML/CSS/JavaScript frontend with Chart.js.

**Features**
- Search-as-you-type for any title, then compare two titles side by side
  (type, year, rating, length, country, genres, cast, shared genres/countries)
- Dashboard charts: Movies vs TV Shows, titles added per year, top countries, top genres
- `database/queries.sql` holds 10 analysis queries (catalog split, genres, countries,
  time-to-Netflix lag, growth trends, top actors/directors, data-quality audit)

## Project structure

```
netflix-compare/
├── app.py                      Flask backend (API + serves the page)
├── load_data.py                one-time script: creates DB, loads CSV, builds views
├── config.py                   reads DB settings from .env
├── requirements.txt            Python packages
├── .env.example                copy to .env and add your MySQL password
├── data/netflix_titles.csv     dataset
├── database/
│   ├── 01_schema.sql           database + raw table
│   ├── 02_clean_and_views.sql  cleaned table + helper views
│   └── queries.sql             the 10 analysis queries (run in MySQL Workbench)
└── static/
    ├── index.html
    ├── style.css
    └── app.js
```

## Run it on your computer

**You need:** Python 3.10+, MySQL Server 8.0+ (running).

```bash
# 1. create and activate a virtual environment
python -m venv venv
venv\Scripts\activate            # Windows
source venv/bin/activate         # Mac / Linux

# 2. install packages
pip install -r requirements.txt

# 3. add your MySQL password
copy .env.example .env           # Windows   (Mac/Linux: cp .env.example .env)
# open .env and set DB_PASSWORD

# 4. create the database and load the data (once)
python load_data.py

# 5. start the website
python app.py
```

Open http://127.0.0.1:5000

## How the data is cleaned

- 14 empty extra columns in the CSV are ignored
- `date_added` is converted from text (" September 25, 2021") to a real date
- 3 rows had the runtime stored in the `rating` column; it is moved back to `duration`
- Comma-separated columns (country, genres, cast, director) are split into one row per
  value using helper views, so counts are per individual country/genre/person

## API

| Endpoint | Purpose |
|---|---|
| `GET /api/search?q=text` | up to 10 matching titles |
| `GET /api/compare?a=s1&b=s2` | full details for two `show_id`s |
| `GET /api/stats` | data for the dashboard charts |

## Troubleshooting

| Problem | Fix |
|---|---|
| `Access denied for user` | wrong `DB_PASSWORD` in `.env` |
| `Can't connect to MySQL server` | start the MySQL service |
| `ModuleNotFoundError` | activate the venv and run `pip install -r requirements.txt` |
| Charts do not show | you are offline (Chart.js loads from a CDN) |

## Data source

Netflix Movies and TV Shows dataset (Kaggle). Used here for learning purposes.
