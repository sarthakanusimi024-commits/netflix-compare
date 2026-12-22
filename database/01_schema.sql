
CREATE DATABASE IF NOT EXISTS netflix_db CHARACTER SET utf8mb4;
USE netflix_db;

DROP TABLE IF EXISTS netflix_raw;
CREATE TABLE netflix_raw (
    show_id       VARCHAR(10)  NOT NULL PRIMARY KEY,
    type          VARCHAR(10),
    title         VARCHAR(255),
    director      TEXT,
    `cast`        TEXT,
    country       TEXT,
    date_added    VARCHAR(30),         
    release_year  SMALLINT,
    rating        VARCHAR(15),
    duration      VARCHAR(15),
    listed_in     VARCHAR(255),
    description   TEXT
);
