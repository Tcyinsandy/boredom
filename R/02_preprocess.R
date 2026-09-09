# =============================================================
# 02_preprocess.R
# Purpose: Clean and reshape every ingested source, for the
# whole dataset rather than only the subset analysed later.
# Every exclusion is recorded rather than silently applied.
# =============================================================

source(here::here("R", "00_setup.R"))

read_raw <- function(name) {
  path <- file.path(PATH_PROCESSED, paste0(name, ".rds"))
  if (!file.exists(path)) {
    stop("Missing ingested file: ", path,
         "\nRun R/01_ingest.R first.")
  }
  readRDS(path)
}

survey_2026_0702 <- read_raw("raw_survey_2026_0702")
survey_2026_0713 <- read_raw("raw_survey_2026_0713")
survey_2024      <- read_raw("raw_survey_2024")
balance_2026     <- read_raw("raw_balance_2026")
balance_2024     <- read_raw("raw_balance_2024")
trials_2026      <- read_raw("raw_trials_2026")
trials_2024      <- read_raw("raw_trials_2024")

# -------------------------------------------------------------
# 1. Participant ID normalisation
# IDs are entered by hand in three places (survey, folder name,
# file name) and differ in case, whitespace and Unicode form.
# German umlauts are stored as decomposed characters on macOS
# and composed characters elsewhere, so NFC normalisation is
# applied to keep the pipeline platform-independent.
# -------------------------------------------------------------
normalise_id <- function(x) {
  x |>
    as.character() |>
    stringr::str_trim() |>
    stringi::stri_trans_nfc() |>
    toupper()
}

# -------------------------------------------------------------
# 1b. Known ID corrections
# Two participant codes lost their umlaut when the balance
# output was compiled (DO11UB30, DI16UB31). Each differs from a
# survey ID by exactly one character, with all others matching,
# so the mapping is unambiguous. Corrections are declared in
# config/id_corrections.csv rather than applied by hand, so the
# raw files stay untouched and every change is auditable.
# -------------------------------------------------------------
id_corrections <- readr::read_csv(
  file.path(PATH_CONFIG, "id_corrections.csv"), show_col_types = FALSE
) |>
  dplyr::mutate(
    as_recorded = normalise_id(as_recorded),
    corrected   = normalise_id(corrected)
  )

apply_id_corrections <- function(ids, src, yr) {
  map <- id_corrections |>
    dplyr::filter(source == src, year == yr)

  if (nrow(map) == 0) return(ids)

  # Each declared correction must match exactly one recorded ID.
  # A truncated code is short enough to match several rows, which
  # would silently merge two participants, so this is checked
  # rather than assumed.
  hits <- vapply(map$as_recorded, function(a) sum(ids == a, na.rm = TRUE),
                 integer(1))
  if (any(hits != 1)) {
    stop("ID correction did not match exactly one record for ",
         src, " ", yr, ": ",
         paste0(map$as_recorded[hits != 1], " (matched ", hits[hits != 1], ")",
                collapse = "; "))
  }

  idx <- match(ids, map$as_recorded)
  ifelse(is.na(idx), ids, map$corrected[idx])
}

# -------------------------------------------------------------
# 2. Survey column renaming via the codebooks in config/
# The two exports label the same questions differently: 2024
# uses LimeSurvey question codes, 2026 uses the full question
# text. The codebooks map both onto one naming scheme.
# -------------------------------------------------------------
codebook_2024 <- readr::read_csv(
  file.path(PATH_CONFIG, "codebook_2024.csv"), show_col_types = FALSE
)
codebook_2026 <- readr::read_csv(
  file.path(PATH_CONFIG, "codebook_2026.csv"), show_col_types = FALSE
)

apply_codebook_2024 <- function(df, cb) {
  missing <- setdiff(cb$source_name, names(df))
  if (length(missing) > 0) {
    stop("Columns listed in codebook_2024.csv are absent from the ",
         "2024 export:\n", paste(" -", missing, collapse = "\n"))
  }

  out <- df[, cb$source_name]
  names(out) <- cb$standard_name
  out
}

apply_codebook_2026 <- function(df, cb) {
  # The codebook addresses columns by position, because the full
  # question text contains commas, quotes and brackets. The
  # keyword check guards against the export layout changing.
  actual <- names(df)[cb$col_index]

  ok <- purrr::map2_lgl(
    actual, cb$match_keyword,
    ~ is.na(.y) || stringr::str_detect(.x, stringr::fixed(.y))
  )

  if (!all(ok)) {
    stop("Column positions in the 2026 export no longer match ",
         "codebook_2026.csv at index: ",
         paste(cb$col_index[!ok], collapse = ", "))
  }

  out <- df[, cb$col_index]
  names(out) <- cb$standard_name
  out
}

survey_2024_std <- apply_codebook_2024(survey_2024, codebook_2024) |>
  dplyr::mutate(
    year       = 2024,
    subject_id = apply_id_corrections(normalise_id(subject_id), "survey", 2024)
  )

survey_2026_std <- apply_codebook_2026(survey_2026_0713, codebook_2026) |>
  dplyr::mutate(
    year       = 2026,
    subject_id = apply_id_corrections(normalise_id(subject_id), "survey", 2026)
  )

# -------------------------------------------------------------
# 2b. Participant-level demographics
# Age, gender, height and weight are one value per participant,
# so they are stored separately from the long-format ratings
# rather than repeated across every block. Both codebooks map
# these four fields, so the table covers both years.
# -------------------------------------------------------------
demographics <- dplyr::bind_rows(
  survey_2024_std |>
    dplyr::select(year, subject_id, age, gender, height_cm, weight_kg),
  survey_2026_std |>
    dplyr::select(year, subject_id, age, gender, height_cm, weight_kg)
) |>
  dplyr::distinct(year, subject_id, .keep_all = TRUE)

