# =============================================================
# 03_subset_analysis.R
# Purpose: Build the analysis subset for the research question
# "Do higher effort scores correlate with increased body sway?"
# and fit the models. Every row dropped is counted, so the path
# from the full dataset to the analysed subset is auditable.
# =============================================================

source(here::here("R", "00_setup.R"))

library(lme4)
library(lmerTest)

effort_long  <- readRDS(file.path(PATH_PROCESSED, "clean_effort_long.rds"))
balance_long <- readRDS(file.path(PATH_PROCESSED, "clean_balance_long.rds"))

# -------------------------------------------------------------
# 1. Effort ratings that have a matching sway measurement
# Ratings are retrospective: the rating given after block N
# refers to the block just completed, so effort_N pairs with
# trial N. The baseline rating is excluded here because no
# balance recording was made during the 35 s baseline segment;
# it is retained separately as a per-participant covariate.
# -------------------------------------------------------------
effort_blocks <- effort_long |>
  dplyr::filter(block %in% c("1", "2", "3", "4")) |>
  dplyr::mutate(trial = as.integer(block)) |>
  dplyr::select(year, subject_id, condition, trial, effort)

effort_baseline <- effort_long |>
  dplyr::filter(block == "baseline") |>
  dplyr::select(year, subject_id, condition,
                effort_baseline = effort)

# -------------------------------------------------------------
# 1b. Rating range validation
# The verbal scale runs from 0 to 10, as stated in the survey
# instructions. Values outside that range cannot be genuine
# responses and are set to missing rather than deleted, so the
# count of affected observations stays visible in the attrition
# table.
# -------------------------------------------------------------
EFFORT_MIN <- 0
EFFORT_MAX <- 10

out_of_range <- effort_blocks |>
  dplyr::filter(!is.na(effort),
                effort < EFFORT_MIN | effort > EFFORT_MAX)

effort_blocks <- effort_blocks |>
  dplyr::mutate(
    effort = dplyr::if_else(
      !is.na(effort) & (effort < EFFORT_MIN | effort > EFFORT_MAX),
      NA_real_, effort
    )
  )

# -------------------------------------------------------------
# 2. Sway outcome
# rms_total is the primary outcome: it is the most direct
# operationalisation of body sway, combining the periodic and
# random components of centre-of-mass deviation.
# RemnantPower is carried along for an exploratory analysis of
# where any effect might sit; it captures non-periodic sway
# that is not driven by external stimuli, which is the
# component most plausibly linked to effort in a visually
# static environment.
# -------------------------------------------------------------
sway <- balance_long |>
  dplyr::filter(parameter %in% c("rms_total", "RemnantPower")) |>
  tidyr::pivot_wider(
    id_cols     = c(year, subject_id, condition, trial),
    names_from  = parameter,
    values_from = value
  )

# -------------------------------------------------------------
# 3. Join and record attrition
# -------------------------------------------------------------
paired <- dplyr::inner_join(
  effort_blocks, sway,
  by = c("year", "subject_id", "condition", "trial")
) |>
  dplyr::left_join(
    effort_baseline,
    by = c("year", "subject_id", "condition")
  )

n_paired <- nrow(paired)

analysis_data <- paired |>
  dplyr::filter(!is.na(effort), !is.na(rms_total)) |>
  dplyr::mutate(
    subject_id = factor(subject_id),
    condition  = factor(condition, levels = c("LB", "HB")),
    year       = factor(year)
  )

attrition <- tibble::tibble(
  step = c("Effort ratings for blocks 1-4",
           "Ratings outside the 0-10 scale, set to missing",
           "Matched to a sway measurement",
           "Both effort and rms_total present"),
  n    = c(nrow(effort_blocks), nrow(out_of_range),
           n_paired, nrow(analysis_data))
)

# -------------------------------------------------------------
# 4. Descriptives
# -------------------------------------------------------------
descriptives <- analysis_data |>
  dplyr::summarise(
    n_obs         = dplyr::n(),
    n_subjects    = dplyr::n_distinct(subject_id),
    effort_mean   = mean(effort),
    effort_sd     = sd(effort),
    effort_min    = min(effort),
    effort_max    = max(effort),
    rms_mean      = mean(rms_total),
    rms_sd        = sd(rms_total)
  )

descriptives_by_cell <- analysis_data |>
  dplyr::group_by(condition, trial) |>
  dplyr::summarise(
    n           = dplyr::n(),
    effort_mean = mean(effort),
    effort_sd   = sd(effort),
    rms_mean    = mean(rms_total),
    rms_sd      = sd(rms_total),
    .groups     = "drop"
  )

