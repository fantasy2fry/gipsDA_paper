
sample_dgp <- function(
    dgp,
    n_per_class,
    seed
) {

  set.seed(seed)

  K <- dgp$n_classes
  p <- dgp$p

  # Support both balanced and imbalanced classes
  if (length(n_per_class) == 1L) {
    n_per_class <- rep(n_per_class, K)
  }

  stopifnot(
    length(n_per_class) == K,
    all(n_per_class >= 1),
    all(n_per_class == floor(n_per_class))
  )

  # Generate observations separately for every class
  parts <- lapply(seq_len(K), function(k) {

    Z <- matrix(
      rnorm(n_per_class[k] * p),
      nrow = n_per_class[k],
      ncol = p
    )

    X <- Z %*% chol(dgp$covariances[[k]])

    X <- sweep(
      X,
      MARGIN = 2,
      STATS = dgp$means[, k],
      FUN = "+"
    )

    colnames(X) <- paste0("X", seq_len(p))

    df <- as.data.frame(X)

    df$Y <- factor(
      rep(k, n_per_class[k]),
      levels = seq_len(K)
    )

    df
  })

  do.call(rbind, parts)
}
