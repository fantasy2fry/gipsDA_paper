config <- list(
  scenarios = c("gipslda", "gipsmultqda", "gipsqda", "lda", "qda"),
  p = c(5L, 10L),
  n_classes = c(2L, 10L),
  lambda_dist = "exp",
  permutation_type = "dense_trans",
  n_dgp = 1L,
  n_reps = 2L,
  n_per_class = c(5L, 20L, 50L),
  regimes = c("balanced", "imbalanced"),
  n_test_per_class = 500L,
  target_accuracy = 0.85,
  n_calibration_per_class = 1000L,
  calibration_tolerance = 0.01,
  max_iter = 1000L,
  master_seed = 2137L
)
