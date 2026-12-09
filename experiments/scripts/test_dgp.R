
source("R/generate_covariance.R")
source("R/generate_scenarios.R")
source("R/generate_data.R")
source("R/oracle.R")

scenarios <- c(
  "gipslda",
  "gipsmultqda",
  "gipsqda",
  "lda",
  "qda"
)

results <- lapply(seq_along(scenarios), function(i) {

  scenario <- scenarios[i]

  message("Testing scenario: ", scenario)

  # ==========================================================
  # Generate DGP
  # ==========================================================

  dgp <- generate_dgp(
    scenario = scenario,
    p = 5,
    n_classes = 3,
    lambda_dist = "exp",
    permutation_type = "dense_trans",
    seed = 2137 + i
  )

  # ==========================================================
  # Validate covariance matrices
  # ==========================================================

  for (k in seq_len(dgp$n_classes)) {

    Sigma <- dgp$covariances[[k]]

    stopifnot(
      isSymmetric(Sigma, tol = 1e-8),
      all(eigen(
        Sigma,
        symmetric = TRUE,
        only.values = TRUE
      )$values > 0)
    )

    # Validate permutation invariance
    if (scenario %in% c(
      "gipslda", "gipsmultqda", "gipsqda"
    )) {

      projected <- gips::project_matrix(
        Sigma,
        dgp$permutations[k]
      )

      stopifnot(
        max(abs(Sigma - projected)) < 1e-8
      )
    }
  }

  # Validate common covariance assumption
  if (scenario %in% c("lda", "gipslda")) {

    stopifnot(all(vapply(
      dgp$covariances,
      function(Sigma) {
        isTRUE(all.equal(
          Sigma,
          dgp$covariances[[1]]
        ))
      },
      logical(1)
    )))
  }

  # ==========================================================
  # Calibrate difficulty
  # ==========================================================
  uncalibrated_dgp <- dgp

  dgp <- calibrate_dgp(
    dgp,
    target_accuracy = 0.85,
    n_calibration_per_class = 1000,
    seed = 3000 + i
  )

  # Covariances must remain unchanged
  stopifnot(
    identical(
      dgp$covariances,
      uncalibrated_dgp$covariances
    )
  )

  # Means must be scaled by alpha
  stopifnot(
    isTRUE(all.equal(
      dgp$means,
      dgp$calibration$alpha * uncalibrated_dgp$means
    ))
  )

  # ==========================================================
  # Generate independent training and test samples
  # ==========================================================

  train <- sample_dgp(
    dgp,
    n_per_class = 30,
    seed = 4000 + i
  )

  test <- sample_dgp(
    dgp,
    n_per_class = 2000,
    seed = 5000 + i
  )

  stopifnot(
    nrow(train) == 90,
    ncol(train) == 6,
    nrow(test) == 6000
  )

  # ==========================================================
  # Reproducibility
  # ==========================================================

  train_repeated <- sample_dgp(
    dgp,
    n_per_class = 30,
    seed = 4000 + i
  )

  stopifnot(identical(train, train_repeated))

  # ==========================================================
  # Imbalanced classes
  # ==========================================================

  imbalanced <- sample_dgp(
    dgp,
    n_per_class = c(10, 20, 40),
    seed = 6000 + i
  )

  stopifnot(
    all(as.integer(table(imbalanced$Y)) == c(10, 20, 40))
  )

  # ==========================================================
  # Evaluate oracle on an independent test sample
  # ==========================================================

  data.frame(
    scenario = scenario,
    psi = dgp$calibration$psi,
    alpha = dgp$calibration$alpha,
    target = dgp$calibration$target_accuracy,
    calibration_accuracy =
      dgp$calibration$achieved_accuracy,
    test_oracle_accuracy = oracle_accuracy(dgp, test),
    status = dgp$calibration$status
  )
})

results <- do.call(rbind, results)

print(results, row.names = FALSE, digits = 4)

cat("\nAll DGP structural tests passed.\n")
