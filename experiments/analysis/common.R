# Read-only analysis helpers. No new R dependencies.
models <- c("LDAmod", "QDAmod", "gipsLDA_MAP", "gipsLDA_BMA",
            "gipsLDA_WA_MAP", "gipsLDA_WA_BMA", "gipsQDA_MAP", "gipsQDA_BMA",
            "gipsMultQDA_MAP", "gipsMultQDA_BMA")
contrasts <- data.frame(
  candidate = c("gipsLDA_BMA", "gipsLDA_MAP", "gipsQDA_BMA", "gipsQDA_MAP",
                "gipsMultQDA_BMA", "gipsMultQDA_MAP", "gipsLDA_BMA", "gipsLDA_WA_BMA",
                "gipsQDA_BMA", "gipsMultQDA_BMA", "gipsMultQDA_BMA", "gipsLDA_WA_BMA", "gipsLDA_WA_MAP"),
  reference = c("LDAmod", "LDAmod", "QDAmod", "QDAmod", "QDAmod", "QDAmod",
                "gipsLDA_MAP", "gipsLDA_WA_MAP", "gipsQDA_MAP", "gipsMultQDA_MAP",
                "gipsQDA_BMA", "gipsLDA_BMA", "gipsLDA_MAP"),
  stringsAsFactors = FALSE)
