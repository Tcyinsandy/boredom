# =============================================================
# 04_figures_tables.R
# Purpose: Produce the figures and tables reported in the paper
# from the fitted models, plus one exploratory figure kept
# outside the report.
# =============================================================

source(here::here("R", "00_setup.R"))

library(ggplot2)

analysis_data <- readRDS(file.path(PATH_PROCESSED, "analysis_data.rds"))
sensitivity   <- readRDS(file.path(PATH_PROCESSED, "sensitivity.rds"))
descriptives  <- readRDS(file.path(PATH_PROCESSED, "descriptives.rds"))
desc_by_cell  <- readRDS(file.path(PATH_PROCESSED, "descriptives_by_cell.rds"))
attrition     <- readRDS(file.path(PATH_PROCESSED, "attrition.rds"))
models        <- readRDS(file.path(PATH_PROCESSED, "models.rds"))
demographics  <- readRDS(file.path(PATH_PROCESSED, "demographics.rds"))

dir.create(PATH_OUT, showWarnings = FALSE, recursive = TRUE)
PATH_EXPLORATORY <- file.path(PATH_OUT, "exploratory")
dir.create(PATH_EXPLORATORY, showWarnings = FALSE, recursive = TRUE)

theme_paper <- theme_minimal(base_size = 11) +
  theme(
    panel.grid.minor = element_blank(),
    plot.title       = element_text(face = "bold", size = 12),
    plot.caption     = element_text(hjust = 0, colour = "grey30")
  )

# -------------------------------------------------------------
# Figure 1. Effort against sway
# Thin grey lines give each participant's own slope, so that
# within-person association is visible separately from
# between-person differences in overall sway level. The heavy
# line is the fixed effect from the primary model.
# -------------------------------------------------------------
m1 <- models$m1
effort_grid <- data.frame(
  effort = seq(min(analysis_data$effort), max(analysis_data$effort),
               length.out = 100)
)
effort_grid$rms_ap <- predict(m1, newdata = effort_grid, re.form = NA)

fig1 <- ggplot(analysis_data, aes(x = effort, y = rms_ap)) +
  geom_point(alpha = 0.35, size = 1.6, colour = "grey30") +
  geom_smooth(aes(group = subject_id), method = "lm", se = FALSE,
              linewidth = 0.3, colour = "grey65", formula = y ~ x) +
  geom_line(data = effort_grid, linewidth = 1.1, colour = "#1f4e79") +
    scale_x_continuous(breaks = seq(0, 10, by = 2), limits = c(-0.5, 10.5)) +
    labs(
    title = NULL,
    x     = "Effort rating (0-10)",
    y     = "AP sway velocity (deg/s)"
  ) +
  theme_paper

ggsave(file.path(PATH_OUT, "figure_01_effort_sway.png"), fig1,
       width = 6.5, height = 4.0, dpi = 300)

# -------------------------------------------------------------
# Figure 2. Sensitivity of the effort estimate
# Each row is one model specification. Bars are 95% confidence
# intervals for the effort coefficient.
# -------------------------------------------------------------
sens_plot <- sensitivity |>
  dplyr::mutate(
    ci_low  = estimate - 1.96 * std_error,
    ci_high = estimate + 1.96 * std_error,
    specification = factor(specification, levels = rev(specification))
  )

