# =============================================================
# 00_setup.R
# Purpose: Load required packages and define global path constants.
# This script performs no data processing. It is sourced by all
# other scripts so that paths are defined in exactly one place.
# =============================================================

# ---- Packages ----
library(here)      # builds paths relative to the project root
library(readr)     # read_csv()
library(readxl)    # read_excel()
library(dplyr)     # data manipulation
library(tidyr)     # reshaping between wide and long format
library(stringr)   # string handling for column matching

# ---- Path constants ----
# All raw data lives outside the Git repository and must be
# downloaded separately (see README).
PATH_RAW <- here("data", "raw")

PATH_2026_SURVEY   <- file.path(PATH_RAW, "2026_limesurvey")
PATH_2026_BALANCE  <- file.path(PATH_RAW, "2026_balance")
PATH_2026_PSYCHOPY <- file.path(PATH_RAW, "2026_psychopy")
PATH_2024          <- file.path(PATH_RAW, "2024_raw_data")

PATH_CONFIG    <- here("config")            # codebooks, mapping tables
PATH_PROCESSED <- here("data", "processed") # intermediate outputs
PATH_OUT       <- here("output")            # figures and tables

# ---- Validation ----
# Fail early and explicitly if the raw data has not been placed
# correctly, rather than letting later scripts fail obscurely.
required_paths <- c(
  PATH_2026_SURVEY,
  PATH_2026_BALANCE,
  PATH_2026_PSYCHOPY,
  PATH_2024
)

missing_paths <- required_paths[!dir.exists(required_paths)]

if (length(missing_paths) > 0) {
  stop(
    "Missing raw data folder(s):\n",
    paste(" -", missing_paths, collapse = "\n"),
    "\nPlease follow the README to download the raw data ",
    "and place it into data/raw/."
  )
}

message("Setup complete. All raw data folders found.")