contrasts$contrast <- paste(contrasts$candidate, contrasts$reference, sep = " vs ")
metric_names <- c("accuracy", "auc", "logloss", "penalized_accuracy", "fit_time_sec", "predict_time_sec")
loss_metrics <- c("logloss", "oracle_gap", "fit_time_sec", "predict_time_sec")
write_table <- function(x, out, name) {
  write.csv(x, file.path(out, paste0(name, ".csv")), row.names = FALSE, na = "")
}
analysis_dirs <- function(kind, id) {
  root <- file.path("results", "analysis", kind, id)
  for (p in c("tables", "figures")) dir.create(file.path(root, p), recursive = TRUE, showWarnings = FALSE)
  list(root = root, tables = file.path(root, "tables"), figures = file.path(root, "figures"))
}
check_equal <- function(a, b) stopifnot(isTRUE(all.equal(a, b, check.attributes = FALSE)))
# Verify the exact task/model grid, and return one row of metadata per task.
read_task_matrices <- function(root, synthetic) {
  manifest <- readRDS(file.path(root, "manifest.rds"))
  design <- manifest$signature$design
  tasks <- design$tasks[order(design$tasks$task_id), , drop = FALSE]
  d <- readRDS(file.path(root, "results.rds"))
  metrics <- c(metric_names, if (synthetic) c("oracle_accuracy", "oracle_gap"))
  required <- c("task_id", "model", "status", metrics, "fit_success", "predict_success", "metrics_success")
  stopifnot(all(required %in% names(d)), !anyDuplicated(tasks$task_id),
            !anyNA(d$task_id), !anyNA(d$model), all(d$model %in% models),
            nrow(d) == nrow(tasks) * length(models))
  idx <- order(d$task_id, match(d$model, models))
  stopifnot(identical(as.integer(d$task_id[idx]), rep(as.integer(tasks$task_id), each = length(models))),
            identical(as.character(d$model[idx]), rep(models, times = nrow(tasks))))
  first <- idx[seq.int(1L, length(idx), by = length(models))]
  meta_names <- if (synthetic) c("task_id", "dgp_id", "block_id", "replication_id", "scenario", "p", "n_classes", "lambda_dist", "permutation_type", "regime", "n_per_class_mean", "calibration_status", "calibration_accuracy") else c("task_id", "replication_id", "n_train", "n_test")
  stopifnot(all(meta_names %in% names(d)))
  meta <- d[first, meta_names, drop = FALSE]
  for (k in meta_names) check_equal(d[[k]][idx], rep(meta[[k]], each = length(models)))
  for (k in intersect(names(tasks), names(meta))) check_equal(meta[[k]], tasks[[k]])
  if (synthetic) {
    check_equal(meta$n_per_class_mean, tasks$n_per_class)
    dg <- design$dgps[match(meta$dgp_id, design$dgps$dgp_id), , drop = FALSE]
    for (k in c("scenario", "p", "n_classes", "lambda_dist", "permutation_type")) check_equal(meta[[k]], dg[[k]])
  }
  mat <- function(v) matrix(v[idx], ncol = length(models), byrow = TRUE, dimnames = list(NULL, models))
  values <- setNames(lapply(metrics, function(k) mat(d[[k]])), metrics)
  for (k in c("fit_success", "predict_success", "metrics_success")) values[[k]] <- mat(as.numeric(d[[k]]))
  status <- as.data.frame.matrix(table(factor(d$model, levels = models), d$status))
  status$model <- rownames(status); rownames(status) <- NULL
  list(meta = meta, values = values, design = design, status = status, config = manifest$signature$config,
       input_md5 = tools::md5sum(file.path(root, c("manifest.rds", "results.rds"))))
}
# Vectorized aggregation: NA metrics excluded; all-missing groups stay NA.
mean_matrix <- function(x, group) {
  keep <- is.finite(x)
  x[!keep] <- 0
  n <- rowsum(1 * keep, group, reorder = FALSE)
  ans <- rowsum(x, group, reorder = FALSE) / n
  ans[n == 0] <- NA_real_
  ans
}
# Keys contain one row per independent unit (DGP block, or WDBC split/size).
group_index <- function(keys, fields) {
  if (!length(fields)) return(list(all = seq_len(nrow(keys))))
  split(seq_len(nrow(keys)), interaction(keys[fields], drop = TRUE, lex.order = TRUE))
}
mean_safe <- function(x) if (any(is.finite(x))) mean(x[is.finite(x)]) else NA_real_
sd_safe <- function(x) if (sum(is.finite(x)) >= 2L) sd(x[is.finite(x)]) else NA_real_
q_safe <- function(x, p) if (any(is.finite(x))) unname(quantile(x[is.finite(x)], p)) else NA_real_
# Descriptive moments of unit-level means; SD is dispersion, not an SE.
summarize_values <- function(keys, values, fields) {
  groups <- group_index(keys, fields)
  pieces <- lapply(groups, function(i) {
    out <- do.call(rbind, lapply(names(values), function(metric) {
      x <- values[[metric]][i, , drop = FALSE]
      data.frame(metric = metric, model = colnames(x), n_units = colSums(is.finite(x)),
                 mean = apply(x, 2, mean_safe), sd = apply(x, 2, sd_safe), row.names = NULL)
    }))
    if (length(fields)) cbind(keys[rep(i[1], nrow(out)), fields, drop = FALSE], out) else out
  })
  ans <- do.call(rbind, unname(pieces)); rownames(ans) <- NULL; ans
}
paired_matrix <- function(x, metric) {
  out <- x[, contrasts$candidate, drop = FALSE] - x[, contrasts$reference, drop = FALSE]
  if (metric %in% loss_metrics) out <- -out
  colnames(out) <- contrasts$contrast
  out
}
# Approximate t interval for a mean paired difference at the independent-unit level.
paired_stats <- function(x, test = FALSE) {
  x <- x[is.finite(x)]; n <- length(x)
  m <- mean_safe(x); s <- sd_safe(x); se <- s / sqrt(n)
  h <- if (n >= 2L) qt(.975, n - 1L) * se else NA_real_
  p <- if (!test || n < 2L) NA_real_ else if (all(x == 0)) 1 else
    suppressWarnings(wilcox.test(x, mu = 0, alternative = "two.sided", exact = FALSE)$p.value)
  c(n_pairs = n, mean_gain = m, sd_gain = s, se = se, lower = m-h, upper = m+h,
    win_fraction = if (n) mean(x > 0) else NA_real_, p_signed_rank = p)
}
# Each DGP block first averages valid within-task differences. No pooling of individual test cases.
cell_contrasts <- function(keys, values, fields, test_accuracy = TRUE) {
  groups <- group_index(keys, fields)
  pieces <- lapply(groups, function(i) {
    out <- do.call(rbind, lapply(names(values), function(metric) {
      x <- values[[metric]][i, , drop = FALSE]
      z <- t(vapply(seq_len(ncol(x)), function(j) paired_stats(x[,j], test_accuracy && metric == "accuracy"), numeric(8)))
      colnames(z) <- c("n_pairs", "mean_gain", "sd_gain", "se", "lower", "upper", "win_fraction", "p_signed_rank")
      data.frame(metric = metric, contrast = colnames(x), z, row.names = NULL)
    }))
    cbind(keys[rep(i[1], nrow(out)), fields, drop = FALSE], out)
  })
  ans <- do.call(rbind, unname(pieces)); rownames(ans) <- NULL
  ans$p_holm <- p.adjust(ans$p_signed_rank, method = "holm")
  ans
}
# Equal fixed-cell weighting and independent-DGP variance, for scenario-level curves.
# Welch-Satterthwaite pointwise intervals for the mean over the fixed design cells.
pool_cells <- function(cells, fields) {
  groups <- group_index(cells, c(fields, "metric", "contrast"))
  pieces <- lapply(groups, function(i) {
    x <- cells[i, , drop = FALSE]; good <- is.finite(x$mean_gain)
    m <- sum(good); avg <- mean_safe(x$mean_gain)
    se <- lo <- hi <- NA_real_
    if (m > 0L && all(good) && all(is.finite(x$se))) {
      v <- x$se^2 / m^2; se <- sqrt(sum(v))
      df <- if (sum(v) == 0) Inf else sum(v)^2 / sum(v^2 / (x$n_pairs - 1))
      h <- qt(.975, df) * se; lo <- avg-h; hi <- avg+h
    }
    cbind(x[1, c(fields, "metric", "contrast"), drop = FALSE],
          data.frame(n_cells = nrow(x), n_cells_observed = m, n_dgp_pairs = sum(x$n_pairs),
                     mean_gain = avg, se = se, lower = lo, upper = hi))
  })
  ans <- do.call(rbind, unname(pieces)); rownames(ans) <- NULL; ans
}
# Minimal dependency-free LaTeX table for headline metrics.
write_tex <- function(x, path) {
  keys <- c("accuracy", "auc", "logloss", "oracle_gap")
  keys <- keys[keys %in% x$metric]
  # Match within each metric, not within the original row order.
  m <- sapply(keys, function(k) { z <- x[x$metric == k, ]; z$mean[match(models, z$model)] })
  esc <- function(s) paste(strsplit(s, "_", fixed = TRUE)[[1L]], collapse = "\\_")
  end <- " \\\\"
  lines <- c(paste0("\\begin{tabular}{l", paste(rep("r", length(keys)), collapse = ""), "}"),
             "\\hline", paste0(paste(c("Model", vapply(keys, esc, "")), collapse = " & "), end), "\\hline",
             vapply(seq_along(models), function(i) paste0(paste(c(esc(models[i]), sprintf("%.4f", m[i, ])), collapse = " & "), end), ""),
             "\\hline", "\\end{tabular}")
  writeLines(lines, path)
}
