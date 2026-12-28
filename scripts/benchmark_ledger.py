"""Synthetic SQLite benchmark; never opens an application database."""
import argparse, datetime, json, platform, sqlite3, statistics, time
from pathlib import Path

def run(n, repeats):
    with sqlite3.connect(':memory:') as db:
        db.executescript('CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,category TEXT NOT NULL,date TEXT NOT NULL,paise INTEGER NOT NULL CHECK(paise>0),income INTEGER NOT NULL CHECK(income IN(0,1)),account_id TEXT NOT NULL); CREATE INDEX entry_date ON entries(date);')
        db.executemany('INSERT INTO entries(title,category,date,paise,income,account_id) VALUES(?,?,?,?,?,?)', [('Synthetic',f'Category {i%8}',str(datetime.date(2020,1,1)+datetime.timedelta(days=i%1461)),100+i%10000,int(i%5==0),'demo') for i in range(n)])
        db.commit()
        results=[]
        for variant in ('existing_date_index','candidate_date_id_index'):
            if variant.startswith('candidate'):
                db.execute('CREATE INDEX candidate_date_id ON entries(date DESC,id DESC)')
            for name, sql in [('full_reload','SELECT * FROM entries ORDER BY date DESC,id DESC'),('first_100','SELECT * FROM entries ORDER BY date DESC,id DESC LIMIT 100'),('monthly_totals',"SELECT category,SUM(paise) FROM entries WHERE date >= '2023-01-01' AND date < '2023-02-01' AND income=0 GROUP BY category")]:
                expected=db.execute(sql).fetchall(); times=[]
                for _ in range(repeats):
                    start=time.perf_counter_ns(); rows=db.execute(sql).fetchall(); times.append((time.perf_counter_ns()-start)/1e6)
                    assert rows==expected
                results.append(dict(variant=variant,query=name,rows=len(expected),median_ms=statistics.median(times),max_ms=max(times),plan=db.execute('EXPLAIN QUERY PLAN '+sql).fetchall()))
        return dict(entries=n,results=results)

def main():
    p=argparse.ArgumentParser(); p.add_argument('--sizes',nargs='+',type=int,default=[1000,10000,100000]); p.add_argument('--repeats',type=int,default=7); p.add_argument('--output',type=Path); a=p.parse_args()
    if not 1<=a.repeats<=100 or any(not 1<=n<=1000000 for n in a.sizes): p.error('Invalid size or repeat count')
    report=dict(scope='Synthetic in-memory SQLite, not Flutter or Android performance',sqlite=sqlite3.sqlite_version,platform=platform.system(),repeats=a.repeats,benchmarks=[run(n,a.repeats) for n in a.sizes]); output=json.dumps(report,indent=2); print(output)
    if a.output: a.output.write_text(output+'\n')
if __name__=='__main__': main()
