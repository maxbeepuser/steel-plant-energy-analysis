-- 01 overview
SELECT COUNT(*) AS readings,COUNT(DISTINCT day) AS days,SUM(wh)/1000000.0 AS mwh,
       ROUND(AVG(kw),2) AS mean_kw,MAX(kw) AS peak_kw,
       ROUND(100.0*AVG(kw)/MAX(kw),2) AS load_factor_pct
FROM meter;

-- 02 monthly
-- Compare daily averages to remove the effect of unequal month lengths.
WITH m AS (
    SELECT substr(day,1,7) AS month,COUNT(*) AS days,SUM(kwh)/1000 AS mwh,
           AVG(kwh) AS daily_kwh,MAX(peak_kw) AS peak_kw
    FROM daily GROUP BY 1
)
SELECT month,days,ROUND(mwh,3) AS mwh,ROUND(daily_kwh,1) AS avg_kwh_day,peak_kw,
       ROUND(100*(daily_kwh/LAG(daily_kwh) OVER (ORDER BY month)-1),2) AS daily_change_pct
FROM m ORDER BY month;

-- 03 weekday
SELECT weekday,COUNT(*) AS days,ROUND(AVG(kwh),1) AS avg_kwh_day,
       ROUND(AVG(load_factor_pct),2) AS avg_daily_load_factor_pct,MAX(peak_kw) AS peak_kw
FROM daily GROUP BY weekday ORDER BY avg_kwh_day DESC;

-- 04 profile
-- Wh per one-hour period / 1000 gives mean kW for that hour.
SELECT day_type,hr,ROUND(AVG(wh)/1000,2) AS mean_kw,MAX(peak_kw) AS peak_kw
FROM hourly GROUP BY day_type,hr ORDER BY day_type,hr;

-- 05 labels
-- The source's load labels are categories, not measured maximums.
SELECT load_label,COUNT(*) AS readings,ROUND(AVG(kw),2) AS mean_kw,MAX(kw) AS peak_kw,
       ROUND(100.0*SUM(wh)/SUM(SUM(wh)) OVER (),2) AS energy_share_pct,
       SUM(kw>500) AS above_500
FROM meter GROUP BY load_label ORDER BY mean_kw DESC;

-- 06 peaks
WITH ranked AS (
    SELECT start_at,weekday,load_label,kw,ROW_NUMBER() OVER (
        PARTITION BY substr(day,1,7) ORDER BY kw DESC,start_at) AS position
    FROM meter
)
SELECT * FROM ranked WHERE position<=3 ORDER BY start_at;

-- 07 scenarios
-- The area above each cap is energy that would have to move or be curtailed.
SELECT l.cap_kw,COUNT(e.event_id) AS events,COALESCE(SUM(minutes),0)/60.0 AS hours,
       COALESCE(MAX(minutes),0) AS longest_min,ROUND(COALESCE(SUM(excess_kwh),0),2) AS excess_kwh,
       ROUND(MAX(kw)-l.cap_kw,2) AS peak_gap_kw
FROM limits l LEFT JOIN events e USING(cap_kw) CROSS JOIN (SELECT MAX(kw) AS kw FROM meter)
GROUP BY l.cap_kw ORDER BY l.cap_kw;

-- 08 runs
SELECT begins,ends,minutes,peak_kw,excess_kwh FROM events
WHERE cap_kw=500 ORDER BY minutes DESC,excess_kwh DESC,begins;

-- 09 hours
SELECT substr(start_at,12,2) AS hour,COUNT(*) AS intervals,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),2) AS share_pct,
       SUM(excess_wh)/1000.0 AS excess_kwh
FROM excursions WHERE cap_kw=500 GROUP BY 1 ORDER BY intervals DESC,hour;

-- 10 ramps
-- Largest changes between consecutive 15-minute means.
WITH changes AS (
    SELECT start_at,kw,kw-LAG(kw) OVER (ORDER BY start_at) AS delta
    FROM meter
)
SELECT start_at,kw,ROUND(delta,2) AS increase_kw FROM changes ORDER BY delta DESC,start_at LIMIT 10;

-- 11 durations
SELECT CASE WHEN minutes=15 THEN '15 min' WHEN minutes=30 THEN '30 min'
            WHEN minutes<60 THEN '45 min' ELSE '60+ min' END AS duration,
       COUNT(*) AS runs,ROUND(SUM(excess_kwh),2) AS excess_kwh
FROM events WHERE cap_kw=500 GROUP BY 1 ORDER BY MIN(minutes);

-- 12 watchlist
-- Daily ranking by excess energy, with seven calendar days of context.
WITH by_day AS (
    SELECT day,SUM(excess_wh)/1000.0 AS excess FROM excursions WHERE cap_kw=500 GROUP BY day
), history AS (
    SELECT d.day,d.weekday,d.peak_kw,COALESCE(b.excess,0) AS excess_kwh,
           AVG(COALESCE(b.excess,0)) OVER (ORDER BY d.day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rolling
    FROM daily d LEFT JOIN by_day b USING(day)
)
SELECT day,weekday,peak_kw,excess_kwh,ROUND(rolling,2) AS trailing_avg_kwh
FROM history WHERE excess_kwh>0 ORDER BY excess_kwh DESC,day;
