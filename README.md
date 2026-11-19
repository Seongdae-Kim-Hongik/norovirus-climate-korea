# Climate associations and outbreak influence in Korean foodborne norovirus surveillance, 2005–2024

Analysis code, weekly input data and result tables for the manuscript by Seongdae Kim and Byung Chul Chun
(Scientific Reports submission, 2026). Version 2.0.0 replaces the earlier v1.x release (IJHEH/One Health
submissions), which used capped counts, a regional aggregation of the surveillance table and a
penalized-quasi-likelihood model comparison. The present release uses the national weekly subtotals
(week 53 folded into week 52), precipitation with blank days coded as 0, uncapped counts, direct
period contrasts, multiplicity-adjusted thresholds and outbreak-influence analyses.

## Layout
- `code/00_final_input.py` – builds `data/final_input_panel.csv` from the MFDS source table (`data/식중독_원본현황.xlsx`) and the KMA daily station file (not distributed; set `NORO_KMA_DAILY`).
- `code/01_baseline.R` – assembles the 1,037-week analysis panel (`results/baseline_panel.csv/.rds`) from the exposure workbook and the final input file.
- `code/02_revision_analysis.R` – seasonality, permutation test, distributed-lag models, thresholds, period contrasts, interaction tests, diagnostics, ZINB.
- `code/04_seasonal_replacement.R`, `code/08_professor_replacement_interpretations.R` – outbreak-week replacement scenarios.
- `code/07_remaining_review_analyses.R` – lag sensitivity, matched NB/ZINB distributed-lag contrasts, HAC covariance.
- `code/09_definition_sensitivity.R` – earlier data definitions (regional aggregation; precipitation over non-missing station-days).
- `code/10_adjustment_path.R` – sequential adjustment path for the six high-temperature thresholds (Supplementary Table S7d).
- `code/03_source_audit.py`, `05_original_xlsx_audit.py`, `06_missing_case_trace.py` – provenance audits of the upstream exports (require the raw exports; set `NORO_UPSTREAM_DIR` / `NORO_MFDS_EXPORT_DIR`).
- `code/figures_scirep.R` – Figures 1 and 2.
- `results/` – all CSV outputs and run logs; `figures/` – PNG figures.

## Reproduction
```
python3 code/00_final_input.py          # optional; output is included
Rscript code/01_baseline.R
Rscript code/02_revision_analysis.R
Rscript code/04_seasonal_replacement.R
Rscript code/07_remaining_review_analyses.R
Rscript code/08_professor_replacement_interpretations.R
Rscript code/09_definition_sensitivity.R
Rscript code/10_adjustment_path.R
Rscript code/figures_scirep.R
```
R 4.6.0 with mgcv 1.9-4, dlnm 2.4-10, pscl 1.5-9, sandwich 3.1-1, readxl, ggplot2, patchwork; Python 3 with pandas, numpy, openpyxl.

## Revision R1 (v2.1.0)
`revision_R1/` contains the revision-specific scripts, input hashes and execution order for the first
revision (archived at https://doi.org/10.5281/zenodo.24365589). The v2.0.0 files above are unchanged.

## Data sources
Ministry of Food and Drug Safety food-poisoning statistics (national weekly patient counts by pathogen);
Korea Meteorological Administration daily synoptic observations; national PM10 monitoring. Weeks are
seven-day blocks from 1 January.

## Licence
MIT for code; data files are derived from public government statistics.
