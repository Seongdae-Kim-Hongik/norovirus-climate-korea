"""Final input construction for the norovirus climate time-series reanalysis.

Outputs (analysis/data/):
  final_input_panel.csv   year, week (1-52), cases_final, cases_week53_folded, cases_regional,
                          precipitation_zero, precipitation_condobs, n_station_days
  final_input_provenance.json

Outcome: national weekly subtotal rows of the MFDS food-poisoning table (pathogen block
'노로바이러스'), weeks 1-53. The MFDS week boundaries are not documented; the presence of week 53
in 2016, 2019, 2020, 2022 and 2024 excludes ISO numbering but does not identify the boundaries.
As an ALIGNMENT ASSUMPTION, weeks are treated as consecutive seven-day blocks from 1 January
(the convention of the weather and PM10 files, min(floor((doy-1)/7)+1, 52)), and week 53 is
added to week 52 of the same year.

Precipitation: daily station values from a pre-processed file derived from KMA observations.
Blank daily precipitation is ASSUMED to denote a day without precipitation and is coded as 0
(precipitation_zero); the assumption is supported by the seasonal pattern of blanks but was not
verified against station operating records. Station-years with >=95% blank days are excluded under
an exploratory high-missingness rule ( 90%/99%/no-exclusion differences are recorded in the
provenance file). The mean over station-days with a non-missing record (precipitation_condobs,
which includes explicit zeros) is kept as a sensitivity definition.

Paths: the MFDS workbook ships with the package. The KMA daily file is large and is located via
the environment variable NORO_KMA_DAILY (default: ../data/기상데이터_전처리.csv).
"""
from pathlib import Path
import os, json, hashlib
import pandas as pd, numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
DATA = ROOT / 'data'
kma = Path(os.environ.get('NORO_KMA_DAILY', DATA / '기상데이터_전처리.csv'))

