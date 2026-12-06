# Standalone figure generation from existing analysis CSVs (base R only).
# Run from experiments/:
#   Rscript scripts/replot_results.R
#   Rscript scripts/replot_results.R synthetic arxiv-v1-eden [both|all|family]
#   Rscript scripts/replot_results.R breast breast-full-v1 [both|all|family]
# No model fitting, statistical recomputation or modification of input tables.

# ============================================================
# Plot style
# ============================================================

models <- c("LDAmod", "QDAmod", "gipsLDA_MAP", "gipsLDA_BMA",
            "gipsLDA_WA_MAP", "gipsLDA_WA_BMA", "gipsQDA_MAP", "gipsQDA_BMA",
            "gipsMultQDA_MAP", "gipsMultQDA_BMA")

# Preserve the original family colors and line styles. All points are dots.
model_colors <- setNames(c("#333333", "#999999", "#0072B2", "#0072B2",
                           "#56B4E9", "#56B4E9", "#D55E00", "#D55E00",
                           "#009E73", "#009E73"), models)
model_types <- setNames(c(3, 3, 2, 1, 2, 1, 2, 1, 2, 1), models)
model_families <- list(
  LDA = c("LDAmod", "gipsLDA_MAP", "gipsLDA_BMA", "gipsLDA_WA_MAP", "gipsLDA_WA_BMA"),
  QDA = c("QDAmod", "gipsQDA_MAP", "gipsQDA_BMA", "gipsMultQDA_MAP", "gipsMultQDA_BMA")
)
metric_labels <- c(accuracy = "Accuracy", auc = "AUC", logloss = "Log-loss",
                   oracle_gap = "Oracle gap", fit_time_sec = "Fit time (s)",
                   predict_time_sec = "Prediction time (s)")
scenario_order <- c("gipslda", "gipsmultqda", "gipsqda", "lda", "qda")
regime_order <- c("balanced", "imbalanced")
main_gains <- c("gipsLDA_BMA vs LDAmod", "gipsQDA_BMA vs QDAmod",
                "gipsMultQDA_BMA vs QDAmod")
gain_cols <- setNames(c("#0072B2", "#D55E00", "#009E73"), main_gains)

# ============================================================
# Graphics device and shared panel helpers
# ============================================================

save_png <- function(path, width, height, draw) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  # Write to a temporary file first, so an interrupted draw does not replace
  # an existing figure with a partial file.
  tmp <- tempfile(pattern = ".plot-", tmpdir = dirname(path), fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)
  args <- list(filename = tmp, width = width, height = height, units = "in",
               res = 300, pointsize = 12, bg = "white")
  if (capabilities("cairo")) args$type <- "cairo"
  do.call(grDevices::png, args)
  tryCatch(draw(), finally = grDevices::dev.off())
  if (!file.exists(tmp) || file.info(tmp)$size <= 0L) stop("PNG not created: ", path)
  if (!file.rename(tmp, path)) stop("Could not publish PNG: ", path)
}

metric_ylim <- function(x) {
  x <- x[is.finite(x)]
  if (!length(x)) return(c(0, 1))
  r <- range(x)
  if (diff(r) == 0) r <- r + c(-1, 1) * max(abs(r[1]) * .05, .01)
  r + c(-1, 1) * diff(r) * .04
}

open_panel <- function(ns, ylim, main, xlabel, ylabel) {
  # Ordinal design-grid positions; actual sample sizes shown on the axis.
  stopifnot(length(ns) > 0L)
  plot(seq_along(ns), rep(NA_real_, length(ns)), type = "n", xaxt = "n",
       yaxt = "n", xlab = xlabel, ylab = ylabel, main = main, ylim = ylim,
       xlim = c(.8, length(ns) + .2), xaxs = "i", yaxs = "i")
  ticks <- pretty(ylim, n = 5)
  ticks <- ticks[ticks >= ylim[1] & ticks <= ylim[2]]
  abline(h = ticks, col = "grey90", lty = 1)
  axis(1, at = seq_along(ns), labels = ns, cex.axis = .9)
  axis(2, at = ticks, las = 1, cex.axis = .9)
}

curve_panel <- function(x, size, metric, main, ylim, xlabel,
                        selected = models, ns = sort(unique(x[[size]]))) {
  open_panel(ns, ylim, main, xlabel, metric_labels[[metric]])
  for (m in selected) {
    z <- x[x$model == m, , drop = FALSE]
    stopifnot(!anyDuplicated(z[[size]]))
    yy <- z$mean[match(ns, z[[size]])]
    lines(seq_along(ns), yy, col = model_colors[m], lty = model_types[m],
          lwd = 1.8, type = "b", pch = 16, cex = .65)
  }
}

