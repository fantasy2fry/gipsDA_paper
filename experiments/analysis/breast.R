run_breast_analysis <- function(id) {
  a <- read_task_matrices(file.path("results", "real_data", id), FALSE)
  out <- analysis_dirs("breast", id)
  k <- a$meta
  stopifnot(!anyDuplicated(k[c("replication_id", "n_train")]),
            all(table(k$n_train) == a$config$n_reps))
  write_table(a$status, out$tables, "model_status")
  overall <- summarize_values(k, a$values, character())
  write_table(overall, out$tables, "overall_descriptive")
  write_tex(overall, file.path(out$tables, "overall_descriptive.tex"))
  curves <- summarize_values(k, a$values, "n_train")
  write_table(curves, out$tables, "learning_curves")
  paired <- lapply(c("accuracy", "auc", "logloss", "penalized_accuracy"), function(m) {
    x <- paired_matrix(a$values[[m]], m)
    do.call(rbind, lapply(group_index(k, "n_train"), function(i) {
      z <- x[i, , drop = FALSE]
      data.frame(n_train = k$n_train[i[1]], metric = m, contrast = colnames(z),
                 n_pairs = colSums(is.finite(z)), mean_gain = apply(z, 2, mean_safe),
                 sd_gain = apply(z, 2, sd_safe), q025 = apply(z, 2, q_safe, p = .025),
                 q975 = apply(z, 2, q_safe, p = .975),
                 win_fraction = apply(z, 2, function(v) mean_safe(as.numeric(v[is.finite(v)] > 0))), row.names = NULL)
    }))
  })
  paired <- do.call(rbind, paired); rownames(paired) <- NULL
  write_table(paired, out$tables, "paired_splits_descriptive")
  writeLines(c("WDBC: repeated splits of one dataset; descriptive split variation only.",
               "Quantiles are not confidence intervals. No independent-population tests.",
               paste(names(a$input_md5), a$input_md5, sep = ": "), capture.output(sessionInfo())), file.path(out$root, "analysis_info.txt"))
  message("Breast analysis written to ", out$root)
}
