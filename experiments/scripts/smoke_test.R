
source("R/baselines/LDAmod.R")
source("R/baselines/QDAmod.R")

library(gipsDA)

# ============================================================
# Reproducibility
# ============================================================

set.seed(2137)

stopifnot(
  packageVersion("gips") == "1.3.1",
  packageVersion("gipsDA") == "1.0.0"
)

# ============================================================
# Generate simple symmetric Gaussian data
# ============================================================

p <- 5
n_classes <- 2

Sigma <- matrix(0.3, nrow = p, ncol = p)
diag(Sigma) <- 1

means <- list(
  rep(0, p),
  rep(1, p)
)

generate_data <- function(n_per_class) {
  parts <- lapply(seq_len(n_classes), function(k) {
    x <- MASS::mvrnorm(
      n = n_per_class,
      mu = means[[k]],
      Sigma = Sigma
    )

    df <- as.data.frame(x)
    df$Y <- factor(k, levels = seq_len(n_classes))

    df
  })

  do.call(rbind, parts)
}

train <- generate_data(30)
test <- generate_data(500)

# ============================================================
# Model definitions
# ============================================================

models <- list(

  LDAmod = function() {
    ldamod(Y ~ ., data = train)
  },

  QDAmod = function() {
    qdamod(Y ~ ., data = train)
  },

  gipsLDA_MAP = function() {
    gipslda(
      Y ~ ., data = train,
      weighted_avg = FALSE,
      MAP = TRUE, optimizer = "BF"
    )
  },

  gipsLDA_BMA = function() {
    gipslda(
      Y ~ ., data = train,
      weighted_avg = FALSE,
      MAP = FALSE, optimizer = "BF"
    )
  },

  gipsLDA_WA_MAP = function() {
    gipslda(
      Y ~ ., data = train,
      weighted_avg = TRUE,
      MAP = TRUE, optimizer = "BF"
    )
  },

  gipsLDA_WA_BMA = function() {
    gipslda(
      Y ~ ., data = train,
      weighted_avg = TRUE,
      MAP = FALSE, optimizer = "BF"
    )
  },

  gipsQDA_MAP = function() {
    gipsqda(
      Y ~ ., data = train,
      MAP = TRUE, optimizer = "BF"
    )
  },

  gipsQDA_BMA = function() {
    gipsqda(
      Y ~ ., data = train,
      MAP = FALSE, optimizer = "BF"
    )
  },

  gipsMultQDA_MAP = function() {
    gipsmultqda(
      Y ~ ., data = train,
      MAP = TRUE, optimizer = "BF"
    )
  },

  gipsMultQDA_BMA = function() {
    gipsmultqda(
      Y ~ ., data = train,
      MAP = FALSE, optimizer = "BF"
    )
  }
)

# ============================================================
# Fit and evaluate each model on identical data
# ============================================================

results <- lapply(names(models), function(model_name) {

  message("Running: ", model_name)

  set.seed(123)

  fit_time <- system.time({
    fit <- models[[model_name]]()
  })[["elapsed"]]

  predict_time <- system.time({
    prediction <- predict(fit, newdata = test)
  })[["elapsed"]]

  stopifnot(
    length(prediction$class) == nrow(test),
    all(is.finite(prediction$posterior)),
    all(abs(rowSums(prediction$posterior) - 1) < 1e-6)
  )

  data.frame(
    model = model_name,
    accuracy = mean(prediction$class == test$Y),
    fit_time_sec = fit_time,
    predict_time_sec = predict_time
  )
})

results <- do.call(rbind, results)

print(results, row.names = FALSE)

cat("\nAll 10 models completed successfully.\n")
