from pathlib import Path
import pandas as pd,unicodedata,hashlib,json,shutil
root=Path(__file__).resolve().parent.parent;out=root/'results'
import os
b=Path(os.environ.get('NORO_MFDS_EXPORT_DIR','upstream'))  # folder holding the MFDS export workbook (식중독.xlsx)
p=next(p for p in b.rglob('*.xlsx') if unicodedata.normalize('NFC',p.name)=='식중독.xlsx')
x=pd.read_excel(p,header=None);start=x.index[x[0].astype(str).str.strip()=='노로바이러스'][0]
years={2002:2,2003:5,**{int(x.iloc[1,c]):c+1 for c in range(6,48,2)}}
rows=[]
for i in range(start+1,len(x)):
 v=str(x.iloc[i,0]).strip()
 if v.isdigit() and 1<=int(v)<=53:
  for y,c in years.items():rows.append(dict(year=y,week=int(v),original_cases=float(x.iloc[i,c]),excel_row=i+1))
# This disease is the last block; numeric rows are national weekly subtotals, not region subtotals.
a=pd.DataFrame(rows);assert not a.duplicated(['year','week']).any()
s=pd.read_csv(root/'data/reconstructed_weekly.csv');m=a.merge(s[['year','week','cases']],on=['year','week'],how='outer');m['difference']=m.cases-m.original_cases
m.to_csv(out/'agency_export_vs_processed.csv',index=False)
shutil.copy2(p,root/'data/식중독_원본현황.xlsx')
(out/'agency_export_provenance.json').write_text(json.dumps(dict(path=str(p),sha256=hashlib.sha256(p.read_bytes()).hexdigest(),sheet='Table 1',disease_excel_row=int(start+1),note='Local original-folder export; download date and official release identity not verified'),ensure_ascii=False,indent=2))
print(m[m.difference.ne(0)&m.original_cases.notna()].to_string(index=False));print(m.groupby('year')[['original_cases','cases','difference']].sum().to_string());print('Matched',m.difference.eq(0).sum(),'comparable',m.original_cases.notna().sum())
