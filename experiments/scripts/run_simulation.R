# Run from the experiments/ directory.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1L || length(args) > 3L) {
  stop("Usage: Rscript scripts/run_simulation.R <quick|pilot|eden_check|arxiv_v1> [workers] [run_id]")
}
profile <- args[1L]
stopifnot(profile %in% c(
  "quick",
  "pilot",
  "eden_check",
  "arxiv_v1"
))
workers <- if (length(args) >= 2L) as.integer(args[2L]) else 1L
run_id <- if (length(args) >= 3L) args[3L] else profile
stopifnot(length(workers) == 1L, !is.na(workers), workers >= 1L,
          grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$", run_id))
if (.Platform$OS.type == "windows" && workers > 1L) {
  stop("This fork-based runner supports multiple workers on macOS/Linux only.")
}
allocated <- Sys.getenv("SLURM_CPUS_PER_TASK", unset = "")
if (nzchar(allocated)) {
  stopifnot(!is.na(as.integer(allocated)), workers <= as.integer(allocated))
}

stopifnot(packageVersion("gips") == "1.3.1",
          packageVersion("gipsDA") == "1.0.0")
source("R/baselines/LDAmod.R")
source("R/baselines/QDAmod.R")
for (f in c("generate_covariance", "generate_scenarios", "generate_data",
            "oracle", "models", "metrics", "evaluate", "simulation",
            "design", "runner")) {
  source(file.path("R", paste0(f, ".R")))
}
source(file.path("config", paste0(profile, ".R")))
run_dir <- file.path("results", "runs", run_id)
dir.create(run_dir, recursive = TRUE, showWarnings = FALSE)

# Do not start two processes using the same run ID simultaneously.
run_lock <- file.path(run_dir, ".running")
if (!dir.create(run_lock, showWarnings = FALSE)) {
  stop("Run is locked: ", run_lock,
       ". Verify no worker is running before removing a stale lock.")
}
tryCatch({
  writeLines(c(paste("job_id:", Sys.getenv("SLURM_JOB_ID", "local")),
               paste("host:", Sys.info()[["nodename"]]),
               paste("pid:", Sys.getpid()),
               paste("started:", format(Sys.time(), usetz = TRUE))),
             file.path(run_lock, "owner.txt"))
  design <- prepare_run(config, profile, run_dir)
  message("DGPs: ", nrow(design$dgps),
          " | blocks: ", nrow(design$blocks),
          " | fits: ", nrow(design$tasks) * nrow(get_model_specs()))
  run_campaign(design, config, run_dir, workers)
}, finally = unlink(run_lock, recursive = TRUE))
