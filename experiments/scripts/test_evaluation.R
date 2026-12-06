
source("R/baselines/LDAmod.R")
source("R/baselines/QDAmod.R")

source("R/generate_covariance.R")
source("R/generate_scenarios.R")
source("R/generate_data.R")
source("R/oracle.R")

source("R/models.R")
source("R/metrics.R")
source("R/evaluate.R")
source("R/simulation.R")


# ============================================================
# Test 1: metric correctness
# ============================================================

truth <- factor(
  c("A", "A", "B", "B"),
  levels = c("A", "B")
)

perfect <- matrix(
  c(
    1, 0,
    1, 0,
    0, 1,
    0, 1
  ),
  ncol = 2,
  byrow = TRUE,
  dimnames = list(NULL, levels(truth))
)

random <- matrix(
  0.5,
  nrow = 4,
  ncol = 2,
  dimnames = list(NULL, levels(truth))
)

stopifnot(
  multiclass_auc(truth, perfect) == 1,
  multiclass_auc(truth, random) == 0.5,
  classification_logloss(truth, perfect) == 0,
  isTRUE(all.equal(
    classification_logloss(truth, random),
    log(2)
  ))
)

message("Metric tests passed.")


# ============================================================
# Test 2: generate and calibrate DGP
# ============================================================

dgp <- generate_dgp(
  scenario = "gipsmultqda",
  p = 5,
  n_classes = 3,
  lambda_dist = "exp",
  permutation_type = "dense_trans",
  seed = 2137
)

dgp <- calibrate_dgp(
  dgp,
  target_accuracy = 0.85,
  seed = 3001
)


# ============================================================
# Test 3: balanced training data
# ============================================================

balanced <- run_replication(
  dgp = dgp,
  n_per_class = 30,
  n_test_per_class = 500,
  replication_id = 1,
  train_seed = 10001,
  test_seed = 20001,
  model_seed = 30001,
  optimizer = "BF"
)

stopifnot(
  nrow(balanced) == 10,
  length(unique(balanced$model)) == 10,
  length(unique(balanced$oracle_accuracy)) == 1,
  all(balanced$status == "ok"),
  all(balanced$n_train == 90),
  all(balanced$n_test == 1500),
  all(balanced$accuracy >= 0),
  all(balanced$accuracy <= 1),
  all(balanced$auc >= 0),
  all(balanced$auc <= 1)
)

message("Balanced replication passed.")


# ============================================================
# Test 4: imbalanced training data
# ============================================================

imbalanced <- run_replication(
  dgp = dgp,
  n_per_class = c(10, 30, 50),
  n_test_per_class = 500,
  replication_id = 2,
  train_seed = 10002,
  test_seed = 20001,
  model_seed = 30001,
  optimizer = "BF"
)

stopifnot(
  nrow(imbalanced) == 10,
  all(imbalanced$status == "ok"),
  all(imbalanced$n_train == 90),
  all(imbalanced$train_class_counts == "10,30,50"),
  identical(
    balanced$oracle_accuracy,
    imbalanced$oracle_accuracy
  )
)

message("Imbalanced replication passed.")


# ============================================================
# Test 5: reproducibility
# ============================================================

balanced_repeated <- run_replication(
  dgp = dgp,
  n_per_class = 30,
  n_test_per_class = 500,
  replication_id = 1,
  train_seed = 10001,
  test_seed = 20001,
  model_seed = 30001,
  optimizer = "BF"
)

compare_columns <- c(
  "model",
  "accuracy",
  "penalized_accuracy",
  "auc",
  "logloss",
  "oracle_accuracy",
  "oracle_gap",
  "status"
)

stopifnot(
  isTRUE(all.equal(
    balanced[, compare_columns],
    balanced_repeated[, compare_columns]
  ))
)

message("Reproducibility test passed.")


# ============================================================
# Test 6: intentional model failure
# ============================================================

bad_spec <- get_model_specs()[1, ]
bad_spec$family <- "invalid_model"

failed <- run_replication(
  dgp = dgp,
  n_per_class = 30,
  n_test_per_class = 500,
  replication_id = 3,
  train_seed = 10003,
  test_seed = 20003,
  model_seed = 30003,
  optimizer = "BF",
  specs = bad_spec
)

stopifnot(
  failed$status == "fit_error",
  !failed$fit_success,
  is.na(failed$accuracy),
  is.na(failed$auc),
  failed$penalized_accuracy == 0,
  !is.na(failed$error_message)
)

message("Error handling test passed.")


# ============================================================
# Display results
# ============================================================

display_columns <- c(
  "model",
  "accuracy",
  "auc",
  "logloss",
  "oracle_gap",
  "fit_time_sec",
  "status"
)

cat("\nBalanced training:\n")

print(
  balanced[, display_columns],
  digits = 4,
  row.names = FALSE
)

cat("\nImbalanced training:\n")

print(
  imbalanced[, display_columns],
  digits = 4,
  row.names = FALSE
)

cat("\nAll evaluation tests passed.\n")
