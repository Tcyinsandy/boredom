# =============================================================
# 01_ingest.R
# Purpose: Read every raw data source into memory without
# altering the source files, and write one .rds per source to
# data/processed/. No merging or filtering happens here; that
# is the job of 02_preprocess.R.
# =============================================================

source(here::here("R", "00_setup.R"))

dir.create(PATH_PROCESSED, showWarnings = FALSE, recursive = TRUE)

# -------------------------------------------------------------
# Helper: fail loudly if an expected file is missing
# -------------------------------------------------------------
require_file <- function(path) {
  if (!file.exists(path)) {
    stop("Expected raw file not found: ", path,
         "\nCheck that the raw data was placed as described in README.")
  }
  path
}

# -------------------------------------------------------------
# 1. LimeSurvey 2026 (two exports of the same survey)
# -------------------------------------------------------------
read_survey_2026 <- function(filename) {
  path <- require_file(file.path(PATH_2026_SURVEY, filename))
  readr::read_csv(path, show_col_types = FALSE, name_repair = "unique")
}

survey_2026_0702 <- read_survey_2026("20260702_results-survey665152.csv")
survey_2026_0713 <- read_survey_2026("20260713_results-survey665152.csv")

# -------------------------------------------------------------
# 2. LimeSurvey 2024
# This export wraps each line in an extra pair of quotes and
# doubles all inner quotes, so read_csv() would parse each line
# as a single column. The text is repaired in memory only.
# -------------------------------------------------------------
read_survey_2024 <- function() {
  path <- require_file(
    file.path(PATH_2024, "results-limesurvey_Balance_VR.csv")
  )

  lines <- readLines(path, encoding = "UTF-8", warn = FALSE)

  lines_fixed <- lines |>
    stringr::str_remove("^\"") |>
    stringr::str_remove("\"$") |>
    stringr::str_replace_all('""', '"')

  readr::read_csv(I(lines_fixed), show_col_types = FALSE,
                  name_repair = "unique")
}

survey_2024 <- read_survey_2024()

# -------------------------------------------------------------
# 3. Balance parameter outputs (both years, identical layout)
# Wide format: one row per participant, 6 parameters x 2
# conditions x 4 trials.
# -------------------------------------------------------------
balance_2026 <- readxl::read_excel(
  require_file(file.path(PATH_2026_BALANCE, "balance_output_2026.xlsx"))
)

balance_2024 <- readxl::read_excel(
  require_file(file.path(PATH_2024, "Balance_output.xlsx"))
)

# -------------------------------------------------------------
# 4. Trial-level tracking files: inventory, not contents
# The per-trial CSVs hold high-frequency position and rotation
# traces (~4.7 GB across both years). The sway parameters used
# in this project were already derived from them by the
# supervisors (section 3 above), so loading the traces would
# add nothing to the analysis and would exhaust memory. What is
# needed from them is structural: which trials exist, which are
# flagged INCOMPLETE, and whether IDs match their folders.
# -------------------------------------------------------------
inventory_trials <- function(root, year) {
  files <- list.files(root, pattern = "\\.csv$", recursive = TRUE)

  tibble::tibble(
    year          = year,
    relative_path = files,
    folder        = dirname(files),
    filename      = basename(files),
    size_bytes    = file.size(file.path(root, files)),
    is_incomplete = stringr::str_detect(filename, stringr::fixed("INCOMPLETE")),
    trial_label   = stringr::str_extract(filename, "(?i)_t\\d+"),
    condition     = stringr::str_extract(filename, "_(HB|LB)_"),
    # Pilot and test sessions appear under different names across years:
    # 2024 uses a "00_Data from Piloting" folder, 2026 uses "Testing",
    # and some pilot folders sit outside either (sPilotK_B_LB, sdemo1).
    # Matching on keywords rather than folder path catches all of them.
    is_piloting   = stringr::str_detect(
      relative_path,
      stringr::regex("Piloting|Testing|Pilot|demo|TEST", ignore_case = TRUE)
    )
  )
}

trials_2026 <- inventory_trials(PATH_2026_BALANCE, 2026)
trials_2024 <- inventory_trials(PATH_2024, 2024)

# -------------------------------------------------------------
# 5. PsychoPy logs
# Ingested for completeness. The movement counters they contain
# (Counter_Head / Arms / Legs / Other) are outside the scope of
# this research question and are not analysed.
# Only the .csv files are read; the accompanying .log and
# .psydat files hold the same events in PsychoPy-internal
# formats that R cannot parse.
# -------------------------------------------------------------
inventory_psychopy <- function(root, year) {
  files <- list.files(root, pattern = "\\.csv$", recursive = TRUE)

  tibble::tibble(
    year          = year,
    relative_path = files,
    filename      = basename(files),
    size_bytes    = file.size(file.path(root, files))
  )
}

psychopy_2026 <- inventory_psychopy(PATH_2026_PSYCHOPY, 2026)

# -------------------------------------------------------------
# 6. Write one .rds per source
# -------------------------------------------------------------
saveRDS(survey_2026_0702, file.path(PATH_PROCESSED, "raw_survey_2026_0702.rds"))
saveRDS(survey_2026_0713, file.path(PATH_PROCESSED, "raw_survey_2026_0713.rds"))
saveRDS(survey_2024,      file.path(PATH_PROCESSED, "raw_survey_2024.rds"))
saveRDS(balance_2026,     file.path(PATH_PROCESSED, "raw_balance_2026.rds"))
saveRDS(balance_2024,     file.path(PATH_PROCESSED, "raw_balance_2024.rds"))
saveRDS(trials_2026,      file.path(PATH_PROCESSED, "raw_trials_2026.rds"))
saveRDS(trials_2024,      file.path(PATH_PROCESSED, "raw_trials_2024.rds"))
saveRDS(psychopy_2026,    file.path(PATH_PROCESSED, "raw_psychopy_2026.rds"))

message(
  "Ingest complete.\n",
  "  Survey 2026 (07-02): ", nrow(survey_2026_0702), " rows\n",
  "  Survey 2026 (07-13): ", nrow(survey_2026_0713), " rows\n",
  "  Survey 2024:         ", nrow(survey_2024), " rows\n",
  "  Balance 2026:        ", nrow(balance_2026), " participants\n",
  "  Balance 2024:        ", nrow(balance_2024), " participants\n",
  "  Trial files 2026:    ", nrow(trials_2026), "\n",
  "  Trial files 2024:    ", nrow(trials_2024), "\n",
  "  PsychoPy files 2026: ", nrow(psychopy_2026)
)