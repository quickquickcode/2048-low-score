"""Recompute the reported sample means and approximate 95% intervals (normal approximation)."""
import csv
import gzip
import statistics as stats
from pathlib import Path

base=Path(__file__).resolve().parent
def report(name, xs):
    mean=stats.mean(xs)
    delta=1.96*stats.stdev(xs)/len(xs)**0.5
    print(f"{name:<23} n={len(xs)} mean={mean:.6f} 95% CI [{mean-delta:.6f}, {mean+delta:.6f}]")

with gzip.open(base/'heldout.csv.gz','rt') as f:
    games=list(csv.DictReader(f))
assert len(games)==262144
assert all(int(g['seed'])==73000000+i for i,g in enumerate(games))
xs=[int(g['new_score']) for g in games]
report('New raw',xs)
print('Median',stats.median(xs),'min',min(xs),'under 100',sum(x<100 for x in xs))
print('Average moves',stats.mean(int(g['new_moves']) for g in games))
with (base/'pairs.csv').open() as f:
    rows=list(csv.DictReader(f))
assert len(rows)==8192
assert all(all(p[k]==g[k] for k in ['seed','new_score','new_moves']) for p,g in zip(rows,games))
for key in ['score','adjusted']:
    old=[float(row['old_'+key]) for row in rows]
    new=[float(row['new_'+key]) for row in rows]
    report('Old '+key,old)
    report('New '+key,new)
    report('Old minus new '+key,[x-y for x,y in zip(old,new)])
with (base/'confirmation.csv').open() as f:
    extra=list(csv.DictReader(f))
assert len(extra)==2048 and all(int(r['seed'])==81000000+i for i,r in enumerate(extra))
print('Separate confirmation')
for key in ['score','adjusted']:
    old=[float(row['old_'+key]) for row in extra]
    new=[float(row['new_'+key]) for row in extra]
    report('Old '+key,old)
    report('New '+key,new)
    report('Old minus new '+key,[x-y for x,y in zip(old,new)])
