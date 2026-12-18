"""Check the two units in the frozen MFDS source. No modelling or imputation."""
from pathlib import Path
import csv,openpyxl,hashlib,json,sys
out=Path(__file__).resolve().parent
d=Path(sys.argv[1]) if len(sys.argv)>1 else out.parent/'R1_기준/03_재분석/제출버전_재현/data'
f=d/'식중독_원본현황.xlsx'
assert hashlib.sha256(f.read_bytes()).hexdigest()==json.loads((d/'final_input_provenance.json').read_text())['mfds_workbook']['sha256']
w=openpyxl.load_workbook(f,read_only=True,data_only=True)['Table 1']
rows=list(w.values)
assert rows[3819][0].strip()=='노로바이러스'
weeks={int(row[0]):row for row in rows[3820:] if str(row[0]).strip().isdigit()}
assert set(weeks)==set(range(1,54))
panel={(int(row['year']),int(row['week'])):int(row['cases_final']) for row in csv.DictReader(open(d/'final_input_panel.csv',encoding='utf-8-sig'))}
audit=[];pairs=[]
for y in range(2005,2025):
 c=rows[1].index(y)
 assert rows[2][c:c+2]==('건','명')
 v=[weeks[k][c:c+2] for k in range(1,54)]
 assert all(isinstance(j,(float,int)) and j>=0 for row in v for j in row)
 for k,(n,p) in enumerate(v,1):pairs.append((y,k,n,p))
 match=sum(panel[y,k]==v[k-1][1]+(v[52][1] if k==52 else 0) for k in range(1,53))
 audit.append([y,*rows[3819][c:c+2],sum(i[0] for i in v),sum(i[1] for i in v),match,sum((a==0)!=(b==0) for a,b in v),sum(a>b for a,b in v)])
for name,head,data in [('국가주별_원표_건과명','year week reports patients',pairs),('연도대조','year annual_reports annual_patients weekly_reports weekly_patients R1_matching_weeks zero_mismatch reports_gt_patients',audit)]:
 with (out/(name+'.csv')).open('w') as h:
  z=csv.writer(h);z.writerow(head.split());z.writerows(data)
print([sum(col) for col in zip(*audit)])
print([i for i in audit if i[1:3]!=i[3:5] or i[5:]!=[52,0,0]])
