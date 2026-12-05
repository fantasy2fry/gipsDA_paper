# Same factor levels, optimization budget and test size as the main study.
# Only Monte Carlo repetitions and learning-curve sizes are reduced.
source("config/arxiv_v1.R", local = TRUE)
config$n_dgp <- 1L
config$n_reps <- 1L
config$n_per_class <- c(3L, 50L)
# Independent test-only seed, separate from the publication run.
config$master_seed <- 20261205L
