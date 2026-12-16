-- SQLite 3.35+. The source lists 00:15 through 23:45, then 00:00 on each date.
-- Treat the labels as interval ends. Assign the last row to 23:45–24:00.
CREATE TABLE meter (
    start_at TEXT PRIMARY KEY, day TEXT NOT NULL, weekday TEXT NOT NULL,
    day_type TEXT NOT NULL, load_label TEXT NOT NULL, wh INTEGER NOT NULL CHECK(wh>=0),
    kw REAL GENERATED ALWAYS AS (wh/250.0) STORED
);
WITH parsed AS (
    SELECT substr(stamp,7,4)||'-'||substr(stamp,4,2)||'-'||substr(stamp,1,2) AS d,
           CASE WHEN seconds=0 THEN 86400 ELSE seconds END - 900 AS offset_sec,
           *
    FROM raw
)
INSERT INTO meter(start_at,day,weekday,day_type,load_label,wh)
SELECT datetime(d,'+'||offset_sec||' seconds'),d,weekday,day_type,load_label,
       CAST(round(kwh*1000) AS INTEGER)
FROM parsed;
CREATE INDEX by_date ON meter(day);
CREATE TABLE limits(cap_kw INTEGER PRIMARY KEY);
INSERT INTO limits VALUES (400),(450),(500),(550),(600);

-- Detect runs over each threshold across midnight. A below-limit interval
-- starts a gap, so its successor is counted as a new event.
CREATE VIEW excursions AS
WITH above AS (
    SELECT start_at,day,day_type,kw,cap_kw,wh-250*cap_kw AS excess_wh,
           LAG(start_at) OVER (PARTITION BY cap_kw ORDER BY start_at) AS prev
    FROM meter JOIN limits ON kw>cap_kw
), marked AS (
    SELECT *,CASE WHEN datetime(prev,'+15 minutes')=start_at THEN 0 ELSE 1 END AS is_start
    FROM above
)
SELECT *,SUM(is_start) OVER (PARTITION BY cap_kw ORDER BY start_at) AS event_id
FROM marked;

CREATE VIEW events AS
SELECT cap_kw,event_id,MIN(start_at) AS begins,datetime(MAX(start_at),'+15 minutes') AS ends,
       COUNT(*)*15 AS minutes, MAX(kw) AS peak_kw,SUM(excess_wh)/1000.0 AS excess_kwh
FROM excursions GROUP BY cap_kw,event_id;

CREATE VIEW daily AS
SELECT day,weekday,day_type,SUM(wh)/1000.0 AS kwh,MAX(kw) AS peak_kw,
       ROUND(100.0*AVG(kw)/NULLIF(MAX(kw),0),2) AS load_factor_pct
FROM meter GROUP BY day,weekday,day_type;

-- Each row is an hour starting on the displayed clock hour.
CREATE VIEW hourly AS
SELECT day,weekday,day_type,substr(start_at,12,2) AS hr,SUM(wh) AS wh,
       MAX(kw) AS peak_kw
FROM meter GROUP BY day,weekday,day_type,hr;