fig2 <- ggplot(sens_plot, aes(x = estimate, y = specification)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey50") +
    geom_errorbar(aes(xmin = ci_low, xmax = ci_high),
                orientation = "y", width = 0.18, colour = "grey30") +
  geom_point(size = 2.4, colour = "#1f4e79") +
    labs(
    title = NULL,
    x     = "Change in AP sway velocity per effort point (deg/s)",
    y     = NULL
  ) +
  theme_paper

ggsave(file.path(PATH_OUT, "figure_02_sensitivity.png"), fig2,
       width = 6.5, height = 3.0, dpi = 300)

# -------------------------------------------------------------
# Table 1. Primary model coefficients
# -------------------------------------------------------------
coefs_to_table <- function(model, label) {
  co <- summary(model)$coefficients
  tibble::tibble(
    model     = label,
    term      = rownames(co),
    estimate  = round(co[, "Estimate"], 5),
    std_error = round(co[, "Std. Error"], 5),
    df        = round(co[, "df"], 1),
    t_value   = round(co[, "t value"], 3),
    p_value   = round(co[, "Pr(>|t|)"], 4)
  )
}

table_models <- dplyr::bind_rows(
  coefs_to_table(models$m1, "M1: effort only"),
  coefs_to_table(models$m2, "M2: with design covariates")
)

readr::write_csv(table_models,
                 file.path(PATH_OUT, "table_01_model_coefficients.csv"))

# -------------------------------------------------------------
# Supporting tables
# -------------------------------------------------------------
sensitivity_rounded <- sensitivity |>
  dplyr::mutate(
    estimate  = round(estimate, 3),
    std_error = round(std_error, 3),
    t_value   = round(t_value, 2),
    p_value   = round(p_value, 3)
  )

readr::write_csv(sensitivity_rounded,
                 file.path(PATH_OUT, "table_02_sensitivity.csv"))
readr::write_csv(desc_by_cell,
                 file.path(PATH_OUT, "table_03_descriptives_by_cell.csv"))
readr::write_csv(descriptives,
                 file.path(PATH_OUT, "table_04_descriptives_overall.csv"))
readr::write_csv(attrition,
                 file.path(PATH_OUT, "table_05_attrition.csv"))

# -------------------------------------------------------------
# Table 6. Demographics of the analysed sample
# Restricted to the participants who contribute at least one
# observation to the analysis, so the table describes the sample
# the models were actually fitted to. Age, height and weight are
# self-reported in the pre-session questionnaire. The counts are
# reshaped into one row per variable and one column per wave, so
# the table can be typeset directly.
# -------------------------------------------------------------
analysed_ids <- analysis_data |>
  dplyr::distinct(year, subject_id) |>
  dplyr::mutate(year = as.numeric(as.character(year)))

demo_analysed <- demographics |>
  dplyr::semi_join(analysed_ids, by = c("year", "subject_id"))

demo_by_year <- demo_analysed |>
  dplyr::group_by(year) |>
  dplyr::summarise(
    `n`                  = as.character(dplyr::n()),
    `Age, M (SD)`        = sprintf("%.1f (%.1f)", mean(age, na.rm = TRUE),
                                                  sd(age, na.rm = TRUE)),
    `Age, range`         = sprintf("%d–%d", min(age, na.rm = TRUE),
                                            max(age, na.rm = TRUE)),
    `Male / female`      = sprintf("%d / %d", sum(gender == "männlich", na.rm = TRUE),
                                              sum(gender == "weiblich", na.rm = TRUE)),
    `Height in cm, M (SD)` = sprintf("%.1f (%.1f)", mean(height_cm, na.rm = TRUE),
                                                    sd(height_cm, na.rm = TRUE)),
    `Weight in kg, M (SD)` = sprintf("%.1f (%.1f)", mean(weight_kg, na.rm = TRUE),
                                                    sd(weight_kg, na.rm = TRUE)),
    .groups = "drop"
  )

# Any gender label other than the two expected ones would be
# silently dropped by the counts above, so this is checked.
unexpected_gender <- setdiff(unique(demo_analysed$gender),
                             c("männlich", "weiblich", NA))
if (length(unexpected_gender) > 0) {
  stop("Unexpected gender label(s) in the analysed sample: ",
       paste(unexpected_gender, collapse = ", "))
}

demographics_table <- demo_by_year |>
  tidyr::pivot_longer(-year, names_to = "Variable", values_to = "value") |>
  tidyr::pivot_wider(names_from = year, values_from = value,
                     names_prefix = "Wave ")

readr::write_csv(demographics_table,
                 file.path(PATH_OUT, "table_06_demographics.csv"))

# -------------------------------------------------------------
# Exploratory, not reported: sway by boredom condition
# Kept out of the report because the research question concerns
# effort rather than the boredom manipulation.
# -------------------------------------------------------------
fig_explore <- ggplot(analysis_data,
                      aes(x = condition, y = rms_ap, fill = condition)) +
  geom_boxplot(width = 0.5, outlier.alpha = 0.4, alpha = 0.7) +
  facet_wrap(~ year) +
  scale_fill_manual(values = c(LB = "#a6c8e0", HB = "#1f4e79"),
                    guide = "none") +
  labs(
    title = "Total sway by boredom condition and year",
    x     = "Condition",
    y     = "Total RMS sway deviation"
  ) +
  theme_paper

ggsave(file.path(PATH_EXPLORATORY, "sway_by_condition.png"), fig_explore,
       width = 6, height = 4, dpi = 300)

message(
  "Figures and tables written to ", PATH_OUT, "\n",
  "  figure_01_effort_sway.png\n",
  "  figure_02_sensitivity.png\n",
  "  table_01 to table_06 (.csv)\n",
  "  exploratory/sway_by_condition.png"
)
