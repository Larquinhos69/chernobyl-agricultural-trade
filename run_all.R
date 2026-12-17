# Run from repository root: Rscript run_all.R workbook|raw|raw-build|robustness [workbook path]
args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args)) args[[1]] else "workbook"
if (!mode %in% c("workbook", "raw", "raw-build", "robustness")) stop("Unknown run mode: ", mode)
source("config/settings.R")
for (p in c("dplyr", "tidyr", "readr", "readxl", "stringr", "pdftools", "fixest", "ggplot2", "broom")) {
  if (!requireNamespace(p, quietly = TRUE)) stop("Run Rscript install_packages.R first; missing ", p)
}
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(readr); library(stringr); library(ggplot2)})
for (f in sort(list.files("R", pattern = "[.]R$", full.names = TRUE))) source(f)
dir.create(DERIVED, recursive = TRUE, showWarnings = FALSE)
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
if (mode %in% c("raw", "raw-build")) {
  panel <- build_raw_panel()
} else {
  panel <- load_workbook(if (length(args) >= 2) args[[2]] else WORKBOOK)
}
if (mode != "raw-build") {
  panel <- prepare_analysis(panel)
  write_csv(panel, file.path(DERIVED, "analysis_panel.csv"))
  if (mode == "robustness") {
    run_robustness(panel)
  } else {
    models <- fit_main_models(panel)
    export_results(panel, models)
  }
}
writeLines(capture.output(sessionInfo()), file.path(OUT, "session_info.txt"))
