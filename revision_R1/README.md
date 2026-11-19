# Revision R1 analysis code (v2.1.0)

Revision-specific code for the Scientific Reports manuscript *Climate associations and outbreak influence in
Korean foodborne norovirus surveillance from 2005 to 2024* (Kim S, Chun BC). The analyses at submission are
release v2.0.0 (https://doi.org/10.5281/zenodo.22950545); this folder adds the reviewer analyses only.
The submitted dataset is unchanged: 27,458 reported outbreak-associated patients over 1,037 weeks.
`MANIFEST_R1.json` lists the SHA-256 of every revision script, of the frozen inputs (identical to the
`data/` files of v2.0.0) and of the upstream processed files that are not redistributed.

## Layout
- `03_재분석/R1/code/11_reviewer_analysis.R` – unified three-period comparisons, transition exclusions, common-week rainfall sensitivity, direct period contrasts with calendar-aware HAC covariance (lags 12 and 26), threshold models, annual circular centres and donor counts.
- `03_재분석/R1/code/20_hac_validation.R` – independent check of the negative-binomial HAC implementation against `sandwich`.
- `03_재분석/R1/code/25_annual_reconciliation.R` – common seeded annual algorithm for all exclusion scenarios (Supplementary Tables S3b and S17a). Must run after `11_reviewer_analysis.R`.
- `03_재분석/R1/code/12_source_audit.py` – rebuilds the submitted panel from the upstream processed files and checks every column (requires the files listed in the manifest; not distributed).
- `03_재분석/R1/code/13_figures.R` – Figures 1 and 2.
- `environment/` – R session information for the submitted-version rerun and for the revision analyses.

## Reproduction
The scripts locate the submitted-version files at `03_재분석/제출버전_재현/`. From the repository root:
```
Rscript code/01_baseline.R                                  # v2.0.0 step; writes results/baseline_panel.csv/.rds
ln -s ../.. revision_R1/03_재분석/제출버전_재현                # point the expected folder to the repository root
Rscript revision_R1/03_재분석/R1/code/11_reviewer_analysis.R
Rscript revision_R1/03_재분석/R1/code/20_hac_validation.R
Rscript revision_R1/03_재분석/R1/code/25_annual_reconciliation.R
mkdir -p revision_R1/06_그림과보충 && Rscript revision_R1/03_재분석/R1/code/13_figures.R
```
Outputs are written to `revision_R1/03_재분석/R1/results/`. The historical sensitivity tables are reproduced by
the v2.0.0 scripts (`code/02`, `04`, `07`, `08`, `09`, `10`). Permutation analyses use seed 260923 and 9,999
draws. R 4.6.0 with mgcv 1.9-4, dlnm 2.4.10, sandwich 3.1-1, pscl, ggplot2, patchwork, readxl and lubridate;
Python 3 with pandas, numpy and openpyxl.

## Data
Weekly patient counts are the national subtotals of the norovirus block of the Ministry of Food and Drug
Safety food-poisoning statistics; daily meteorological and air-quality observations originate from the Korea
Meteorological Administration and Korea Environment Corporation. Rainfall blank semantics remain a working
assumption. No individual-level identifiers are included.

## Licence
MIT for code.
