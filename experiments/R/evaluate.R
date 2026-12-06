
# ============================================================
# Execute an expression and record its runtime
# ============================================================

timed_call <- function(expr) {

  warnings <- character(0)

  start <- proc.time()[["elapsed"]]

  value <- tryCatch(
    withCallingHandlers(
      force(expr),

      warning = function(w) {
        warnings <<- c(
          warnings,
          conditionMessage(w)
        )

        invokeRestart("muffleWarning")
      }
    ),

    error = function(e) e
  )

  elapsed <- proc.time()[["elapsed"]] - start

  failed <- inherits(value, "error")

  list(
    value = if (failed) NULL else value,
    elapsed = elapsed,
    success = !failed,
    error = if (failed) {
      conditionMessage(value)
    } else {
      NA_character_
    },
    warnings = paste(
      unique(warnings),
      collapse = " | "
    )
  )
}


# ============================================================
# Evaluate one model
# ============================================================

evaluate_model <- function(
    spec,
    train,
    test,
    optimizer,
    max_iter = 1000,
    model_seed,
    prior = NULL
) {

  set.seed(model_seed)

  result <- data.frame(
    model = spec$model,
    family = spec$family,
    MAP = spec$MAP,
    weighted_avg = spec$weighted_avg,

    optimizer = if (is.na(spec$MAP)) {
      NA_character_
    } else {
      optimizer
    },

    max_iter = if (
      !is.na(spec$MAP) && optimizer == "MH"
    ) {
      max_iter
    } else {
      NA_integer_
    },

    model_seed = model_seed,

    accuracy = NA_real_,
    penalized_accuracy = 0,
    auc = NA_real_,
    logloss = NA_real_,

    fit_time_sec = NA_real_,
    predict_time_sec = NA_real_,

    fit_success = FALSE,
    predict_success = FALSE,
    metrics_success = FALSE,

    status = "not_started",
    error_message = NA_character_,
    warnings = "",

    stringsAsFactors = FALSE
  )

  # ----------------------------------------------------------
  # Fit model
  # ----------------------------------------------------------

  fit <- timed_call(
    fit_model(
      spec = spec,
      train = train,
      optimizer = optimizer,
      max_iter = max_iter,
      prior = prior
    )
  )

  result$fit_time_sec <- fit$elapsed
  result$fit_success <- fit$success
  result$warnings <- fit$warnings

  if (!fit$success) {

    result$status <- "fit_error"
    result$error_message <- fit$error

    return(result)
  }

  # ----------------------------------------------------------
  # Predict on test data
  # ----------------------------------------------------------

  X_test <- test[
    , setdiff(names(test), "Y"),
    drop = FALSE
  ]

  prediction <- timed_call({

    pred <- predict(
      fit$value,
      newdata = X_test
    )

    stopifnot(
      length(pred$class) == nrow(test),
      !anyNA(pred$class),
      all(
        as.character(pred$class) %in%
          levels(test$Y)
      )
    )

    pred
  })

  result$predict_time_sec <- prediction$elapsed
  result$predict_success <- prediction$success

  result$warnings <- paste(
    result$warnings,
    prediction$warnings
  )

  if (!prediction$success) {

    result$status <- "predict_error"
    result$error_message <- prediction$error

    return(result)
  }

  # ----------------------------------------------------------
  # Classification accuracy
  # ----------------------------------------------------------

  result$accuracy <- classification_accuracy(
    truth = test$Y,
    predicted = prediction$value$class
  )

  result$penalized_accuracy <- result$accuracy

  # ----------------------------------------------------------
  # Probability-based metrics
  # ----------------------------------------------------------

  metrics <- timed_call(
    probability_metrics(
      truth = test$Y,
      posterior = prediction$value$posterior
    )
  )

  result$metrics_success <- metrics$success

  result$warnings <- trimws(
    paste(result$warnings, metrics$warnings)
  )

  if (!metrics$success) {

    result$status <- "metric_error"
    result$error_message <- metrics$error

    return(result)
  }

  result$auc <- metrics$value$auc
  result$logloss <- metrics$value$logloss

  result$status <- "ok"

  result
}


# ============================================================
# Evaluate all classifiers on identical datasets
# ============================================================

evaluate_models <- function(
    train,
    test,
    optimizer,
    max_iter = 1000,
    model_seed,
    prior = NULL,
    specs = get_model_specs()
) {

  stopifnot(
    is.factor(train$Y),
    is.factor(test$Y),
    identical(levels(train$Y), levels(test$Y))
  )

  results <- lapply(
    seq_len(nrow(specs)),
    function(i) {

      evaluate_model(
        spec = specs[i, , drop = FALSE],
        train = train,
        test = test,
        optimizer = optimizer,
        max_iter = max_iter,
        model_seed = model_seed,
        prior = prior
      )
    }
  )

  results <- do.call(rbind, results)

  rownames(results) <- NULL

  results
}