saveRDS(demographics, file.path(PATH_PROCESSED, "demographics.rds"))

# -------------------------------------------------------------
# 3. Duplicate export check for 2026
# Two exports of the same survey exist. The later one is used;
# this verifies it really is a superset before discarding the
# earlier one.
# -------------------------------------------------------------
ids_0702 <- apply_id_corrections(
  normalise_id(survey_2026_0702[[8]]), "survey", 2026
)
ids_0713 <- survey_2026_std$subject_id

only_in_0702 <- setdiff(ids_0702, ids_0713)
if (length(only_in_0702) > 0) {
  warning("Participants present in the 07-02 export but not in 07-13: ",
          paste(only_in_0702, collapse = ", "))
}

# -------------------------------------------------------------
# 4. Effort ratings from wide to long
# One row per participant becomes one row per condition-label
# and block. Baseline is kept but has no matching balance
# measurement, since no recording was made during those 35 s.
# -------------------------------------------------------------
effort_to_long <- function(df) {
  df |>
    dplyr::select(year, subject_id, condition_order,
                  dplyr::starts_with("effort_")) |>
    tidyr::pivot_longer(
      cols      = dplyr::starts_with("effort_"),
      names_to  = c("condition_label", "block"),
      names_pattern = "effort_([AB])_(.+)",
      values_to = "effort"
    ) |>
    dplyr::mutate(effort = suppressWarnings(as.numeric(effort)))
}

effort_long <- dplyr::bind_rows(
  effort_to_long(survey_2024_std),
  effort_to_long(survey_2026_std)
)

# -------------------------------------------------------------
# 5. Resolve condition labels A/B to HB/LB
# The questionnaire labels the two podcasts A and B; which one
# was the high-boredom condition depends on the randomisation
# order recorded per participant.
# -------------------------------------------------------------
effort_long <- effort_long |>
  dplyr::mutate(
    order_clean = stringr::str_to_upper(stringr::str_trim(condition_order)),
    condition = dplyr::case_when(
      order_clean == "HB_LB" & condition_label == "A" ~ "HB",
      order_clean == "HB_LB" & condition_label == "B" ~ "LB",
      order_clean == "LB_HB" & condition_label == "A" ~ "LB",
      order_clean == "LB_HB" & condition_label == "B" ~ "HB",
      TRUE ~ NA_character_
    )
  )

unresolved <- effort_long |>
  dplyr::filter(is.na(condition)) |>
  dplyr::distinct(year, subject_id, condition_order)

# -------------------------------------------------------------
# 6. Balance parameters from wide to long
# Column names follow "{parameter} {condition}_t{trial}" in
# both years, so one function handles both.
# -------------------------------------------------------------
balance_to_long <- function(df, year) {
  df |>
    dplyr::mutate(
      subject_id = normalise_id(ID),
      subject_id = apply_id_corrections(subject_id, "balance", year)
    ) |>
    dplyr::select(-ID) |>
    tidyr::pivot_longer(
      cols      = dplyr::matches("(HB|LB)_t\\d+$"),
      names_to  = c("parameter", "condition", "trial"),
      names_pattern = "^(.+) (HB|LB)_t(\\d+)$",
      values_to = "value"
    ) |>
    dplyr::mutate(
      year  = year,
      trial = as.integer(trial),
      value = suppressWarnings(as.numeric(value))
    )
}

balance_long <- dplyr::bind_rows(
  balance_to_long(balance_2026, 2026),
  balance_to_long(balance_2024, 2024)
)

# -------------------------------------------------------------
# 7. Trial file quality flags
# The INCOMPLETE marker is written whenever the experimenter
# cancelled a trial, including cases that stopped only seconds
# early. File length is the more informative signal: complete
# trials cluster near the full 3.5 min recording.
# -------------------------------------------------------------
SIZE_THRESHOLD_BYTES <- 2e6

trials_all <- dplyr::bind_rows(trials_2026, trials_2024) |>
  dplyr::mutate(
    is_short = size_bytes < SIZE_THRESHOLD_BYTES,
    trial_num = as.integer(stringr::str_extract(trial_label, "\\d+"))
  )

# -------------------------------------------------------------
# 8. Data quality report
# -------------------------------------------------------------
quality_report <- list(
  survey_rows        = c(y2024 = nrow(survey_2024_std),
                         y2026 = nrow(survey_2026_std)),
  balance_subjects   = c(y2024 = nrow(balance_2024),
                         y2026 = nrow(balance_2026)),
  effort_missing     = sum(is.na(effort_long$effort)),
  condition_unresolved = nrow(unresolved),
  trials_piloting    = sum(trials_all$is_piloting),
  trials_incomplete  = sum(trials_all$is_incomplete),
  trials_short       = sum(trials_all$is_short)
)

saveRDS(effort_long,    file.path(PATH_PROCESSED, "clean_effort_long.rds"))
saveRDS(balance_long,   file.path(PATH_PROCESSED, "clean_balance_long.rds"))
saveRDS(trials_all,     file.path(PATH_PROCESSED, "clean_trials.rds"))
saveRDS(quality_report, file.path(PATH_PROCESSED, "quality_report.rds"))

message(
  "Preprocessing complete.\n",
  "  Effort observations: ", nrow(effort_long), "\n",
  "  Balance observations: ", nrow(balance_long), "\n",
  "  Effort values missing: ", quality_report$effort_missing, "\n",
  "  Unresolved A/B mapping: ", quality_report$condition_unresolved, "\n",
  "  Trial files flagged short: ", quality_report$trials_short
)