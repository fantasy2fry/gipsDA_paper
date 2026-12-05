
# ============================================================
# Permutations used in the engineering thesis
# ============================================================

get_permutations <- function(p, permutation_type, n_classes) {

  pools <- list(

    "5" = c(
      sparse_trans = "(1,2)",
      dense_trans = "(1,2)(3,4)",
      full_cycle = "(1,2,3,4,5)",
      perm_4 = "(1,3)(2,4)",
      perm_5 = "(1,2,3)(4,5)",
      perm_6 = "(1,4)(2,5)",
      perm_7 = "(1,2,3,4)",
      perm_8 = "(1,5)(2,3)",
      perm_9 = "(1,2)(3,5)",
      perm_10 = "(1,3,5)(2,4)"
    ),

    "10" = c(
      sparse_trans = "(1,2)(5,6)(8,9)",
      dense_trans = "(1,2)(3,4)(5,6)(7,8)(9,10)",
      full_cycle = "(1,2,3,4,5,6,7,8,9,10)",
      perm_4 = "(1,3)(2,4)(7,9)",
      perm_5 = "(1,2,3,4)(5,6,7)",
      perm_6 = "(1,5)(2,6)(3,7)(4,8)",
      perm_7 = "(1,2,3,4,5,6)",
      perm_8 = "(1,10)(2,9)(3,8)(4,7)",
      perm_9 = "(1,2)(3,4)(5,6)(7,8)",
      perm_10 = "(1,3,5,7,9)(2,4,6,8,10)"
    )
  )

  perms <- pools[[as.character(p)]]

  if (is.null(perms)) {
    stop("Permutations are defined only for p = 5 or p = 10")
  }

  if (!permutation_type %in% names(perms)) {
    stop("Unknown permutation type")
  }

  if (n_classes > length(perms)) {
    stop("Not enough permutations")
  }

  # Move selected permutation to the first position
  idx <- match(permutation_type, names(perms))
  perms[c(1, idx)] <- perms[c(idx, 1)]

  unname(perms[seq_len(n_classes)])
}


# ============================================================
# Generate class means
# ============================================================

generate_means <- function(
    p,
    n_classes,
    min_distance = 0.05
) {
  for (attempt in seq_len(1000)) {

    means <- matrix(
      runif(p * n_classes),
      nrow = p,
      ncol = n_classes
    )

    if (all(dist(t(means)) > min_distance)) {
      return(means)
    }
  }

  stop("Could not generate sufficiently separated means")
}


# ============================================================
# Generate a complete data-generating process
# ============================================================

generate_dgp <- function(
    scenario,
    p,
    n_classes,
    lambda_dist = "exp",
    permutation_type = "dense_trans",
    seed = 2137
) {

  set.seed(seed)

  scenario <- match.arg(
    scenario,
    c("gipslda", "gipsmultqda", "gipsqda", "lda", "qda")
  )

  stopifnot(p >= 2, n_classes >= 2)

  # Determine scenario properties
  shared_covariance <- scenario %in% c("lda", "gipslda")
  has_symmetry <- scenario %in% c(
    "gipslda", "gipsmultqda", "gipsqda"
  )

  n_matrices <- if (shared_covariance) 1L else n_classes

  # Generate unstructured covariance matrices
  covariances <- lapply(
    seq_len(n_matrices),
    function(i) {
      generate_covariance(p, lambda_dist)
    }
  )

  # Specify true permutations
  permutations <- rep("()", n_classes)

  if (has_symmetry) {

    perms <- get_permutations(
      p,
      permutation_type,
      n_classes
    )

    if (scenario == "gipsqda") {
      permutations <- perms
    } else {
      permutations <- rep(perms[1], n_classes)
    }

    # Project covariance matrices
    covariances <- lapply(
      seq_len(n_matrices),
      function(i) {
        gips::project_matrix(
          covariances[[i]],
          permutations[i]
        )
      }
    )
  }

  # Represent all scenarios using one matrix per class
  if (shared_covariance) {
    covariances <- rep(covariances, n_classes)
  }

  # Numerical symmetry
  covariances <- lapply(
    covariances,
    function(Sigma) (Sigma + t(Sigma)) / 2
  )

  means <- generate_means(p, n_classes)

  list(
    scenario = scenario,
    p = p,
    n_classes = n_classes,
    lambda_dist = lambda_dist,
    permutation_type = permutation_type,
    permutations = permutations,
    covariances = covariances,
    means = means,
    priors = rep(1 / n_classes, n_classes),
    seed = seed
  )
}
