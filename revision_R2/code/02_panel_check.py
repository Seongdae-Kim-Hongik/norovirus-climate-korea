"""Reconcile units against the R1 baseline panel. Do not change R1 files."""
from pathlib import Path
import csv,collections
out=Path(__file__).resolve().parent
d=out.parent
def read(p):
 with p.open(encoding='utf-8-sig') as f:return list(csv.DictReader(f))
w=collections.defaultdict(lambda:[0,0])
for x in read(out/'국가주별_원표_건과명.csv'):
 n=w[int(x['year']),min(52,int(x['week']))];n[0]+=int(x['reports']);n[1]+=int(x['patients'])
p=read(d/'results/baseline_panel.csv')
assert len(p)==1037 and len(w)==1040
totals=collections.defaultdict(lambda:[0,0,0])
with open(out/'R1_1037주_건과명.csv','w') as f:
 z=csv.writer(f);z.writerow(['year','week','reports','patients','R1_period','phase_2022W01'])
 for x in p:
  y,k=int(x['year']),int(x['week'])
  a,b=w.pop((y,k))
  assert b==int(x['raw_cases'])
  phase='early' if (y,k)<(2020,9) else 'middle' if y<2022 else 'late'
  z.writerow([y,k,a,b,x['period'],phase])
  t=totals[phase];t[0]+=1;t[1]+=a;t[2]+=b
assert set(w)=={(2005,i) for i in (1,2,3)} and not any(sum(x) for x in w.values())
