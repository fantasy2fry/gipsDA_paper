# Run from experiments/: Rscript scripts/run_breast.R <quick|full> [workers] [run_id]
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 1L, length(args) <= 3L)
profile <- args[1L]
workers <- if (length(args) >= 2L) as.integer(args[2L]) else 1L
run_id <- if (length(args) >= 3L) args[3L] else paste0("breast-", profile)
stopifnot(profile %in% c("quick", "full"), !is.na(workers), workers >= 1L,
          grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$", run_id))
if (.Platform$OS.type == "windows" && workers > 1L) {
  stop("Fork workers require macOS/Linux; use one worker on Windows.")
}
allocated <- Sys.getenv("SLURM_CPUS_PER_TASK", "")
if (nzchar(allocated)) stopifnot(workers <= as.integer(allocated))

stopifnot(packageVersion("gips") == "1.3.1", packageVersion("gipsDA") == "1.0.0")
source("config/breast.R")
source("scripts/breast_design.R")
source("R/baselines/LDAmod.R")
source("R/baselines/QDAmod.R")
source("R/models.R")
source("R/metrics.R")
source("R/evaluate.R")
source("R/runner.R") # reuse atomic_save_rds() only

main <- function() {
  config <- get_breast_config(profile)
  stopifnot(config$preprocessing == "raw", config$prior_policy == "training_proportions")
  data <- read_breast(config$data_path)
  design <- make_breast_design(data, config)
  specs <- get_model_specs()
  stopifnot(nrow(specs) == 10L, !anyDuplicated(specs$model))

  root <- file.path("results", "real_data", run_id)
  dir.create(root, recursive = TRUE, showWarnings = FALSE)
  lock <- file.path(root, ".running")
  if (!dir.create(lock, showWarnings = FALSE)) stop("Run is locked: ", lock)
  on.exit(unlink(lock, recursive = TRUE), add = TRUE)
  writeLines(c(paste("host:", Sys.info()[["nodename"]]),
               paste("pid:", Sys.getpid()),
               paste("job_id:", Sys.getenv("SLURM_JOB_ID", "local"))),
             file.path(lock, "owner.txt"))

  paths <- c("config/breast.R", "scripts/breast_design.R", "scripts/run_breast.R",
             "R/baselines/LDAmod.R", "R/baselines/QDAmod.R", "R/models.R",
             "R/metrics.R", "R/evaluate.R", "R/runner.R", "renv.lock", config$data_path)
  stopifnot(all(file.exists(paths)))
  signature <- list(profile = profile, config = config, design = design,
                    source_hashes = tools::md5sum(paths),
                    R = R.version.string, platform = R.version$platform,
                    gips = as.character(packageVersion("gips")),
                    gipsDA = as.character(packageVersion("gipsDA")),
                    MASS = as.character(packageVersion("MASS")),
                    blas = unname(extSoftVersion()["BLAS"]), lapack = La_library())
  manifest_path <- file.path(root, "manifest.rds")
  if (file.exists(manifest_path)) {
    if (!identical(readRDS(manifest_path)$signature, signature)) {
      stop("Incompatible resume. Use a new run ID.")
    }
  } else {
    atomic_save_rds(list(signature = signature, created_at = Sys.time()), manifest_path)
  }
  # Recreate these nonessential metadata files on resume if necessary.
  write.csv(design$tasks, file.path(root, "tasks.csv"), row.names = FALSE)
  writeLines(capture.output(sessionInfo()), file.path(root, "sessionInfo.txt"))
  checkpoint <- function(id) file.path(root, "checkpoints", sprintf("task_%06d.rds", id))

  validate_rows <- function(x, id) {
    stopifnot(is.data.frame(x), nrow(x) == nrow(specs),
              all(x$task_id == id), setequal(x$model, specs$model),
              !anyDuplicated(x$model))
    invisible(TRUE)
  }

  run_task <- function(i) {
    task <- design$tasks[i, , drop = FALSE]
    path <- checkpoint(task$task_id)
    if (file.exists(path)) {
      validate_rows(readRDS(path), task$task_id)
      return(TRUE)
    }
    indices <- breast_indices(design, task)
    train <- data[indices$train, , drop = FALSE]
    test <- data[indices$test, , drop = FALSE]
    train_counts <- as.integer(table(train$Y))
    test_counts <- as.integer(table(test$Y))
    stopifnot(all(train_counts >= 2L), all(test_counts >= 1L))
    prior <- train_counts / sum(train_counts)

    out <- evaluate_models(train = train, test = test, optimizer = config$optimizer,
                           max_iter = config$max_iter, model_seed = task$model_seed,
                           prior = prior, specs = specs)
    out$dataset <- config$dataset
    out$task_id <- task$task_id
    out$replication_id <- task$replication_id
    out$split_seed <- task$split_seed
    out$p <- ncol(data) - 1L
    out$n_classes <- nlevels(data$Y)
    out$n_train <- nrow(train)
    out$n_test <- nrow(test)
    out$train_class_counts <- paste(train_counts, collapse = ",")
    out$test_class_counts <- paste(test_counts, collapse = ",")
    out$prior_B <- prior[1L]
    out$prior_M <- prior[2L]
    out$preprocessing <- config$preprocessing
    validate_rows(out, task$task_id)
    atomic_save_rds(out, path)
    message(sprintf("Task %d/%d | split=%d | n_train=%d | %d/%d ok | saved",
                    task$task_id, nrow(design$tasks), task$replication_id,
                    task$n_train, sum(out$status == "ok"), nrow(out)))
    TRUE
  }

  job <- function(i) tryCatch(run_task(i), error = function(e) {
    paste0("Task ", i, ": ", conditionMessage(e))
  })
  pending <- which(!file.exists(vapply(design$tasks$task_id, checkpoint, character(1))))
  message("Pending tasks: ", length(pending), "/", nrow(design$tasks),
          " | Planned fits: ", nrow(design$tasks) * nrow(specs))
  start <- proc.time()[["elapsed"]]
  if (length(pending)) {
    result <- if (workers == 1L) lapply(pending, job) else {
      parallel::mclapply(pending, job, mc.cores = workers,
                        mc.preschedule = FALSE, mc.set.seed = FALSE)
    }
    failed <- !vapply(result, isTRUE, logical(1))
    if (any(failed)) {
      for (i in which(failed)) message("Worker failed: ", paste(result[[i]], collapse = " "))
      stop("Incomplete run. Existing checkpoints are preserved.")
    }
  }
  message(sprintf("Simulation wall time for this invocation: %.2f sec", proc.time()[["elapsed"]] - start))
  rows <- lapply(design$tasks$task_id, function(id) {
    x <- readRDS(checkpoint(id))
    validate_rows(x, id)
    x
  })
  results <- do.call(rbind, rows)
  rownames(results) <- NULL
  stopifnot(nrow(results) == nrow(design$tasks) * nrow(specs),
            !anyDuplicated(results[c("task_id", "model")]))
  atomic_save_rds(results, file.path(root, "results.rds"))
  write.csv(results, file.path(root, "results.csv"), row.names = FALSE)
  print(with(results, table(model, status)))
  ok <- results[results$fit_success, , drop = FALSE]
  if (nrow(ok)) print(aggregate(fit_time_sec ~ model, ok, median))
  message("Complete run: ", nrow(results), " model rows | ", root)
}

main()
