# No model fitting; checks split design against the downloaded data.
source("config/breast.R")
source("scripts/breast_design.R")
config <- get_breast_config("full")
data <- read_breast(config$data_path)
d <- make_breast_design(data, config)
stopifnot(identical(d, make_breast_design(data, config)),
          nrow(d$tasks) == 240L,
          length(d$splits) == 30L,
          identical(d$test_counts, c(107L, 64L)),
          !anyDuplicated(d$tasks$task_id))
for (r in seq_len(config$n_reps)) {
  tasks <- d$tasks[d$tasks$replication_id == r, , drop = FALSE]
  tasks <- tasks[order(tasks$n_train), , drop = FALSE]
  previous <- integer(0)
  reference_test <- d$splits[[r]]$test
  for (i in seq_len(nrow(tasks))) {
    task <- tasks[i, , drop = FALSE]
    idx <- breast_indices(d, task)
    stopifnot(length(idx$train) == task$n_train,
              identical(idx$test, reference_test),
              all(previous %in% idx$train),
              !length(intersect(idx$train, idx$test)),
              all(table(data$Y[idx$train]) >= 2L),
              identical(as.integer(table(data$Y[idx$test])), c(107L, 64L)))
    previous <- idx$train
  }
}
q <- make_breast_design(data, get_breast_config("quick"))
stopifnot(nrow(q$tasks) == 4L)
message("WDBC design tests passed: 240 full tasks, 4 quick tasks.")