model_legend <- function(selected = models) {
  plot.new()
  legend("center", legend = selected, col = model_colors[selected],
         lty = model_types[selected], pch = 16, lwd = 1.8, pt.cex = .75,
         bty = "n", cex = 1.0, seg.len = 3, y.intersp = 1.15)
}

synthetic_layout <- function() {
  par(mfrow = c(2, 3), mar = c(4, 4, 3, 1), oma = c(.5, 0, 2.5, 0),
      mgp = c(2.5, .65, 0), family = "sans")
}

# ============================================================
# Learning curves: original all-model view plus family views
# ============================================================

plot_synthetic_curves <- function(curves, out, layout_mode) {
  layouts <- list()
  if (layout_mode %in% c("both", "all")) layouts$all <- models
  if (layout_mode %in% c("both", "family")) layouts <- c(layouts, model_families)
  for (metric in names(metric_labels)) {
    x <- curves[curves$metric == metric, , drop = FALSE]
    if (!nrow(x)) next
    # Identical scale across regimes and all/family views of this metric.
    lim <- metric_ylim(x$mean)
    ns <- sort(unique(x$n_per_class_mean))
    for (r in intersect(regime_order, unique(x$regime))) {
      for (f in names(layouts)) {
        selected <- layouts[[f]]
        z <- x[x$regime == r & x$model %in% selected, , drop = FALSE]
        dest <- if (f == "all") out else file.path(out, "by_family")
        suffix <- if (f == "all") r else paste(r, f, sep = "_")
        path <- file.path(dest, paste0("learning_curves_", metric, "_", suffix, ".png"))
        save_png(path, 13, 8, function() {
          synthetic_layout()
          for (s in scenario_order) {
            w <- z[z$scenario == s, , drop = FALSE]
            curve_panel(w, "n_per_class_mean", metric, s, lim,
                        "Training observations per class", selected, ns)
          }
          model_legend(selected)
          heading <- paste("Synthetic learning curves -", r)
          if (f != "all") heading <- paste(heading, "-", f)
          mtext(heading, side = 3, outer = TRUE, line = .7, cex = 1.25)
          mtext("Ordered sample-size grid", side = 1, outer = TRUE, line = 0, cex = .75)
        })
      }
    }
  }
}

plot_breast_curves <- function(curves, out, layout_mode) {
  layouts <- list()
  if (layout_mode %in% c("both", "all")) layouts$all <- models
  if (layout_mode %in% c("both", "family")) layouts <- c(layouts, model_families)
  ns <- sort(unique(curves$n_train))
  for (f in names(layouts)) {
    selected <- layouts[[f]]
    path <- if (f == "all") file.path(out, "learning_curves.png") else
      file.path(out, "by_family", paste0("learning_curves_", f, ".png"))
    save_png(path, 10.5, 7.5, function() {
      par(mfrow = c(2, 2), mar = c(4, 4, 3, 1), oma = c(.5, 0, 2, 0),
          mgp = c(2.5, .65, 0), family = "sans")
      for (metric in c("accuracy", "auc", "logloss")) {
        all_x <- curves[curves$metric == metric, , drop = FALSE]
        x <- all_x[all_x$model %in% selected, , drop = FALSE]
        curve_panel(x, "n_train", metric, "WDBC", metric_ylim(all_x$mean),
                    "Total training observations", selected, ns)
      }
      model_legend(selected)
      heading <- if (f == "all") "Breast Cancer Wisconsin" else paste("Breast Cancer Wisconsin -", f)
      mtext(heading, outer = TRUE, side = 3, line = .5, cex = 1.2)
      mtext("Ordered sample-size grid", side = 1, outer = TRUE, line = 0, cex = .75)
    })
  }
}

# ============================================================
# Paired accuracy gains (unchanged estimands, circular markers)
# ============================================================

gain_panel <- function(z, size, main, ylim, interval, xlabel,
                       ns = sort(unique(z[[size]]))) {
  open_panel(ns, ylim, main, xlabel, "Accuracy gain (percentage points)")
  abline(h = 0, lty = 2, col = "grey50")
  for (m in main_gains) {
    w <- z[z$contrast == m, , drop = FALSE]
    stopifnot(!anyDuplicated(w[[size]]))
    w <- w[match(ns, w[[size]]), , drop = FALSE]
    j <- seq_along(ns)
    if (interval) segments(j, 100 * w$lower, j, 100 * w$upper,
                           col = gain_cols[m], lwd = 1)
    lines(j, 100 * w$mean_gain, type = "b", pch = 16, cex = .65,
          lwd = 1.8, col = gain_cols[m])
  }
}

