from pathlib import Path
import pandas as pd, numpy as np, hashlib, json
root=Path(__file__).resolve().parent.parent; out=root/'results'
import os
base=Path(os.environ.get('NORO_UPSTREAM_DIR','upstream'))  # folder holding the processed upstream CSV exports (not distributed)
def sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  for b in iter(lambda:f.read(1048576),b''):h.update(b)
 return h.hexdigest()
manifest=[]
for n in ['식중독최종.csv','기상데이터_전처리.csv','황사_전처리.csv']:
 p=base/n;manifest.append(dict(path=str(p),bytes=p.stat().st_size,sha256=sha(p),status='upstream processed CSV; agency original not yet established'))
food=pd.concat([x[x.disease=='노로바이러스'] for x in pd.read_csv(base/'식중독최종.csv',chunksize=200000)])
food.to_csv(root/'data/norovirus_upstream_rows.csv',index=False)
f=food.groupby(['year','week']).cases.sum().rename('cases').reset_index()
wx=pd.read_csv(base/'기상데이터_전처리.csv',usecols=['year','week','일시','지점','평균기온(°C)','평균 상대습도(%)','일강수량(mm)'])
hs=pd.read_csv(base/'황사_전처리.csv')
w=wx.groupby(['year','week'])[['평균기온(°C)','평균 상대습도(%)','일강수량(mm)']].mean().rename(columns={'평균기온(°C)':'avg_temp','평균 상대습도(%)':'humidity','일강수량(mm)':'precipitation'}).reset_index()
h=hs.groupby(['year','week'])['일 미세먼지 농도(㎍/㎥)'].mean().rename('pm10').reset_index()
panel=f.merge(w,on=['year','week'],how='left').merge(h,on=['year','week'],how='left')
book=pd.read_excel(root/'data/NORO_GAM_v21_Raw_260520_2356.xlsx',sheet_name='Weekly_FullData')
m=book.merge(panel,on=['year','week'],suffixes=('_book','_source'),how='left',indicator=True)
rows=[]
for v in ['cases','avg_temp','humidity','precipitation','pm10']:
 a=m[v+'_book'];b=m[v+'_source'];ok=np.isclose(a,b,rtol=1e-10,atol=1e-8,equal_nan=True)
 rows.append(dict(variable=v,n=len(m),matched=int(ok.sum()),mismatch=int((~ok).sum()),max_abs_diff=float((a-b).abs().max())))
 m.loc[~ok,['year','week',v+'_book',v+'_source']].to_csv(out/f'source_mismatch_{v}.csv',index=False)
pd.DataFrame(rows).to_csv(out/'source_reproduction.csv',index=False)
checks=[]
for label,x in [('weather',wx),('pm10',hs)]:
 dt=pd.to_datetime(x['일시'],errors='coerce');valid=dt.notna()&x.week.notna();simple=(dt.dt.dayofyear-1)//7+1
 checks.append(dict(source=label,valid=int(valid.sum()),jan1_week_match=int((simple[valid]==x.loc[valid,'week']).sum()),capped_jan1_match=int((simple[valid].clip(upper=52)==x.loc[valid,'week']).sum()),iso_match=int((dt[valid].dt.isocalendar().week.astype(int).to_numpy()==x.loc[valid,'week'].to_numpy()).sum()),duplicate_station_dates=int(x.duplicated(['지점','일시']).sum()),rain_missing=int(x['일강수량(mm)'].isna().sum()) if label=='weather' else None))
pd.DataFrame(checks).to_csv(out/'source_week_definition.csv',index=False)
manifest.append(dict(path=str(root/'data/NORO_GAM_v21_Raw_260520_2356.xlsx'),sha256=sha(root/'data/NORO_GAM_v21_Raw_260520_2356.xlsx'),status='derived workbook'))
(out/'source_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
panel.to_csv(root/'data/reconstructed_weekly.csv',index=False)
print(pd.DataFrame(rows).to_string(index=False));print(pd.DataFrame(checks).to_string(index=False));print('Food rows',len(food),'duplicate disease/year/week/region',food.duplicated(['disease','year','week','region']).sum())
