"""Run from this directory with Python 3.10+ and SQLite 3.35+. No pip packages."""
import sqlite3,csv,json,re
from pathlib import Path
db=sqlite3.connect('build.tmp')
db.execute('CREATE TABLE raw(stamp TEXT,kwh REAL,lag_var REAL,lead_var REAL,co2 REAL,lag_pf REAL,lead_pf REAL,seconds INTEGER,day_type TEXT,weekday TEXT,load_label TEXT)')
with open('data/Steel_industry_data.csv',encoding='utf-8-sig') as f:
    rows=csv.reader(f)
    next(rows)
    db.executemany('INSERT INTO raw VALUES (?,?,?,?,?,?,?,?,?,?,?)',rows)
db.executescript(Path('sql/model.sql').read_text())
def export(name,query):
    c=db.execute(query)
    values=c.fetchall()
    with open('results/'+name+'.csv','w',newline='') as f:
        w=csv.writer(f)
        w.writerow([v[0] for v in c.description])
        w.writerows(values)
    return values
checks=export('checks',Path('sql/checks.sql').read_text())
assert all(v==0 for _,v in checks),checks
for n,title,q in re.findall(r'^-- (\d+) (\w+)\n(.*?)(?=^-- \d+ |\Z)',Path('sql/analysis.sql').read_text(),re.M|re.S):
    export(n+'_'+title,q)
points=db.execute('SELECT day,weekday,day_type,hr,wh,peak_kw FROM hourly ORDER BY day,hr').fetchall()
peaks=db.execute('SELECT start_at,day_type,kw FROM meter WHERE kw>400 ORDER BY start_at').fetchall()
if Path('template.html').exists():
    Path('dashboard.html').write_text(Path('template.html').read_text(encoding='utf8').replace('__DATA__',json.dumps([points,peaks],separators=(',',':'))),encoding='utf8')
db.close()
Path('build.tmp').replace('steel.sqlite')
