# WDBC empirical benchmark; training sizes are TOTAL sample sizes.
# The raw feature representation and MH budget follow the thesis.
breast_config <- list(
  dataset = "wdbc",
  data_path = "data/wdbc.data",
  n_train = c(20L, 30L, 40L, 50L, 60L, 80L, 100L, 150L),
  n_reps = 30L,
  test_fraction = 0.30,
  optimizer = "MH",
  max_iter = 1500L,
  preprocessing = "raw",
  prior_policy = "training_proportions",
  master_seed = 2138L
)

get_breast_config <- function(profile) {
  stopifnot(profile %in% c("quick", "full"))
  config <- breast_config
  if (profile == "quick") {
    config$n_train <- c(20L, 100L)
    config$n_reps <- 2L
    config$master_seed <- 20261206L
  }
  config
}
