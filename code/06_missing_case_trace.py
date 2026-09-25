from pathlib import Path
import pandas as pd,numpy as np
r=Path(__file__).resolve().parent.parent;out=r/'results';x=pd.read_excel(r/'data/식중독_원본현황.xlsx',header=None)
m=pd.read_csv(out/'agency_export_vs_processed.csv');bad=m[m.week.le(52)&m.difference.ne(0)&m.difference.notna()];rows=[]
for z in bad.itertuples():
 c=next(c+1 for c in range(6,48,2) if x.iloc[1,c]==z.year);start=int(z.excel_row);end=start
 while end<len(x) and not str(x.iloc[end,0]).strip().isdigit():end+=1
 region=x.iloc[start:end,[0,c]].copy();region.columns=['label','cases'];region=region[pd.to_numeric(region.cases,errors='coerce').gt(0)]
 rows.append(dict(year=z.year,week=z.week,missing=int(-z.difference),positive_source_rows='; '.join(f'{a}: {b}' for a,b in region.itertuples(index=False,name=None)),excel_row=int(z.excel_row)))
pd.DataFrame(rows).to_csv(out/'missing_case_trace.csv',index=False)
# Fix only the demonstrated national-count discrepancy; retain 1–52-week grid for like-for-like sensitivity.
b=pd.read_csv(out/'baseline_panel.csv');a=m[m.week.le(52)][['year','week','original_cases']];b=b.merge(a,on=['year','week'],validate='one_to_one');assert b.original_cases.notna().all();b['submitted_cases']=b.cases;b['cases']=b.original_cases.astype(int);b['raw_cases']=b.cases;b.to_csv(r/'data/national_count_corrected_sensitivity.csv',index=False)
annual=pd.DataFrame([dict(year=y,source_annual=float(x.iloc[3819,c+1]),weekly_total=float(m.loc[m.year.eq(y),'original_cases'].sum())) for c in range(6,48,2) for y in [int(x.iloc[1,c])]])
assert np.allclose(annual.source_annual,annual.weekly_total);annual.to_csv(out/'original_annual_reconciliation.csv',index=False)
print(pd.DataFrame(rows).to_string(index=False));print('analysis totals',b.submitted_cases.sum(),b.cases.sum());print('53-week cases 2005-2024',m.loc[m.year.ge(2005)&m.week.eq(53),'original_cases'].sum())
