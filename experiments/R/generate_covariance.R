
generate_covariance <- function(
    p,
    lambda_dist = "exp"
) {
  # Generate eigenvalues
  lambda <- switch(
    lambda_dist,
    exp = rexp(p),
    lnorm = rlnorm(p),
    chisq = rchisq(p, df = p + 2),
    stop("Unknown eigenvalue distribution")
  )

  lambda <- sort(lambda, decreasing = TRUE)

  # Generate a random orthogonal matrix
  Z <- matrix(rnorm(p * p), nrow = p)
  qr_Z <- qr(Z)

  Q <- qr.Q(qr_Z)
  R <- qr.R(qr_Z)

  Q <- Q %*% diag(sign(diag(R)), nrow = p)

  # Spectral reconstruction
  Sigma <- Q %*% diag(lambda, nrow = p) %*% t(Q)

  # Ensure numerical symmetry
  Sigma <- (Sigma + t(Sigma)) / 2

  Sigma
}
