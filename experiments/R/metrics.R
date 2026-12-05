
# ============================================================
# Classification accuracy
# ============================================================

classification_accuracy <- function(truth, predicted) {

  stopifnot(
    length(truth) == length(predicted),
    !anyNA(predicted),
    all(as.character(predicted) %in% levels(truth))
  )

  mean(as.character(truth) == as.character(predicted))
}


# ============================================================
# Validate and align posterior probabilities
# ============================================================

validate_posterior <- function(truth, posterior) {

  posterior <- as.matrix(posterior)

  stopifnot(
    nrow(posterior) == length(truth),
    ncol(posterior) == nlevels(truth),
    !is.null(colnames(posterior)),
    all(levels(truth) %in% colnames(posterior)),
    all(is.finite(posterior)),
    all(posterior >= 0),
    all(posterior <= 1 + 1e-8),
    all(abs(rowSums(posterior) - 1) < 1e-6)
  )

  posterior[, levels(truth), drop = FALSE]
}


# ============================================================
# Binary AUC based on ranks
# ============================================================

binary_auc <- function(scores, positive) {

  n_positive <- sum(positive)
  n_negative <- sum(!positive)

  stopifnot(
    length(scores) == length(positive),
    n_positive > 0,
    n_negative > 0,
    all(is.finite(scores))
  )

  ranks <- rank(scores, ties.method = "average")

  (
    sum(ranks[positive]) -
      n_positive * (n_positive + 1) / 2
  ) / (n_positive * n_negative)
}


# ============================================================
# Multiclass AUC: Hand and Till
# ============================================================

multiclass_auc <- function(truth, posterior) {

  classes <- levels(truth)

  pairs <- combn(
    classes,
    2,
    simplify = FALSE
  )

  pairwise_auc <- vapply(
    pairs,
    function(pair) {

      idx <- truth %in% pair

      y <- truth[idx]

      auc_1 <- binary_auc(
        posterior[idx, pair[1]],
        y == pair[1]
      )

      auc_2 <- binary_auc(
        posterior[idx, pair[2]],
        y == pair[2]
      )

      (auc_1 + auc_2) / 2
    },
    numeric(1)
  )

  mean(pairwise_auc)
}


# ============================================================
# Multiclass log-loss
# ============================================================

classification_logloss <- function(
    truth,
    posterior,
    eps = 1e-15
) {

  indices <- cbind(
    seq_along(truth),
    match(as.character(truth), colnames(posterior))
  )

  probabilities <- posterior[indices]

  -mean(log(pmax(probabilities, eps)))
}


# ============================================================
# Probability-based metrics
# ============================================================

probability_metrics <- function(truth, posterior) {

  posterior <- validate_posterior(truth, posterior)

  list(
    auc = multiclass_auc(truth, posterior),
    logloss = classification_logloss(truth, posterior)
  )
}
