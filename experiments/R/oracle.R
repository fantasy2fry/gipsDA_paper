
# ============================================================
# Oracle Bayes classifier
# ============================================================

oracle_predict <- function(dgp, X) {

  X <- as.matrix(X)

  scores <- vapply(
    seq_len(dgp$n_classes),
    function(k) {

      Sigma <- dgp$covariances[[k]]
      mu <- dgp$means[, k]

      R <- chol(Sigma)

      centered <- sweep(X, 2, mu, "-")

      # Mahalanobis distance using Cholesky decomposition
      Z <- backsolve(
        R,
        t(centered),
        transpose = TRUE
      )

      quadratic <- colSums(Z^2)

      # Log determinant
      logdet <- 2 * sum(log(diag(R)))

      -0.5 * (logdet + quadratic) +
        log(dgp$priors[k])
    },
    numeric(nrow(X))
  )

  factor(
    max.col(scores, ties.method = "first"),
    levels = seq_len(dgp$n_classes)
  )
}


# ============================================================
# Oracle classification accuracy
# ============================================================

oracle_accuracy <- function(dgp, data) {

  X <- data[, setdiff(names(data), "Y"), drop = FALSE]

  predictions <- oracle_predict(dgp, X)

  mean(predictions == data$Y)
}


# ============================================================
# Scale all covariance matrices
# ============================================================

scale_dgp_means <- function(dgp, alpha) {

  stopifnot(is.finite(alpha), alpha > 0)

  scaled <- dgp

  scaled$means <- alpha * dgp$means

  scaled
}


# ============================================================
# Calibrate classification difficulty
# ============================================================

calibrate_dgp <- function(
    dgp,
    target_accuracy = 0.85,
    n_calibration_per_class = 1000,
    tolerance = 0.01,
    max_iter = 25,
    seed = 3001
) {

  stopifnot(
    target_accuracy > 1 / dgp$n_classes,
    target_accuracy < 1,
    is.null(dgp$calibration)
  )

  # Generate one calibration dataset
  calibration_data <- sample_dgp(
    dgp,
    n_per_class = n_calibration_per_class,
    seed = seed
  )

  X <- as.matrix(
    calibration_data[, setdiff(
      names(calibration_data), "Y"
    )]
  )

  Y <- calibration_data$Y

  # Recover centered observations
  Mu <- t(dgp$means[, as.integer(Y), drop = FALSE])
  residuals <- X - Mu

  # Evaluate candidate covariance scale
  evaluate_scale <- function(log_psi) {

    psi <- exp(log_psi)
    alpha <- 1 / sqrt(psi)

    candidate <- scale_dgp_means(dgp, alpha)

    X_scaled <- alpha * Mu + residuals

    predictions <- oracle_predict(
      candidate,
      X_scaled
    )

    mean(predictions == Y)
  }

  # Search over a broad logarithmic grid
  grid <- log(2) * seq(-12, 12)

  accuracies <- vapply(
    grid,
    evaluate_scale,
    numeric(1)
  )

  errors <- abs(accuracies - target_accuracy)

  best_idx <- which.min(errors)
  best_log_psi <- grid[best_idx]
  best_accuracy <- accuracies[best_idx]

  # Identify intervals containing the target
  differences <- accuracies - target_accuracy

  crossings <- which(
    head(differences, -1) *
      tail(differences, -1) <= 0
  )

  # Refine the closest crossing using bisection
  if (
    abs(best_accuracy - target_accuracy) > tolerance &&
    length(crossings) > 0
  ) {

    i <- crossings[
      which.min(abs(crossings - best_idx))
    ]

    lower <- grid[i]
    upper <- grid[i + 1]

    lower_error <- differences[i]

    for (iteration in seq_len(max_iter)) {

      midpoint <- (lower + upper) / 2
      accuracy <- evaluate_scale(midpoint)

      error <- accuracy - target_accuracy

      if (
        abs(error) <
        abs(best_accuracy - target_accuracy)
      ) {
        best_log_psi <- midpoint
        best_accuracy <- accuracy
      }

      if (abs(error) <= tolerance) {
        break
      }

      if (lower_error * error <= 0) {
        upper <- midpoint
      } else {
        lower <- midpoint
        lower_error <- error
      }
    }
  }

  # Return calibrated DGP
  psi <- exp(best_log_psi)
  alpha <- 1 / sqrt(psi)

  result <- scale_dgp_means(dgp, alpha)

  result$calibration <- list(
    psi = psi,
    alpha = alpha,
    method = "mean_scaling",
    target_accuracy = target_accuracy,
    achieved_accuracy = best_accuracy,
    tolerance = tolerance,
    n_per_class = n_calibration_per_class,
    seed = seed,
    status = if (
      abs(best_accuracy - target_accuracy) <= tolerance
    ) "ok" else "target_not_reached"
  )

  result
}
