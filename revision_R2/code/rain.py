from pathlib import Path
import pandas as pd,numpy as np,json,os
base=Path(__file__).resolve().parents[1]
out=base/'results'
source=Path(os.environ.get('NORO_KMA_DAILY',base.parent/'R1_기준/01_심사본_원본_불변/투고시점_상류자료/기상데이터_전처리.csv'))
x=pd.read_csv(source,usecols=['지점','일시','year','week','일강수량(mm)','강수 계속시간(hr)','1시간 최다강수량(mm)'],low_memory=False).dropna(subset=['year','week'])
x['date']=pd.to_datetime(x['일시'])
x['p']=x['일강수량(mm)']
x['blank']=x.p.isna()
x['omit']=x.groupby(['지점',x.date.dt.year]).blank.transform('mean')>=.95
x['flag']=x.blank&((x['강수 계속시간(hr)']>0)|(x['1시간 최다강수량(mm)']>0))
x['panel']=(x.year*52+x.week).between(2005*52+4,2024*52+52)
x['dry']=x.p.fillna(0)
x['keep']=~x.omit
summary=[]
for label,s in [('archive',x),('shown',x[x.panel&x.keep]),('shown_before',x[x.panel])]:
 summary.append(dict(sample=label,days=len(s),blank=int(s.blank.sum()),zero=int(s.p.eq(0).sum()),flag=int(s.flag.sum()),blank_pct=s.blank.mean()*100))
pd.DataFrame(summary).to_csv(out/'rain_audit.csv',index=False)
q=x[x.keep].copy()
q['monthly']=q.p.fillna(q.groupby(['지점',q.date.dt.month]).p.transform('mean')).fillna(q.groupby(q.date.dt.month).p.transform('mean'))
q['proxy']=q.dry.mask(q.flag,q['1시간 최다강수량(mm)'].where(q['1시간 최다강수량(mm)']>0,q.monthly))
q['half']=.5*(q.monthly+q.dry)
z=q.groupby(['year','week'])[['dry','proxy','half','monthly','blank']].mean()
z['recorded']=x.groupby(['year','week']).p.mean()
z['unfiltered']=x.groupby(['year','week']).dry.mean()
z=z.reset_index().sort_values(['year','week'])
z.to_csv(out/'rain_weekly.csv',index=False)
print(summary)
