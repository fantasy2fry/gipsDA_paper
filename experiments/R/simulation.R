
# ============================================================
# One Monte Carlo replication
# ============================================================

run_replication <- function(
    dgp,
    n_per_class,
    n_test_per_class = 500,
    replication_id,
    train_seed,
    test_seed,
    model_seed,
    optimizer = if (dgp$p < 10) "BF" else "MH",
    max_iter = 1000,
    specs = get_model_specs()
) {

  stopifnot(
    !is.null(dgp$calibration),
    length(unique(c(
      train_seed,
      test_seed,
      model_seed,
      dgp$seed,
      dgp$calibration$seed
    ))) == 5
  )

  # ----------------------------------------------------------
  # Generate shared training and test datasets
  # ----------------------------------------------------------

  train <- sample_dgp(
    dgp = dgp,
    n_per_class = n_per_class,
    seed = train_seed
  )

  test <- sample_dgp(
    dgp = dgp,
    n_per_class = n_test_per_class,
    seed = test_seed
  )

  # ----------------------------------------------------------
  # Oracle performance on the same test data
  # ----------------------------------------------------------

  oracle_acc <- oracle_accuracy(dgp, test)

  # ----------------------------------------------------------
  # Evaluate all models
  # ----------------------------------------------------------

  results <- evaluate_models(
    train = train,
    test = test,
    optimizer = optimizer,
    max_iter = max_iter,
    model_seed = model_seed,
    prior = dgp$priors,
    specs = specs
  )

  # ----------------------------------------------------------
  # Experimental metadata
  # ----------------------------------------------------------

  metadata <- data.frame(
    scenario = dgp$scenario,
    p = dgp$p,
    n_classes = dgp$n_classes,

    lambda_dist = dgp$lambda_dist,
    permutation_type = dgp$permutation_type,

    dgp_seed = dgp$seed,
    calibration_seed = dgp$calibration$seed,

    psi = dgp$calibration$psi,
    alpha = dgp$calibration$alpha,
    calibration_method = dgp$calibration$method,

    calibration_target =
      dgp$calibration$target_accuracy,

    calibration_accuracy =
      dgp$calibration$achieved_accuracy,

    calibration_status =
      dgp$calibration$status,

    replication_id = replication_id,

    train_seed = train_seed,
    test_seed = test_seed,

    n_train = nrow(train),
    n_test = nrow(test),

    n_per_class_mean = mean(table(train$Y)),

    train_class_counts = paste(
      as.integer(table(train$Y)),
      collapse = ","
    ),

    test_class_counts = paste(
      as.integer(table(test$Y)),
      collapse = ","
    ),

    oracle_accuracy = oracle_acc,

    stringsAsFactors = FALSE
  )

  # ----------------------------------------------------------
  # Combine metadata and model results
  # ----------------------------------------------------------

  output <- cbind(
    metadata[
      rep(1, nrow(results)),
      ,
      drop = FALSE
    ],
    results
  )

  output$oracle_gap <-
    output$oracle_accuracy - output$accuracy

  rownames(output) <- NULL

  output
}
