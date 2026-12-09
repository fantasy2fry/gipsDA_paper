# Pure data-loading and design functions. No fitting or external dependencies.
read_breast <- function(path) {
  raw <- read.csv(path, header = FALSE,
                  colClasses = c("character", "character", rep("numeric", 30L)),
                  stringsAsFactors = FALSE)
  stopifnot(nrow(raw) == 569L, ncol(raw) == 32L,
            !anyNA(raw), !anyDuplicated(raw[[1L]]),
            all(raw[[2L]] %in% c("B", "M")))
  features <- raw[, 3:32, drop = FALSE]
  names(features) <- paste0("X", seq_len(30L))
  stopifnot(all(is.finite(as.matrix(features))))
  features$Y <- factor(raw[[2L]], levels = c("B", "M"))
  stopifnot(identical(as.integer(table(features$Y)), c(357L, 212L)))
  features
}

# Preserve both classes; approximate the development pool's class proportions.
# For a binary task, these class counts are nondecreasing in total training size.
breast_train_counts <- function(n, pool_counts) {
  stopifnot(length(pool_counts) == 2L, n >= 4L, n <= sum(pool_counts),
            n == as.integer(n), all(pool_counts >= 2L))
  low <- max(2L, n - pool_counts[2L])
  high <- min(pool_counts[1L], n - 2L)
  first <- max(low, min(high, round(n * pool_counts[1L] / sum(pool_counts))))
  as.integer(c(first, n - first))
}

make_breast_design <- function(data, config) {
  stopifnot(is.factor(data$Y), identical(levels(data$Y), c("B", "M")),
            config$test_fraction > 0, config$test_fraction < 1,
            config$n_reps >= 1L, !anyDuplicated(config$n_train),
            all(config$n_train >= 4L), all(config$n_train == as.integer(config$n_train)))
  by_class <- split(seq_len(nrow(data)), data$Y)
  n_test <- as.integer(round(lengths(by_class) * config$test_fraction))
  pool_counts <- lengths(by_class) - n_test
  stopifnot(all(n_test >= 1L), all(pool_counts >= 2L),
            max(config$n_train) <= sum(pool_counts))

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(config$master_seed)
  seeds <- sample.int(1000000000L, 2L * config$n_reps, replace = FALSE)
  split_seeds <- seeds[seq_len(config$n_reps)]
  model_seeds <- seeds[config$n_reps + seq_len(config$n_reps)]

  splits <- lapply(seq_len(config$n_reps), function(r) {
    set.seed(split_seeds[r])
    ordered <- lapply(by_class, function(idx) idx[sample.int(length(idx))])
    test <- sort(unlist(Map(function(idx, n) head(idx, n), ordered, n_test),
                        use.names = FALSE))
    pool <- Map(function(idx, n) tail(idx, length(idx) - n), ordered, n_test)
    list(test = test, pool = pool)
  })

  tasks <- expand.grid(n_train = config$n_train,
                       replication_id = seq_len(config$n_reps),
                       KEEP.OUT.ATTRS = FALSE)
  tasks$task_id <- seq_len(nrow(tasks))
  tasks$split_seed <- split_seeds[tasks$replication_id]
  tasks$model_seed <- model_seeds[tasks$replication_id]
  tasks$n_test <- sum(n_test)
  list(tasks = tasks, splits = splits, test_counts = n_test, pool_counts = pool_counts)
}

breast_indices <- function(design, task) {
  split <- design$splits[[task$replication_id]]
  counts <- breast_train_counts(task$n_train, lengths(split$pool))
  train <- sort(unlist(Map(function(idx, n) head(idx, n), split$pool, counts),
                       use.names = FALSE))
  stopifnot(length(train) == task$n_train,
            !anyDuplicated(train), !anyDuplicated(split$test),
            length(intersect(train, split$test)) == 0L)
  list(train = train, test = split$test)
}
