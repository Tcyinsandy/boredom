# Self-Reported Effort and Postural Sway

A secondary analysis of the *Balance and Virtual Reality* study
conducted at the Human Performance Research Centre (HPRC),
University of Konstanz.

Author: Yin Chang
Supervisors: Lorenz Assländer, Maik Bieleke

## Research Question

Do higher "Effort" scores in the check-up questionnaire correlate
with increased body sway?

Effort was measured on a 0-10 scale after each measurement block.
It was not experimentally manipulated, so this is an observational
question asked of data collected for a different purpose.

## Requirements

- R 4.4.3
- renv 1.1.8 (the exact package versions are pinned in `renv.lock`)

All paths in the code are relative to the repository root, so no
path needs to be edited before running the pipeline.

## Setup

1. Clone this repository.

2. Obtain the raw data. The data are held on the University of
   Konstanz Nextcloud (`boredom_study_rawdata/`, 4.7 GB) and are
   not redistributed with this repository, since they are human
   participant data from the parent study. Supervisors with access
   to the shared folder can download it directly:

   https://cloud.uni-konstanz.de/index.php/apps/files/files/246028040?dir=/boredom_study_rawdata

   Access has been granted to Lorenz Assländer and Maik Bieleke.
   Anyone else should request access from Lorenz Assländer.

3. Place the four source folders into `data/raw/` so that it looks
   like this:

```
   data/raw/
   ├── 2024_raw_data/
   ├── 2026_balance/
   ├── 2026_limesurvey/
   └── 2026_psychopy/
```

4. Restore the R environment:

```r
   renv::restore()
```

5. Run the full pipeline from a clean R session:

```r
   source("run_all.R")
```

The raw files are never modified. Every correction is applied in
memory during import and is documented in `config/`.

## Data Sources

| Folder | Year | Content |
|---|---|---|
| `2024_raw_data/` | 2024 | LimeSurvey export, balance parameters, and trial recordings for the 2024 wave |
| `2026_balance/` | 2026 | Balance parameters computed from the motion capture recordings |
| `2026_limesurvey/` | 2026 | Questionnaire export, including the check-up ratings |
| `2026_psychopy/` | 2026 | Counts of observed participant movements, not used in this analysis |

The sway parameters were computed from the marker trajectories by
the parent study and are supplied with the data. The trial
recordings themselves are not read into R; only an inventory of
the files is built, since the parameters needed here are already
available.

## Pipeline

`run_all.R` runs the five scripts in order. They can also be run
individually, in the same order, in a clean session.

| Script | What it does |
|---|---|
| `R/00_setup.R` | Loads packages, defines the path constants, and checks that the raw data folders are present |
| `R/01_ingest.R` | Reads each source into one `.rds` file per source, without filtering or merging |
| `R/02_preprocess.R` | Cleans and reshapes the full dataset: identifier normalisation, codebook lookup, condition mapping, and rating validation |
| `R/03_subset_analysis.R` | Builds the analysis subset, fits the mixed models, and runs the sensitivity analyses |
| `R/04_figures_tables.R` | Writes the figures and tables to `output/` |

Preprocessing covers the whole dataset, not only the observations
that enter the models. The analysis subset is formed in
`03_subset_analysis.R`, and the steps that reduce the recorded
ratings to the analysed observations are reported in
`table_05_attrition.csv`.

## Configuration Files

| File | Purpose |
|---|---|
| `config/codebook_2024.csv` | Maps the 2024 questionnaire columns to variable names |
| `config/codebook_2026.csv` | Maps the 2026 questionnaire columns to variable names |
| `config/id_corrections.csv` | Documented corrections to participant identifiers, each required to match exactly one row |
| `config/excluded_ratings.csv` | Ratings invalidated by a documented session failure, set to missing rather than deleted |
| `config/data_notes.md` | Record of the data quality issues found in each wave |

## Analysis

The primary model is

```r
rms_ap ~ effort + (1 | subject_id)
```

fitted with `lmerTest::lmer()` on 300 observations from 41
participants. `rms_ap` is the root mean square of the
anterior-posterior centre-of-mass velocity over the 210 s
recording, in degrees per second. The AP axis is the axis the
paradigm is built around: the visual stimulus moves in the AP
direction, and the frequency-domain parameters supplied with the
data are computed from the AP signal alone.

A second model adds condition, trial, and wave as covariates, and
six specifications are compared in `table_02_sensitivity.csv`.

## Outputs

All files below are written to `output/` by `run_all.R`. The
directory is not tracked in Git, so it is created fresh on every
run.

File numbers follow the order in which the scripts produce the
files. Numbers in the report follow the order in which they are
first mentioned in the text. The two therefore do not match, and
the mapping is given here.

| File | Report |
|---|---|
| `table_01_model_coefficients.csv` | Reported in the text of the Results section |
| `table_02_sensitivity.csv` | Table 3 |
| `table_03_descriptives_by_cell.csv` | Not reported |
| `table_04_descriptives_overall.csv` | Not reported |
| `table_05_attrition.csv` | Table 2 |
| `table_06_demographics.csv` | Table 1 |
| `figure_01_effort_sway.png` | Figure 1 |
| `figure_02_sensitivity.png` | Figure 2 |
| `exploratory/sway_by_condition.png` | Not reported |

Descriptive statistics are given in the text of the Results
section rather than as a table, so `table_03` and `table_04`
support that text without appearing in the report themselves.
Figures are saved without captions, because the notes belong to
the typeset figures in the report.

## Report

The report is in `report/Report_YinChang.pdf`.

## Repository Structure

```
BOREDOM/
├── R/                  pipeline scripts
├── config/             codebooks and documented corrections
├── data/raw/           raw data, not tracked (see Setup)
├── data/processed/     intermediate files, not tracked
├── output/             figures and tables, not tracked
├── report/             the report
├── run_all.R           entry point
└── renv.lock           pinned package versions
```