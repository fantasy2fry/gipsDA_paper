# All inference is conditional on the fixed factorial design. DGPs are the units.
run_synthetic_analysis <- function(id) {
  input <- file.path("results", "runs", id)
  out <- analysis_dirs("synthetic", id)
  a <- read_task_matrices(input, TRUE)
  k <- a$meta
  cfg <- a$config
  stopifnot(nrow(k) == nrow(a$design$tasks),
            length(unique(k$dgp_id)) == nrow(a$design$dgps),
            all(table(k$block_id) == cfg$n_reps))
  fields <- c("scenario", "p", "n_classes", "lambda_dist", "permutation_type", "regime", "n_per_class_mean")
  first <- !duplicated(k$block_id)
  blocks <- k[first, c("block_id", "dgp_id", "calibration_status", fields), drop = FALSE]
  stopifnot(!anyDuplicated(blocks[c("dgp_id", "regime", "n_per_class_mean")]))
  for (f in c("dgp_id", "calibration_status", fields)) check_equal(k[[f]], blocks[[f]][match(k$block_id, blocks$block_id)])
  to_block <- function(x) {
    z <- mean_matrix(x, k$block_id)
    z[match(as.character(blocks$block_id), rownames(z)), , drop = FALSE]
  }
  vals <- lapply(a$values, to_block)
  # Accuracy/AUC/log-loss etc. Compare only common-valid tasks before averaging.
  cmp_metrics <- c("accuracy", "auc", "logloss", "penalized_accuracy")
  paired <- setNames(lapply(cmp_metrics, function(m) to_block(paired_matrix(a$values[[m]], m))), cmp_metrics)
  dg <- unique(k[c("dgp_id", "scenario", "p", "n_classes", "lambda_dist", "permutation_type", "calibration_status", "calibration_accuracy")])
  stopifnot(!anyDuplicated(dg$dgp_id))
  write_table(dg, out$tables, "calibration_dgps")
  write_table(as.data.frame(with(dg, table(scenario, calibration_status))), out$tables, "calibration_by_scenario")
  write_table(a$status, out$tables, "model_status")
  write_table(contrasts, out$tables, "contrast_definitions")
  # Cell estimates, marginal learning curves and scenario summaries (design weighted).
  write_table(summarize_values(blocks, vals, fields), out$tables, "cell_descriptive")
  overall <- summarize_values(blocks, vals, character())
  write_table(overall, out$tables, "overall_design_weighted")
  by_scenario <- summarize_values(blocks, vals, "scenario")
  write_table(by_scenario, out$tables, "by_scenario")
  equal <- aggregate(mean ~ model + metric, by_scenario, mean, na.action = na.pass)
  write_table(equal, out$tables, "overall_equal_scenario")
  write_tex(equal, file.path(out$tables, "overall_equal_scenario.tex"))
  curves <- summarize_values(blocks, vals, c("scenario", "regime", "n_per_class_mean"))
  write_table(curves, out$tables, "learning_curves")
  write_table(summarize_values(blocks, vals, c("p", "n_classes", "regime", "n_per_class_mean")), out$tables, "by_dimension_classes")
  write_table(summarize_values(blocks, vals, c("scenario", "p", "n_classes", "regime", "n_per_class_mean")), out$tables, "scenario_dimension_classes")
  # Full cell-level paired comparisons. Holm over all accuracy cell/contrast tests.
  message("Computing DGP-level contrasts (including exploratory signed-rank tests)...")
  cells <- cell_contrasts(blocks, paired, fields)
  write_table(cells, out$tables, "paired_cells")
  pf <- c("scenario", "regime", "n_per_class_mean")
  pooled <- pool_cells(cells, pf)
  write_table(pooled, out$tables, "paired_curves")
  # Sensitivity: keep the original cells, exclude target_not_reached DGPs only.
  good <- blocks$calibration_status == "ok"
  sensitivity <- cell_contrasts(blocks[good, , drop = FALSE], lapply(paired, function(x) x[good, , drop = FALSE]), fields, FALSE)
  # Preserve cells with no successful calibration rather than silently dropping them.
  key <- c(fields, "metric", "contrast")
  encode <- function(z) do.call(paste, c(z[key], sep = "|"))
  absent <- cells[!encode(cells) %in% encode(sensitivity), , drop = FALSE]
  if (nrow(absent)) {
    absent$n_pairs <- 0; absent[c("mean_gain","sd_gain","se","lower","upper","win_fraction","p_signed_rank","p_holm")] <- NA_real_
    sensitivity <- rbind(sensitivity, absent)
  }
  sens <- pool_cells(sensitivity, pf)
  write_table(sens, out$tables, "paired_curves_calibration_ok")
  # Sensitivity descriptives use the retained DGP distribution, not equal cell weights.
  write_table(summarize_values(blocks[good, , drop = FALSE], lapply(vals, function(x) x[good, , drop = FALSE]), pf), out$tables, "learning_curves_calibration_ok")
  writeLines(c("Synthetic analysis; exploratory after inspecting aggregate results.",
               paste("Input rows:", nrow(k)*length(models)), paste("DGPs:", nrow(dg)),
               paste("Calibration ok:", sum(dg$calibration_status == "ok")),
               paste(names(a$input_md5), a$input_md5, sep = ": "), capture.output(sessionInfo())), file.path(out$root, "analysis_info.txt"))
  message("Synthetic analysis written to ", out$root)
}
