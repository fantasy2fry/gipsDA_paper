# ============================================================
# Deterministic design, independent of worker count and order
# ============================================================
make_design <- function(config) {
  stopifnot(
    all(config$p %in% c(5L, 10L)),
    all(config$n_classes >= 2L & config$n_classes <= 10L),
    all(config$n_per_class >= 2L),
    all(config$n_per_class == floor(config$n_per_class)),
    all(config$regimes %in% c("balanced", "imbalanced")),
    config$n_dgp >= 1L, config$n_reps >= 1L
  )

  dgps <- expand.grid(
    scenario = config$scenarios,
    p = config$p,
    n_classes = config$n_classes,
    lambda_dist = config$lambda_dist,
    permutation_type = config$permutation_type,
    dgp_rep = seq_len(config$n_dgp),
    stringsAsFactors = FALSE
  )

  # No permutation factor for classical data-generating scenarios.
  classical <- dgps$scenario %in% c("lda", "qda")
  dgps <- dgps[!classical |
                 dgps$permutation_type == config$permutation_type[1L], ]
  dgps$permutation_type[dgps$scenario %in% c("lda", "qda")] <- "none"
  rownames(dgps) <- NULL
  dgps$dgp_id <- seq_len(nrow(dgps))
  dgps$optimizer <- ifelse(dgps$p < 10L, "BF", "MH")

  # Checkpoint unit: all repetitions at a given DGP, size and regime.
  blocks <- expand.grid(
    n_per_class = config$n_per_class,
    regime = config$regimes,
    dgp_id = dgps$dgp_id,
    stringsAsFactors = FALSE
  )
  blocks$block_id <- seq_len(nrow(blocks))

  reps <- expand.grid(
    replication_id = seq_len(config$n_reps),
    dgp_id = dgps$dgp_id
  )

  tasks <- expand.grid(
    replication_id = seq_len(config$n_reps),
    block_id = blocks$block_id
  )
  tasks <- cbind(tasks, blocks[match(tasks$block_id, blocks$block_id),
                              c("dgp_id", "n_per_class", "regime")])
  rownames(tasks) <- NULL
  tasks$task_id <- seq_len(nrow(tasks))

  # Draw all seeds before starting parallel work; no seed collisions.
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(config$master_seed)
  seeds <- sample.int(1000000000L,
    2L * nrow(dgps) + 3L * nrow(reps) + nrow(tasks),
    replace = FALSE)
  offset <- 0L
  take <- function(n) {
    out <- seeds[offset + seq_len(n)]
    offset <<- offset + n
    out
  }
  dgps$dgp_seed <- take(nrow(dgps))
  dgps$calibration_seed <- take(nrow(dgps))
  reps$test_seed <- take(nrow(reps))
  reps$model_seed <- take(nrow(reps))
  reps$allocation_seed <- take(nrow(reps))
  tasks$train_seed <- take(nrow(tasks))

  # Reuse the same test data, optimizer seed and class allocation
  # for the same DGP/repetition across sizes and balance regimes.
  key <- function(d, r) paste(d, r, sep = ":")
  idx <- match(key(tasks$dgp_id, tasks$replication_id),
               key(reps$dgp_id, reps$replication_id))
  stopifnot(!anyNA(idx))
  tasks$test_seed <- reps$test_seed[idx]
  tasks$model_seed <- reps$model_seed[idx]
  tasks$allocation_seed <- reps$allocation_seed[idx]

  list(dgps = dgps, blocks = blocks, tasks = tasks)
}

# ============================================================
# Equal total sample size in both regimes; at least two per class
# ============================================================
class_counts <- function(n_per_class, n_classes, regime, seed) {
  stopifnot(n_per_class >= 2L, n_classes >= 2L)
  if (regime == "balanced") {
    return(rep(as.integer(n_per_class), n_classes))
  }
  stopifnot(regime == "imbalanced")
  set.seed(seed)
  weights <- sample.int(n_classes)
  extra <- (n_per_class - 2L) * n_classes
  allocation <- extra * weights / sum(weights)
  counts <- 2L + floor(allocation)
  remaining <- as.integer(n_per_class * n_classes - sum(counts))
  if (remaining > 0L) {
    idx <- order(allocation - floor(allocation), decreasing = TRUE)
    counts[idx[seq_len(remaining)]] <- counts[idx[seq_len(remaining)]] + 1L
  }
  # At the smallest binary training size, integer rounding can yield (3,3).
  # Transfer one observation from the lowest to highest weight when possible.
  if (n_per_class > 2L && all(counts == n_per_class)) {
    counts[which.min(weights)] <- counts[which.min(weights)] - 1L
    counts[which.max(weights)] <- counts[which.max(weights)] + 1L
  }
  stopifnot(sum(counts) == n_per_class * n_classes, all(counts >= 2L))
  if (n_per_class > 2L) stopifnot(length(unique(counts)) > 1L)
  as.integer(counts)
}
