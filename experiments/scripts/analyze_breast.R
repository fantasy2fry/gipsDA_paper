# Run from experiments/: Rscript scripts/analyze_breast.R RUN_ID
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L, grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$", args[1]))
source("analysis/common.R")
source("analysis/breast.R")
run_breast_analysis(args[1])
