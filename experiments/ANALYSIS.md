# Empirical evaluation: analysis and handover

## Run

From `experiments/`, using the same R/renv setup (no extra packages needed):

```bash
Rscript scripts/test_analysis.R
Rscript scripts/analyze_breast.R breast-full-v1
Rscript scripts/analyze_synthetic.R arxiv-v1-eden

# All figures, from existing CSV tables (no model fits or statistical recomputation):
Rscript scripts/replot_results.R
```

Inputs are the complete `results.rds` and `manifest.rds` in each run directory. The scripts validate the exact task/model grid, match task-level metadata to the saved design, and write derived outputs under `results/analysis/{synthetic,breast}/<run_id>/`. Original simulation files are read-only. Re-running analysis overwrites derived tables only. The standalone plotting script reads the tables and overwrites matching PNG figures. The analysis uses base R; no package version or lockfile changes are needed. Do not mix campaigns.

## Synthetic estimands

- A task is paired across the ten classifiers. Calculate differences only for common-valid tasks, then average the three inner differences within a DGP/size/regime block. Positive gain is better for the candidate: candidate minus reference for accuracy/AUC, reference minus candidate for log-loss. Penalized accuracy includes recorded model failures. Missing ordinary metrics are not imputed.
- The independent unit at each fixed factorial cell and training size/regime is the DGP, not a task, test case, or model row. The same DGPs and test draws are reused across sizes/regimes; no independent-sample inference across those repeated points is implied.
- `paired_cells.csv`: mean paired difference, SD, standard error, pointwise approximate t interval for the mean, win fraction, and two-sided Wilcoxon signed-rank p-value for accuracy only, computed on DGP-level differences. The signed-rank test assumes an appropriately symmetric difference distribution and is not a test of the mean under arbitrary asymmetry. Holm adjustment covers all finite accuracy cell/contrast p-values together; no p-values for AUC/log-loss/penalized accuracy. Report effect sizes and uncertainty rather than p-values alone. Zero differences are retained in descriptive summaries; all-zero vectors get p=1 by convention. These are exploratory analyses: aggregate results had already been inspected before specifying this implementation. Do not call them preregistered or confirmatory.
- `paired_curves.csv`: fixed-cell means weighted equally within a scenario, size and regime. The standard error combines independent cell-specific DGP mean variances, with Welch-Satterthwaite approximate pointwise intervals (not simultaneous confidence bands). Dependence across curve points is not ignored in any joint test because no joint curve test is performed. If a cell lacks data, the observed-cell mean is reported with the count and intervals are suppressed. These intervals are Monte Carlo uncertainty conditional on this fixed design, not uncertainty over arbitrary real datasets.
- `overall_design_weighted.csv` averages DGP-block means according to the simulated grid. `overall_equal_scenario.csv` averages the five scenario means equally (under the complete design). The former weights each structured scenario three times as much as each classical one. Both estimands are legitimate but distinct. `cell_descriptive.csv` and the dimension/class tables are available for detailed reporting; their SDs are dispersion of block means, not standard errors.
- Calibration sensitivity retains only DGPs with `calibration_status == "ok"`. The main analysis retains every DGP. The sensitivity paired curves use equal fixed-cell weights among observed cells and explicitly record missing cells; sensitivity descriptive learning curves use the observed DGP distribution, so the two are not identical estimands if cells have different retained counts. Calibration selection changes the population of DGPs; report it as sensitivity, not a replacement of the primary analysis.
- Runtime summaries are descriptive means of elapsed fit/prediction time; hardware and concurrent workloads matter. No tests on timing. Success rates use all attempts.

## Breast Cancer (WDBC)

Repeated stratified splits of one observed dataset are not independent population draws. Report descriptive averages, SDs and paired split-level difference quantiles, not population-level confidence intervals or naive signed-rank significance. The empirical 2.5/97.5% quantiles describe split-to-split variation, not a confidence interval. All model comparisons at a training size use identical splits; nested training sets share the test sample within each repetition.

## Outputs

- `tables/model_status.csv`, `calibration_dgps.csv` and `calibration_by_scenario.csv` (synthetic only): diagnostics.
- `tables/overall_*.csv`, `overall_*.tex`: headline tables. The TeX snippets are tabular environments, ready to include in manuscript wrappers.
- `tables/learning_curves.csv`, dimension/class detail, cell descriptions: performance and diagnostic metrics by design factors.
- `tables/paired_cells.csv`, `paired_curves.csv`, `paired_curves_calibration_ok.csv`: synthetic differences, intervals and sensitivity.
- `tables/paired_splits_descriptive.csv`: WDBC paired descriptive differences and quantiles.
- `figures/*.png`: original all-model learning curves and selected baseline contrasts at 300 DPI. Each synthetic metric has a separate PNG per training regime (`_balanced`, `_imbalanced`); WDBC retains its three-metric panel. Each curve uses circular point markers only, with color and line style distinguishing models.
- `figures/by_family/*.png`: additional LDA-only and QDA-only learning curves, with identical data and axis scales to their corresponding all-model views. These views do not replace the original ten-model figures. X positions are equally spaced design-grid points, not a linear numeric scale; labels give the actual sample sizes.

### Regenerate figures only

```bash
# Both main runs, all layouts
Rscript scripts/replot_results.R
# One run, all layouts
Rscript scripts/replot_results.R synthetic arxiv-v1-eden
Rscript scripts/replot_results.R breast breast-full-v1
# One run, original all-model layout only (plus paired gains)
Rscript scripts/replot_results.R synthetic arxiv-v1-eden all
# One run, family layouts only (plus paired gains)
Rscript scripts/replot_results.R synthetic arxiv-v1-eden family
```

The plot code is entirely in `scripts/replot_results.R`; `analysis/plots.R` is obsolete. The analysis scripts now generate tables only. Existing PDFs are not automatically deleted; remove them explicitly if desired. Neither plot generation nor PDF cleanup requires rerunning models or statistical analysis.
- `analysis_info.txt`: run metadata, input checksums, and session details.

## Final handover

Preserve both raw run manifests, aggregated RDS/CSV files, design metadata, original job logs and the original Eden checkpoints/DGP files (or an external archive). Share derived outputs with collaborators separately from code; do not commit generated runs to Git. Record the synthetic campaign commit, environment, actual job durations and any run-specific deviations. A successful model evaluation is not evidence that a scientific hypothesis is true. Before submission, inspect plots, contrast intervals, calibration sensitivity, and any systematic exceptions. WDBC findings are illustrative of one dataset.

Current implementation is independent of the simulation code. Both full analysis runs completed and the exported tables and 42 PNGs were reviewed. See [RESULTS.md](RESULTS.md) for exact findings, multiplicity limitations and sensitivity coverage. Raw RDS inputs and the analysis test log were not included in the exported archive; retain them and run the test script locally if not already done.
