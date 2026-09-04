# run_all.R -------------------------------------------------------------
# Master script. Reproduces every output in output/ from the raw data.
# Requires a fresh R session, started from the project root.
# See README.md for how to obtain and place the raw data.

t_start <- Sys.time()

scripts <- c(
  "R/00_setup.R",
  "R/01_ingest.R",
  "R/02_preprocess.R",
  "R/03_subset_analysis.R",
  "R/04_figures_tables.R"
)

for (s in scripts) {
  cat("\n===== Running", s, "=====\n")
  source(s)
}

cat("\nFinished in",
    round(difftime(Sys.time(), t_start, units = "mins"), 2),
    "minutes\n")