from pathlib import Path
import pandas as pd, numpy as np, json, shutil, subprocess,sys
root=Path(__file__).resolve().parents[1]; pkg=root.parents[1]; data=root/'source_reproduction/data'; data.mkdir(parents=True,exist_ok=True)
old=root.parent/'제출버전_재현'
for n in ['식중독_원본현황.xlsx','NORO_GAM_v21_Raw_260520_2356.xlsx']: shutil.copy2(old/'data'/n,data/n)
code=root/'source_reproduction/code';code.mkdir(exist_ok=True);shutil.copy2(old/'code/00_final_input.py',code/'00_final_input.py')
import os
env=os.environ.copy();env['NORO_KMA_DAILY']=str(pkg/'01_심사본_원본_불변/투고시점_상류자료/기상데이터_전처리.csv')
r=subprocess.run([sys.executable,str(code/'00_final_input.py')],env=env,check=True,capture_output=True,text=True)
(root/'results/source_reproduction.log').write_text(r.stdout+r.stderr)
a=pd.read_csv(old/'data/final_input_panel.csv');b=pd.read_csv(data/'final_input_panel.csv');pd.testing.assert_frame_equal(a,b,check_exact=False,atol=1e-10,rtol=1e-12)
wx=pd.read_csv(env['NORO_KMA_DAILY'],usecols=['지점','일시','year','week','평균기온(°C)','평균 상대습도(%)','일강수량(mm)','강수 계속시간(hr)','1시간 최다강수량(mm)'],low_memory=False)
wx=wx[wx.year.notna()&wx.week.notna()].copy();wx['syear']=pd.to_datetime(wx['일시']).dt.year
blank=wx.groupby(['지점','syear'])['일강수량(mm)'].transform(lambda x:x.isna().mean());wx['excluded']=blank>=.95
rows=[]
for year,x in wx.groupby('year'):
 for col in ['평균기온(°C)','평균 상대습도(%)','일강수량(mm)']:
  rows.append(dict(year=int(year),variable=col,station_days=len(x),stations=x['지점'].nunique(),missing=int(x[col].isna().sum()),zero=int(x[col].eq(0).sum()),excluded_station_days=int(x.excluded.sum())))
pd.DataFrame(rows).to_csv(root/'results/weather_missingness_by_year.csv',index=False)
z=wx['일강수량(mm)'].isna();audit=dict(input_reproduced=True,max_abs_difference=float((a.select_dtypes('number')-b.select_dtypes('number')).abs().max().max()),rows=len(wx),rain_blank=int(z.sum()),excluded_station_days=int(wx.excluded.sum()),excluded_study_station_days=int((wx.excluded&wx.year.between(2005,2024)).sum()),blank_days_positive_duration=int((z&wx['강수 계속시간(hr)'].gt(0)).sum()),blank_days_positive_hourly=int((z&wx['1시간 최다강수량(mm)'].gt(0)).sum()),raw_blank_semantics='NOT VERIFIED: no data dictionary or station operational log in submitted archive')
(root/'results/source_audit.json').write_text(json.dumps(audit,indent=2));print(audit)