gain_legend <- function() {
  plot.new()
  legend("center", legend = c("gipsLDA_BMA vs LDAmod", "gipsQDA_BMA vs QDAmod",
                               "gipsMultQDA_BMA vs QDAmod"),
         col = gain_cols[main_gains], lty = 1, pch = 16, lwd = 1.8,
         bty = "n", cex = .8, seg.len = 2, y.intersp = 1.2)
}

plot_synthetic_gains <- function(pooled, out) {
  x <- pooled[pooled$metric == "accuracy" & pooled$contrast %in% main_gains, , drop = FALSE]
  lim <- metric_ylim(100 * c(0, x$mean_gain, x$lower, x$upper))
  ns <- sort(unique(x$n_per_class_mean))
  for (r in intersect(regime_order, unique(x$regime))) {
    z <- x[x$regime == r, , drop = FALSE]
    save_png(file.path(out, paste0("paired_accuracy_gains_", r, ".png")), 13, 8, function() {
      synthetic_layout()
      for (s in scenario_order) {
        w <- z[z$scenario == s, , drop = FALSE]
        gain_panel(w, "n_per_class_mean", s, lim, TRUE, "Training observations per class", ns)
      }
      gain_legend()
      mtext(paste("Paired mean accuracy gains -", r, "(pointwise 95% intervals)"),
            side = 3, outer = TRUE, line = .7, cex = 1.1)
      mtext("Ordered sample-size grid", side = 1, outer = TRUE, line = 0, cex = .75)
    })
  }
}

plot_breast_gains <- function(paired, out) {
  x <- paired[paired$metric == "accuracy" & paired$contrast %in% main_gains, , drop = FALSE]
  save_png(file.path(out, "paired_accuracy_gains.png"), 9.5, 5.2, function() {
    layout(matrix(c(1, 2), nrow = 1), widths = c(2.8, 1.7))
    par(mar = c(4.5, 5, 3, 1), mgp = c(2.7, .65, 0), family = "sans")
    gain_panel(x, "n_train", "WDBC: descriptive paired gains",
               metric_ylim(100 * c(0, x$mean_gain)), FALSE, "Total training observations")
    par(mar = c(1, .2, 1, .2))
    gain_legend()
  })
}

# ============================================================
# Read the saved tables and generate one or both experiment sets
# ============================================================

read_table <- function(root, name, required) {
  path <- file.path(root, "tables", paste0(name, ".csv"))
  if (!file.exists(path)) stop("Missing analysis table: ", path, ". Run the original analysis first.")
  x <- read.csv(path, stringsAsFactors = FALSE)
  stopifnot(nrow(x) > 0L, all(required %in% names(x)))
  x
}

replot_run <- function(kind, id, layout_mode = "both") {
  stopifnot(kind %in% c("synthetic", "breast"),
            grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$", id),
            layout_mode %in% c("both", "all", "family"))
  root <- file.path("results", "analysis", kind, id)
  out <- file.path(root, "figures")
  synthetic <- kind == "synthetic"
  factors <- if (synthetic) c("scenario", "regime", "n_per_class_mean") else "n_train"
  curves <- read_table(root, "learning_curves", c(factors, "model", "metric", "mean"))
  gains <- read_table(root, if (synthetic) "paired_curves" else "paired_splits_descriptive",
                      c(factors, "contrast", "metric", "mean_gain", if (synthetic) c("lower", "upper")))
  stopifnot(all(curves$model %in% models), all(models %in% curves$model),
            !anyDuplicated(curves[c(factors, "model", "metric")]),
            !anyDuplicated(gains[c(factors, "contrast", "metric")]),
            all(main_gains %in% gains$contrast[gains$metric == "accuracy"]))
  if (synthetic) {
    stopifnot(all(scenario_order %in% curves$scenario), all(regime_order %in% curves$regime))
    plot_synthetic_curves(curves, out, layout_mode)
    plot_synthetic_gains(gains, out)
  } else {
    stopifnot(all(c("accuracy", "auc", "logloss") %in% curves$metric))
    plot_breast_curves(curves, out, layout_mode)
    plot_breast_gains(gains, out)
  }
  message("PNG figures written to ", out)
}

args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) {
  replot_run("synthetic", "arxiv-v1-eden")
  replot_run("breast", "breast-full-v1")
} else if (length(args) %in% c(2L, 3L)) {
  replot_run(args[1], args[2], if (length(args) == 3L) args[3] else "both")
} else {
  stop("Usage: Rscript scripts/replot_results.R [synthetic|breast RUN_ID [both|all|family]]")
}
