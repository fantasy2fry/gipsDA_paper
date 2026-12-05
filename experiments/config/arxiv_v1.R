
config <- list(

  # ==========================================================
  # Data-generating scenarios
  # ==========================================================

  scenarios = c(
    "gipslda",
    "gipsmultqda",
    "gipsqda",
    "lda",
    "qda"
  ),

  p = c(5L, 10L),

  n_classes = c(2L, 5L, 10L),

  # ==========================================================
  # Covariance matrix generation
  # ==========================================================

  lambda_dist = c(
    "exp",
    "lnorm",
    "chisq"
  ),

  permutation_type = c(
    "sparse_trans",
    "dense_trans",
    "full_cycle"
  ),

  # ==========================================================
  # Monte Carlo design
  # ==========================================================

  n_dgp = 20L,

  n_reps = 3L,

  n_per_class = c(
    3L, 5L, 6L, 8L, 10L,
    11L, 18L, 25L, 35L, 50L
  ),

  regimes = c(
    "balanced",
    "imbalanced"
  ),

  n_test_per_class = 500L,

  # ==========================================================
  # Oracle difficulty calibration
  # ==========================================================

  target_accuracy = 0.85,

  n_calibration_per_class = 2000L,

  calibration_tolerance = 0.01,

  # ==========================================================
  # Optimization
  # ==========================================================

  max_iter = 1000L,

  # ==========================================================
  # Reproducibility
  # ==========================================================

  master_seed = 2137L
)
