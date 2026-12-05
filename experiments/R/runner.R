# ============================================================
# Atomic checkpoint writes: a final filename exists only after
# saveRDS has completed successfully.
# ============================================================
atomic_save_rds <- function(object, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- tempfile(pattern = ".partial-", tmpdir = dirname(path))
  on.exit(unlink(tmp), add = TRUE)
  saveRDS(object, tmp)
  if (!file.rename(tmp, path)) stop("Cannot write checkpoint: ", path)
  invisible(path)
}

checkpoint_path <- function(run_dir, block_id) {
  file.path(run_dir, "checkpoints", sprintf("block_%06d.rds", block_id))
}

source_fingerprint <- function(profile) {
  paths <- sort(unique(c(
    list.files("R", pattern = "[.]R$", recursive = TRUE, full.names = TRUE),
    "config/pilot.R", paste0("config/", profile, ".R"),
    "scripts/run_simulation.R", "renv.lock"
  )))
  stopifnot(all(file.exists(paths)))
  tools::md5sum(paths)
}

# ============================================================
# Save experiment design and refuse incompatible resumes
# ============================================================
prepare_run <- function(config, profile, run_dir) {
  design <- make_design(config)
  signature <- list(
    profile = profile,
    config = config,
    design = design,
    source_hashes = source_fingerprint(profile),
    R = R.version.string,
    platform = R.version$platform,
    gips = as.character(packageVersion("gips")),
    gipsDA = as.character(packageVersion("gipsDA")),
    MASS = as.character(packageVersion("MASS")),
    blas = unname(extSoftVersion()["BLAS"]),
    lapack = La_library()
  )
  path <- file.path(run_dir, "manifest.rds")
  if (file.exists(path)) {
    old <- readRDS(path)
    if (!identical(old$signature, signature)) {
      stop("Existing run has different config, code or environment. Use a new run ID.")
    }
    message("Resuming existing run: ", run_dir)
  } else {
    manifest <- list(signature = signature, created_at = Sys.time())
    atomic_save_rds(manifest, path)
    write.csv(design$dgps, file.path(run_dir, "dgps.csv"), row.names = FALSE)
    write.csv(design$tasks, file.path(run_dir, "tasks.csv"), row.names = FALSE)
    writeLines(capture.output(sessionInfo()), file.path(run_dir, "sessionInfo.txt"))
  }
  design
}

# ============================================================
# One worker processes one DGP and its unfinished blocks
# ============================================================
run_dgp_job <- function(dgp_id, design, config, run_dir) {
  row <- design$dgps[design$dgps$dgp_id == dgp_id, , drop = FALSE]
  blocks <- design$blocks[design$blocks$dgp_id == dgp_id, , drop = FALSE]
  dgp_path <- file.path(run_dir, "dgp", sprintf("dgp_%06d.rds", dgp_id))

  if (file.exists(dgp_path)) {
    dgp <- readRDS(dgp_path)
  } else {
    dgp <- generate_dgp(
      scenario = row$scenario, p = row$p,
      n_classes = row$n_classes, lambda_dist = row$lambda_dist,
      permutation_type = row$permutation_type, seed = row$dgp_seed
    )
    dgp <- calibrate_dgp(
      dgp, target_accuracy = config$target_accuracy,
      n_calibration_per_class = config$n_calibration_per_class,
      tolerance = config$calibration_tolerance,
      seed = row$calibration_seed
    )
    atomic_save_rds(dgp, dgp_path)
  }

  for (i in seq_len(nrow(blocks))) {
    block <- blocks[i, , drop = FALSE]
    path <- checkpoint_path(run_dir, block$block_id)
    if (file.exists(path)) next

    tasks <- design$tasks[design$tasks$block_id == block$block_id, , drop = FALSE]
    results <- lapply(seq_len(nrow(tasks)), function(j) {
      task <- tasks[j, , drop = FALSE]
      counts <- class_counts(task$n_per_class, row$n_classes,
                             task$regime, task$allocation_seed)
      out <- run_replication(
        dgp = dgp, n_per_class = counts,
        n_test_per_class = config$n_test_per_class,
        replication_id = task$replication_id,
        train_seed = task$train_seed, test_seed = task$test_seed,
        model_seed = task$model_seed, optimizer = row$optimizer,
        max_iter = config$max_iter
      )
      out$dgp_id <- task$dgp_id
      out$dgp_rep <- row$dgp_rep
      out$block_id <- task$block_id
      out$task_id <- task$task_id
      out$regime <- task$regime
      out$allocation_seed <- task$allocation_seed
      out
    })
    combined <- do.call(rbind, results)
    stopifnot(nrow(combined) == config$n_reps * nrow(get_model_specs()))
    atomic_save_rds(combined, path)
    message(sprintf("DGP %d | block %d | p=%d K=%d n=%d %s | saved",
      dgp_id, block$block_id, row$p, row$n_classes,
      block$n_per_class, block$regime))
  }
  TRUE
}

# ============================================================
# Parallel execution, independent of scheduling
# ============================================================
run_campaign <- function(design, config, run_dir, workers = 1L) {
  pending <- design$dgps$dgp_id[vapply(design$dgps$dgp_id, function(id) {
    blocks <- design$blocks$block_id[design$blocks$dgp_id == id]
    dgp_path <- file.path(run_dir, "dgp", sprintf("dgp_%06d.rds", id))
    !file.exists(dgp_path) || any(!vapply(blocks, function(b) {
      file.exists(checkpoint_path(run_dir, b))
    }, logical(1)))
  }, logical(1))]

  message("Pending DGPs: ", length(pending), "/", nrow(design$dgps))
  if (!length(pending)) return(invisible(TRUE))

  job <- function(id) {
    tryCatch(run_dgp_job(id, design, config, run_dir), error = function(e) {
      paste0("DGP ", id, ": ", conditionMessage(e))
    })
  }
  start <- proc.time()[["elapsed"]]
  if (workers == 1L) {
    result <- lapply(pending, job)
  } else {
    result <- parallel::mclapply(pending, job,
      mc.cores = workers, mc.preschedule = FALSE, mc.set.seed = FALSE)
  }
  elapsed <- proc.time()[["elapsed"]] - start
  message(sprintf("Wall time for this invocation: %.2f sec", elapsed))
  failed <- !vapply(result, isTRUE, logical(1))
  if (any(failed)) {
    for (i in which(failed)) {
      message("Worker failed for DGP ", pending[i], ": ",
              paste(result[[i]], collapse = " "))
    }
    stop("Some DGP jobs failed. Existing checkpoints are preserved.")
  }
  invisible(TRUE)
}
