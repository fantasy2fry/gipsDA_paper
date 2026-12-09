# Usage:
# Rscript scripts/merge_shards.R arxiv-v1-eden 2

args <- commandArgs(trailingOnly = TRUE)

stopifnot(length(args) == 2L)

run_id <- args[1L]
n_shards <- as.integer(args[2L])

stopifnot(
  grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$", run_id),
  !is.na(n_shards),
  n_shards >= 2L
)

merge_shards <- function(run_id, n_shards) {

  root <- file.path("results", "runs")

  destination <- file.path(root, run_id)

  shard_dirs <- file.path(
    root,
    paste0(run_id, "-s", seq_len(n_shards))
  )

  stopifnot(
    all(dir.exists(shard_dirs)),
    !file.exists(destination),
    !any(dir.exists(file.path(shard_dirs, ".running")))
  )

  # Verify that all shards use the same complete design.
  manifests <- lapply(
    file.path(shard_dirs, "manifest.rds"),
    readRDS
  )

  reference <- manifests[[1L]]

  stopifnot(all(vapply(
    manifests,
    function(m) identical(
      m$signature,
      reference$signature
    ),
    logical(1)
  )))

  design <- reference$signature$design

  # Collect and validate all checkpoint filenames.
  checkpoints <- unlist(lapply(
    file.path(shard_dirs, "checkpoints"),
    function(path) list.files(
      path,
      pattern = "^block_[0-9]+\\.rds$",
      full.names = TRUE
    )
  ), use.names = FALSE)

  expected_checkpoints <- sprintf(
    "block_%06d.rds",
    design$blocks$block_id
  )

  stopifnot(
    !anyDuplicated(basename(checkpoints)),
    identical(
      sort(basename(checkpoints)),
      sort(expected_checkpoints)
    )
  )

  # Collect and validate all calibrated DGPs.
  dgps <- unlist(lapply(
    file.path(shard_dirs, "dgp"),
    function(path) list.files(
      path,
      pattern = "^dgp_[0-9]+\\.rds$",
      full.names = TRUE
    )
  ), use.names = FALSE)

  expected_dgps <- sprintf(
    "dgp_%06d.rds",
    design$dgps$dgp_id
  )

  stopifnot(
    !anyDuplicated(basename(dgps)),
    identical(
      sort(basename(dgps)),
      sort(expected_dgps)
    )
  )

  # Prepare output in a temporary directory.
  tmp <- tempfile(
    pattern = ".merge-",
    tmpdir = root
  )

  dir.create(tmp)

  on.exit(
    unlink(tmp, recursive = TRUE),
    add = TRUE
  )

  dir.create(file.path(tmp, "checkpoints"))
  dir.create(file.path(tmp, "dgp"))

  # Hard links avoid duplicating data and file storage.
  # Fall back to copying when hard links are unavailable.
  transfer <- function(files, directory) {

    targets <- file.path(
      directory,
      basename(files)
    )

    linked <- suppressWarnings(
      file.link(files, targets)
    )

    if (any(!linked)) {
      stopifnot(all(file.copy(
        files[!linked],
        targets[!linked]
      )))
    }

    stopifnot(all(file.exists(targets)))
  }

  transfer(
    checkpoints,
    file.path(tmp, "checkpoints")
  )

  transfer(
    dgps,
    file.path(tmp, "dgp")
  )

  metadata <- c(
    "manifest.rds",
    "dgps.csv",
    "tasks.csv",
    "sessionInfo.txt"
  )

  stopifnot(all(file.copy(
    file.path(shard_dirs[1L], metadata),
    tmp
  )))

  # Publish the merged run only after validation.
  stopifnot(file.rename(tmp, destination))

  cat(
    "Merged DGPs:", length(dgps), "\n",
    "Merged blocks:", length(checkpoints), "\n",
    "Expected fits:", nrow(design$tasks) * 10L, "\n",
    "Output:", destination, "\n"
  )
}

merge_shards(run_id, n_shards)
