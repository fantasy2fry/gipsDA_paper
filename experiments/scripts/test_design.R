source("R/design.R")
source("config/quick.R")
d <- make_design(config)
stopifnot(nrow(d$dgps) == 5L, nrow(d$blocks) == 10L,
          nrow(d$tasks) == 10L, identical(d, make_design(config)))
source("config/pilot.R")
d <- make_design(config)
stopifnot(nrow(d$dgps) == 20L, nrow(d$blocks) == 120L,
          nrow(d$tasks) == 240L, !anyDuplicated(d$tasks$train_seed))
for (k in config$n_classes) for (n in config$n_per_class) {
  b <- class_counts(n, k, "balanced", 123L)
  i <- class_counts(n, k, "imbalanced", 123L)
  stopifnot(sum(b) == sum(i), sum(i) == n*k, min(i) >= 2L,
            length(unique(i)) > 1L)
}
# Classical DGPs should not be duplicated across permutation types.
config$permutation_type <- c("sparse_trans", "dense_trans", "full_cycle")
config$lambda_dist <- c("exp", "lnorm", "chisq")
config$n_classes <- c(2L, 5L, 10L)
d <- make_design(config)
stopifnot(nrow(d$dgps) == 198L,
          all(d$dgps$permutation_type[d$dgps$scenario %in% c("lda", "qda")] == "none"))
# Regression test: the smallest binary imbalanced design must not equal balanced.
for (seed in 1:10) {
  stopifnot(identical(sort(class_counts(3L, 2L, "imbalanced", seed)), c(2L, 4L)))
}
# Test the publication profile and the reduced Eden coverage profile.
source("config/arxiv_v1.R")
for (k in config$n_classes) for (n in config$n_per_class) {
  b <- class_counts(n, k, "balanced", 123L)
  i <- class_counts(n, k, "imbalanced", 123L)
  stopifnot(sum(b) == sum(i), sum(i) == n*k, min(i) >= 2L,
            length(unique(i)) > 1L)
}
source("config/eden_check.R")
d <- make_design(config)
stopifnot(nrow(d$dgps) == 198L, nrow(d$blocks) == 792L,
          nrow(d$tasks) == 792L, !anyDuplicated(d$tasks$train_seed))
cat("All design tests passed.\n")