# -------------------------------------------------------------
# 5. Models
# Each participant contributes up to eight observations, so a
# random intercept per participant accounts for the resulting
# non-independence.
#
# M1 addresses the research question directly.
# M2 adds the design factors as covariates, to test whether any
# effort-sway association survives once the boredom
# manipulation, time on task and data collection year are held
# constant.
# -------------------------------------------------------------
m1 <- lmerTest::lmer(
  rms_total ~ effort + (1 | subject_id),
  data = analysis_data
)

m2 <- lmerTest::lmer(
  rms_total ~ effort + condition + trial + year + (1 | subject_id),
  data = analysis_data
)

# Exploratory: does the association sit in the non-periodic
# component of sway? Not a confirmatory test.
m_exploratory <- lmerTest::lmer(
  RemnantPower ~ effort + (1 | subject_id),
  data = dplyr::filter(analysis_data, !is.na(RemnantPower))
)

# -------------------------------------------------------------
# 5b. Sensitivity analyses
# The residual distribution of M1 is right-skewed with a
# maximum standardised residual near 10. Inspection shows the
# largest residuals cluster in a single participant whose sway
# values are several times the sample median, rather than being
# scattered across the data. Three checks are therefore run to
# establish whether the null result depends on distributional
# assumptions or on individual participants.
# -------------------------------------------------------------

# (a) Log transform. RMS values are bounded below at zero and
# right-skewed, so a log scale is the natural one for them.
m1_log <- lmerTest::lmer(
  log(rms_total) ~ effort + (1 | subject_id),
  data = analysis_data
)

# (b) Exclude observations more than 3 SD above the mean.
sd_threshold <- mean(analysis_data$rms_total) +
  3 * sd(analysis_data$rms_total)

data_no_outliers <- analysis_data |>
  dplyr::filter(rms_total <= sd_threshold)

m1_no_outliers <- lmerTest::lmer(
  rms_total ~ effort + (1 | subject_id),
  data = data_no_outliers
)

# (c) Exclude any participant contributing an extreme value,
# since the largest residuals were concentrated in one person
# rather than spread across the sample.
extreme_subjects <- analysis_data |>
  dplyr::filter(rms_total > sd_threshold) |>
  dplyr::pull(subject_id) |>
  unique()

data_no_extreme_subj <- analysis_data |>
  dplyr::filter(!subject_id %in% extreme_subjects)

m1_no_extreme_subj <- lmerTest::lmer(
  rms_total ~ effort + (1 | subject_id),
  data = data_no_extreme_subj
)

# Collect the effort estimate from each specification so the
# report can state plainly whether the conclusion is stable.
extract_effort <- function(model, label, data) {
  co <- summary(model)$coefficients["effort", ]
  tibble::tibble(
    specification = label,
    n_obs         = nrow(data),
    n_subjects    = dplyr::n_distinct(data$subject_id),
    estimate      = co[["Estimate"]],
    std_error     = co[["Std. Error"]],
    t_value       = co[["t value"]],
    p_value       = co[["Pr(>|t|)"]]
  )
}

sensitivity <- dplyr::bind_rows(
  extract_effort(m1, "Primary model", analysis_data),
  extract_effort(m2, "With design covariates", analysis_data),
  extract_effort(m1_log, "Log-transformed outcome", analysis_data),
  extract_effort(m1_no_outliers, "Outlying observations removed",
                 data_no_outliers),
  extract_effort(m1_no_extreme_subj, "Outlying participants removed",
                 data_no_extreme_subj)
)

# -------------------------------------------------------------
# 6. Save
# -------------------------------------------------------------
saveRDS(analysis_data,        file.path(PATH_PROCESSED, "analysis_data.rds"))
saveRDS(attrition,            file.path(PATH_PROCESSED, "attrition.rds"))
saveRDS(descriptives,         file.path(PATH_PROCESSED, "descriptives.rds"))
saveRDS(descriptives_by_cell, file.path(PATH_PROCESSED, "descriptives_by_cell.rds"))
saveRDS(list(m1 = m1, m2 = m2, exploratory = m_exploratory,
             m1_log = m1_log, m1_no_outliers = m1_no_outliers,
             m1_no_extreme_subj = m1_no_extreme_subj),
        file.path(PATH_PROCESSED, "models.rds"))
saveRDS(sensitivity, file.path(PATH_PROCESSED, "sensitivity.rds"))

message(
  "Analysis complete.\n",
  "  Observations: ", nrow(analysis_data), "\n",
  "  Participants: ", dplyr::n_distinct(analysis_data$subject_id), "\n",
  "  M1 effort estimate: ",
  round(summary(m1)$coefficients["effort", "Estimate"], 5), "\n",
  "  M1 p-value: ",
  round(summary(m1)$coefficients["effort", "Pr(>|t|)"], 4)
)