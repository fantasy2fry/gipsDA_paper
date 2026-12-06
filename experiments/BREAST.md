# Breast Cancer Wisconsin Diagnostic — empirical benchmark

This add-on is independent of the synthetic campaign. It uses the existing
model roster and evaluator, and does not change any file under `R/`, any
synthetic configuration, or the cluster runner. Install in a local development
checkout, not the checkout currently running the synthetic campaign on Eden.

## Protocol

- 569 observations, 30 raw predictors, two diagnosis classes; identifier removed.
- 30 independently randomized stratified holdout splits of the same dataset.
  The test set contains 107 benign and 64 malignant observations in each split.
  The remaining 398 observations form the development pool.
- Within each split, randomize the development pool within each class once,
  and construct nested training subsets of total size 20, 30, 40, 50, 60, 80,
  100 and 150. Training counts approximate the class proportions of the pool,
  with at least two observations per class. Test observations are never used
  to fit models. The same test set is reused for every size and model in a split.
- All ten classifiers in `R/models.R`; empirical training class priors passed
  explicitly to each classifier. MH with 1,500 iterations for gipsDA, matching
  the budget of the thesis real-data script. No oracle, no DGP calibration.
- Preserve the original feature scales for the primary experiment, for continuity
  with the thesis. This is a deliberate choice, not a claim that raw units are
  optimal for covariance symmetry or fixed regularization. A prespecified
  train-only standardized sensitivity analysis could be added separately.
- The full run has 240 tasks and 2,400 model rows. The quick profile has two
  holdout splits, two sizes (20, 100) and 40 rows, with the same MH budget and
  a separate seed. It is an engineering check, not part of the final results.

Compared with the original thesis, the new split design is stratified and uses
fixed holdout sets across sizes within a replicate, rather than a variable-size
training set with its full complement used for testing. The historical code
already paired models on common splits. The new design additionally pairs MAP
and averaging variants, records probability metrics and diagnostics, and saves
one checkpoint per task. The result is not a literal numerical replication.

## Run (from `experiments/`)

```bash
mkdir -p data
curl -fL https://archive.ics.uci.edu/ml/machine-learning-databases/breast-cancer-wisconsin/wdbc.data -o data/wdbc.data
Rscript scripts/test_breast_design.R

# Small end-to-end benchmark at the final MH budget.
VECLIB_MAXIMUM_THREADS=1 OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 \
  Rscript scripts/run_breast.R quick 4 breast-quick-v1

# Run only after inspecting model statuses and measured quick runtime.
VECLIB_MAXIMUM_THREADS=1 OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 \
  Rscript scripts/run_breast.R full 8 breast-full-v1
```

Requires the same R/renv environment as the synthetic experiment. Do not run
substantial workloads on the Eden login node. `mclapply` is supported on
macOS/Linux; use one worker on Windows. The runner is independent of the
existing synthetic Slurm profiles; no additional Slurm profile is needed for
local execution. The CPU count can be changed on resume; do not modify the
run's source files, data, environment, profile or config.

## Results

`results/real_data/<run_id>/` contains `manifest.rds` (including exact split
indices, seeds, dataset and source hashes), `tasks.csv`, `sessionInfo.txt`,
`checkpoints/task_*.rds`, `results.rds` and `results.csv`. Join models by
`task_id` for paired contrasts. Class counts are recorded in B,M order. There
are no fabricated oracle or DGP columns. Each row has the common evaluation
metrics, elapsed time, success flags and diagnostics. A complete run has 10
rows per task, including failures; inspect status separately.

To resume after interruption, confirm that no previous process is running and
remove a stale `.running/` lock if one remains; then use exactly the same run
ID, profile, data, environment and source code. The runner skips existing
checkpoints and aggregates after all tasks are present. Do not use the quick
results in publication estimates.

## Inference caveat

The 30 holdout splits reuse the same 569 observations and overlap. They do not
constitute 30 independent population samples. Report paired descriptive
learning curves and split-to-split variability. Do not use the synthetic
DGP-level inference procedure or interpret a naive signed-rank test on these
splits as independent population-level evidence. A justified dependence-aware
inference method would be a separate analysis decision.

## Validation status

The full `breast-full-v1` run completed locally with eight workers in 175.51 seconds, saving all 2,400 model rows with status `ok`. Its analysis tables and PNG figures have been generated and reviewed; see [RESULTS.md](RESULTS.md). Preserve the original raw input, manifest and run log.
