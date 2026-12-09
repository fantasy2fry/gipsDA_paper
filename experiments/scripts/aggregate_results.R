args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L, grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$", args[1L]))
run_dir <- file.path("results", "runs", args[1L])
manifest <- readRDS(file.path(run_dir, "manifest.rds"))
design <- manifest$signature$design
source("R/runner.R")
source("R/models.R")
paths <- vapply(design$blocks$block_id, function(id) {
  checkpoint_path(run_dir, id)
}, character(1))
finished <- file.exists(paths)
cat(sprintf("Completed blocks: %d/%d\n", sum(finished), length(paths)))
if (!any(finished)) stop("No completed checkpoints.")

results <- do.call(rbind, lapply(paths[finished], readRDS))
rownames(results) <- NULL
expected_tasks <- design$tasks$task_id[design$tasks$block_id %in%
                                        design$blocks$block_id[finished]]
stopifnot(setequal(results$task_id, expected_tasks),
          !anyDuplicated(results[c("task_id", "model")]),
          nrow(results) == length(expected_tasks) * nrow(get_model_specs()))
results <- results[order(results$task_id,
                         match(results$model, get_model_specs()$model)), ]
write.csv(results, file.path(run_dir, "results.csv"), row.names = FALSE)
saveRDS(results, file.path(run_dir, "results.rds"))

# Diagnostic summaries, not final scientific estimates.
print(with(results, table(model, status)))
cat("\nCalibration status (one row per DGP):\n")
print(table(unique(results[c("dgp_id", "calibration_status")])$calibration_status))
cat("\nFit time by dimension and method (seconds; successful fits only):\n")
ok <- results[results$fit_success, ]
if (nrow(ok)) print(aggregate(fit_time_sec ~ p + model, ok, median))
cat("\nResults written to: ", file.path(run_dir, "results.csv"), "\n", sep = "")
if (!all(finished)) warning("Partial run: results include completed blocks only.")
