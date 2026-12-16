-- Expect zero violations throughout.
SELECT 'Row count' AS test,ABS(COUNT(*)-35040) AS failures FROM meter
UNION ALL SELECT 'Daily coverage',ABS(COUNT(*)-365) FROM daily
UNION ALL SELECT 'Hourly coverage',ABS(COUNT(*)-8760) FROM hourly
UNION ALL SELECT 'Time gaps',COUNT(*) FROM (
    SELECT start_at,LAG(start_at) OVER (ORDER BY start_at) prev FROM meter
) WHERE datetime(prev,'+15 minutes')<>start_at
UNION ALL SELECT 'Source clock mismatch',COUNT(*) FROM raw WHERE
  3600*CAST(substr(stamp,12,2) AS INTEGER)+60*CAST(substr(stamp,15,2) AS INTEGER)<>seconds
UNION ALL SELECT 'Weekend mismatch',COUNT(*) FROM meter
  WHERE (day_type='Weekend')<>(strftime('%w',day) IN ('0','6'))
UNION ALL SELECT 'Energy difference in Wh',ABS(ROUND(SUM(kwh)*1000)-(SELECT SUM(wh) FROM meter)) FROM raw
UNION ALL SELECT 'Event duration mismatch',COUNT(*) FROM limits l WHERE
  (SELECT SUM(minutes) FROM events e WHERE e.cap_kw=l.cap_kw)<>15*(SELECT COUNT(*) FROM meter WHERE kw>l.cap_kw)
UNION ALL SELECT 'Event energy mismatch',COUNT(*) FROM limits l WHERE
  (SELECT ROUND(SUM(excess_kwh)*1000) FROM events e WHERE e.cap_kw=l.cap_kw)
  <>(SELECT SUM(MAX(wh-250*l.cap_kw,0)) FROM meter);
