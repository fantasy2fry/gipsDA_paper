
# ============================================================
# Model specifications
# ============================================================

get_model_specs <- function() {

  data.frame(
    model = c(
      "LDAmod",
      "QDAmod",
      "gipsLDA_MAP",
      "gipsLDA_BMA",
      "gipsLDA_WA_MAP",
      "gipsLDA_WA_BMA",
      "gipsQDA_MAP",
      "gipsQDA_BMA",
      "gipsMultQDA_MAP",
      "gipsMultQDA_BMA"
    ),

    family = c(
      "lda",
      "qda",
      rep("gipslda", 4),
      rep("gipsqda", 2),
      rep("gipsmultqda", 2)
    ),

    MAP = c(
      NA, NA,
      TRUE, FALSE,
      TRUE, FALSE,
      TRUE, FALSE,
      TRUE, FALSE
    ),

    weighted_avg = c(
      NA, NA,
      FALSE, FALSE,
      TRUE, TRUE,
      NA, NA,
      NA, NA
    ),

    stringsAsFactors = FALSE
  )
}


# ============================================================
# Fit a selected classifier
# ============================================================

fit_model <- function(
    spec,
    train,
    optimizer,
    max_iter = 1000,
    prior = NULL
) {

  model_function <- switch(
    spec$family,
    lda = ldamod,
    qda = qdamod,
    gipslda = gipsDA::gipslda,
    gipsqda = gipsDA::gipsqda,
    gipsmultqda = gipsDA::gipsmultqda,
    stop("Unknown model family")
  )

  args <- list(
    Y ~ .,
    data = train
  )

  if (!is.null(prior)) {
    args$prior <- prior
  }

  # Additional arguments for gipsDA classifiers
  if (!is.na(spec$MAP)) {

    args$MAP <- spec$MAP
    args$optimizer <- optimizer
    args$show_progress_bar <- FALSE
    args$store_probabilities <- TRUE

    if (optimizer == "MH") {
      args$max_iter <- max_iter
    }
  }

  # Alternative gipsLDA covariance estimator
  if (!is.na(spec$weighted_avg)) {
    args$weighted_avg <- spec$weighted_avg
  }

  do.call(model_function, args)
}
