# Second revision analysis code (v2.2.0)

Code for the second revision of the Scientific Reports manuscript *Temperature associations and outbreak
frequency in Korean norovirus food poisoning surveillance from 2005 to 2024* (Kim S, Chun BC). This folder
contains code only. It adds the paired analysis of reported outbreaks and associated patients from the same
Ministry of Food and Drug Safety (MFDS) table. Inputs are unchanged from the submission: release v2.0.0
(https://doi.org/10.5281/zenodo.22950545; files in `data/` of this repository). The first-revision code is
release v2.1.0 (https://doi.org/10.5281/zenodo.24365589).

## Run
Requirements: R 4.6.0 (readxl, mgcv, MASS, dlnm, lubridate, pscl, splines, ggplot2, patchwork) and Python 3.9
or later (pandas, numpy, openpyxl). See `environment/sessionInfo_R2.txt`. Use a UTF-8 system and a working
path without spaces, and keep the Unicode file names.

```
cp -R revision_R2 /tmp/r2 && cd /tmp/r2
python3 run.py /absolute/path/to/repository/data
```

`run.py` checks the SHA-256 of the four inputs listed in `inputs.json`, copies them to `data/` and writes all
outputs to `results/`. No network access or installation takes place.

## Steps
- `code/01_baseline.R` rebuilds the 1,037 weeks (2005 week 4 to 2024 week 52, week 53 folded into week 52,
  precipitation with blank daily values coded as zero). The first eight model weeks drop out when the
  temperature cross-basis is built.
- `code/01_check_counts.py` reads the outbreak (건) and patient (명) columns of the norovirus block, checks
  them against the printed annual totals, and `code/02_panel_check.py` pairs them with the 1,037 weeks
  (952 outbreaks, 27,458 patients).
- `code/r2.R` fits the paired-outcome models and diagnostics (Supplementary Tables S19–S26).
  `code/11_reviewer_analysis.R` is the v2.1.0 script; only its HAC and contrast functions are reused.
- `code/paired.R` evaluates the paired contrast, influence, bandwidths, block uncertainty, single heat-week
  deletions and the 24-member three-period family.
- `code/occurrence.R` is the post hoc binomial model of weeks with at least one reported outbreak
  (Supplementary Table S26, "Any outbreak" rows). It was added after the prespecified alternatives and is
  not adjusted for multiplicity.
- `code/figure.R` redraws Figure 1 when the rainfall audit table is available. Figure 2 is unchanged from R1.

## Rainfall alternatives
The station-level rainfall alternatives (recorded-value, proxy, half and full calendar-month fills, unfiltered
stations, blank-fraction adjustment) need the processed KMA daily station file, which is not redistributed.
Its SHA-256 is ac8a067dcb72fc102c1306f0a80f405e2bbb471141e6646153fffe282094b656. With that file, set
`NORO_KMA_DAILY=/path/to/file` before `run.py`; `code/rain.py` then builds the weekly summaries. Without it,
`r2.R` skips those five specifications and uses the recorded-value series from the v2.0.0 panel. All other
analyses run from the public inputs. Do not substitute another station file and describe it as the same source.

## Notes
Reported outbreaks and associated patients come from one surveillance system and are not independent
replications. Numerical libraries can change fitted values slightly; diagnose any difference before use.
No individual-level data are included.

## Licence
MIT for code.