def sha(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()

# ---- outcome: national weekly subtotals, weeks 1-53 ----
xl = DATA / '식중독_원본현황.xlsx'
x = pd.read_excel(xl, header=None)
start = x.index[x[0].astype(str).str.strip() == '노로바이러스'][0]
years = {2002: 2, 2003: 5, **{int(x.iloc[1, c]): c + 1 for c in range(6, 48, 2)}}
rows = []
for i in range(start + 1, len(x)):
    v = str(x.iloc[i, 0]).strip()
    if v.isdigit() and 1 <= int(v) <= 53:
        for y, c in years.items():
            val = x.iloc[i, c]
            rows.append(dict(year=y, week=int(v), cases=0 if pd.isna(val) else int(val)))
nat = pd.DataFrame(rows)
assert not nat.duplicated(['year', 'week']).any()
# annual reconciliation against the source annual totals (row after pathogen label)
annual = {int(x.iloc[1, c]): float(x.iloc[start, c + 1]) for c in range(6, 48, 2)}
for y, tot in annual.items():
    s = nat.loc[nat.year == y, 'cases'].sum()
    assert s == tot, (y, s, tot)
w53 = nat[nat.week == 53].set_index('year')['cases']
nat52 = nat[nat.week <= 52].copy()
nat52['cases_week53_folded'] = nat52.apply(lambda r: int(w53.get(r.year, 0)) if r.week == 52 else 0, axis=1)
nat52['cases_final'] = nat52['cases'] + nat52['cases_week53_folded']
nat52 = nat52.rename(columns={'cases': 'cases_national_w52'})

# ---- regional aggregation (earlier workbook) for sensitivity ----
book = pd.read_excel(DATA / 'NORO_GAM_v21_Raw_260520_2356.xlsx', sheet_name='Weekly_FullData')[['year', 'week', 'cases']]
book = book.rename(columns={'cases': 'cases_regional'})

# ---- precipitation ----
cols = ['지점', '일시', '일강수량(mm)', 'year', 'week']
wx = pd.read_csv(kma, usecols=cols, low_memory=False)
wx = wx[wx.year.notna() & wx.week.notna()].reset_index(drop=True)
wx['year'] = wx.year.astype(int); wx['week'] = wx.week.astype(int)
wx['syear'] = pd.to_datetime(wx['일시'], errors='coerce').dt.year
assert not wx.duplicated(['지점', '일시']).any()
# Row-wise coding on the same DataFrame (never a Series captured before a merge/reset).
wx['rain0'] = wx['일강수량(mm)'].fillna(0.0)
blank = wx.groupby(['지점', 'syear'])['일강수량(mm)'].apply(lambda s: s.isna().mean()).rename('blank_frac').reset_index()
wx = wx.merge(blank, on=['지점', 'syear'], how='left', validate='many_to_one')
assert (wx['rain0'] == wx['일강수량(mm)'].fillna(0.0)).all()
def weekly_zero(th):
    keep = wx[wx.blank_frac < th]
    return keep.groupby(['year', 'week'])['rain0'].mean(), keep.groupby(['year', 'week'])['rain0'].size()
pz, nsd = weekly_zero(0.95); pz = pz.rename('precipitation_zero'); nsd = nsd.rename('n_station_days')
pz90, _ = weekly_zero(0.90); pz99, _ = weekly_zero(0.99); pzall, _ = weekly_zero(1.01)
pc = wx.groupby(['year', 'week'])['일강수량(mm)'].mean().rename('precipitation_condobs')   # mean over station-days with a non-missing record
prec = pd.concat([pz, pc, nsd], axis=1).reset_index()
nonreport = blank[blank.blank_frac >= 0.95]
excl_sens = dict(threshold_90=dict(station_years_excluded=int((blank.blank_frac >= 0.90).sum()), max_abs_weekly_diff_vs_95=float((pz90 - pz).abs().max())),
                 threshold_99=dict(station_years_excluded=int((blank.blank_frac >= 0.99).sum()), max_abs_weekly_diff_vs_95=float((pz99 - pz).abs().max())),
                 no_exclusion=dict(max_abs_weekly_diff_vs_95=float((pzall - pz).abs().max())))
# alignment check: a random sample of station-days must carry their own value
chk = wx.sample(2000, random_state=1); assert (chk['rain0'] == chk['일강수량(mm)'].fillna(0.0)).all()

panel = nat52.merge(book, on=['year', 'week'], how='left').merge(prec, on=['year', 'week'], how='left')
panel = panel.sort_values(['year', 'week']).reset_index(drop=True)
panel = panel[['year', 'week', 'cases_final', 'cases_national_w52', 'cases_week53_folded', 'cases_regional',
               'precipitation_zero', 'precipitation_condobs', 'n_station_days']]
panel.to_csv(DATA / 'final_input_panel.csv', index=False)

prov = dict(
    mfds_workbook=dict(path=str(xl.name), sha256=sha(xl), pathogen_row_excel=int(start + 1)),
    kma_daily=dict(path=kma.name + ' (pre-processed daily station file derived from KMA observations; not distributed)', sha256=sha(kma), rows=int(len(wx)), blank_daily_precipitation=int(wx['일강수량(mm)'].isna().sum()),
                   blank_fraction=float(wx['일강수량(mm)'].isna().mean()), nonreporting_station_years=nonreport[['지점', 'syear']].astype(int).values.tolist(), exclusion_threshold_sensitivity=excl_sens),
    totals=dict(national_2005_2024_w1_53=int(nat.loc[nat.year.between(2005, 2024), 'cases'].sum()),
                week53_2005_2024=int(nat.loc[nat.year.between(2005, 2024) & (nat.week == 53), 'cases'].sum()),
                regional_2005_2024=int(book.loc[book.year.between(2005, 2024), 'cases_regional'].sum())),
    week_rule='MFDS week dates unverified (week 53 present in 2016/2019/2020/2022/2024 excludes ISO numbering only); consecutive 7-day blocks from 1 January adopted as an alignment assumption, matching the KMA/PM10 weekly grouping; week 53 folded into week 52',
    high_missingness_rule_note='nonreporting_station_years lists station-years with >=95% blank daily precipitation excluded under an exploratory rule; this is not a verified classification of station operation')
(DATA / 'final_input_provenance.json').write_text(json.dumps(prov, ensure_ascii=False, indent=2))
print(json.dumps(prov['totals']), '\n', panel.describe().round(3).to_string())
print('week53 by year (2005-2024):', {int(k): int(v) for k, v in w53.items() if 2005 <= k <= 2024 and v > 0})
