# gipsDA — empirical evaluation for arXiv v1

This directory contains a reproducible Monte Carlo benchmark for the `gipsDA` R package. It evaluates Gaussian discriminant classifiers that exploit permutation symmetries in covariance matrices against the modified classical LDA and QDA baselines used in the original engineering thesis. The simulation pipeline is deliberately separate from manuscript preparation, plotting, and statistical inference.

**Current scope:** synthetic Gaussian data, ten classifiers, five covariance scenarios, paired evaluation, balanced and imbalanced training samples, calibrated Bayes difficulty, runtime and failure diagnostics, resumable execution on a local computer or the Eden CPU cluster.

**Status (2026-12-06):** the synthetic pipeline and Eden deployment have been validated end to end. The reduced full-factorial Eden test completed all 7,920 model evaluations with status `ok`. The main publication campaign, formal statistical analysis, publication figures and Breast Cancer Wisconsin Diagnostic experiment are separate next steps. Do not interpret pilot results as final scientific findings.

## 1. Research objectives

The benchmark is designed to investigate the following questions, rather than to establish a predetermined ranking of methods:

1. **Benefit of symmetry:** when does exploiting covariance symmetry improve classification, particularly with small training samples and under correctly specified or misspecified structural assumptions?
2. **Shared versus class-specific symmetry:** how do gipsMultQDA and gipsQDA compare when covariance matrices differ across classes but their symmetries are shared or class-specific?
3. **MAP versus averaging:** how does choosing a single estimated symmetry compare with averaging covariance projections over supported symmetry models?
4. **Covariance estimation in LDA:** how do the classical and weighted-average gipsLDA estimators compare under balanced and imbalanced training data?
5. **Statistical and computational trade-offs:** how do performance, reliability, and fitting/prediction time vary with sample size, dimension, class count, base eigenvalue distribution and symmetry construction?
6. **Distance from optimal classification:** how much of the attainable performance is lost by estimating unknown population parameters from finite training samples?

The five scenario labels describe the **data-generating mechanism**, not the fitted classifier. Every classifier is evaluated in every scenario. The oracle is an evaluation reference, not an additional fitted competitor. No true symmetry, covariance matrix or class mean is supplied to the fitted classifiers.

## 2. Directory structure and execution flow

```text
experiments/
├── README.md                     # This document: scientific and technical contract
├── .Rprofile                     # Activates renv automatically
├── renv.lock                     # Locked R/package versions
├── renv/                         # renv activation and settings; local library ignored
├── R/
│   ├── baselines/
│   │   ├── LDAmod.R              # Modified classical LDA from the thesis
│   │   └── QDAmod.R              # Modified classical QDA from the thesis
│   ├── generate_covariance.R     # QR-based spectral generation
│   ├── generate_scenarios.R      # Population parameters and permutation pools
│   ├── generate_data.R           # Sampling from a fixed DGP
│   ├── oracle.R                  # True Gaussian Bayes rule and difficulty calibration
│   ├── models.R                  # Ten model specifications and fitting interface
│   ├── metrics.R                 # Accuracy, multiclass AUC, log-loss
│   ├── evaluate.R                # Paired fitting/prediction and diagnostics
│   ├── simulation.R              # One replication, including oracle evaluation
│   ├── design.R                  # Deterministic design, seed schedule, class counts
│   └── runner.R                  # Checkpointing, manifest validation, parallel workers
├── config/
│   ├── quick.R                   # Small local execution test
│   ├── pilot.R                   # Reduced scientific/integration pilot
│   ├── eden_check.R              # Full-factorial, reduced-repetition cluster test
│   └── arxiv_v1.R                # Main publication configuration
├── scripts/
│   ├── smoke_test.R              # Basic classifier/API smoke tests
│   ├── test_dgp.R                # DGP, oracle and mean-scaling tests
│   ├── test_evaluation.R         # Metrics, integration, reproducibility, failure handling
│   ├── test_design.R             # Design, class counts and deterministic seeds
│   ├── run_simulation.R          # CLI entry point for a synthetic campaign
│   └── aggregate_results.R       # Validate and combine checkpoint rows
├── cluster/
│   ├── EDEN.md                   # Cluster-specific operational guide
│   ├── .env.example              # Local configuration template
│   ├── env.sh                    # Project settings, CPU thread limits
│   ├── runtime.sh                # R runtime/module/Micromamba activation
│   ├── check_env.R               # Verify locked package versions
│   ├── submit.sh                 # Slurm submission wrapper
│   ├── status.sh                 # Read-only progress and scheduler status
│   └── slurm/
│       ├── setup.sbatch          # Restore renv on a compute node
│       └── run.sbatch            # Validate, simulate, aggregate, verify completeness
└── results/
    └── runs/                     # Generated output; ignored by Git
```

All commands in this document are run from `experiments/`, unless explicitly stated otherwise. The implementation uses sourced R files, not a separately installed experiment package.

```text
config/<profile>.R
    └── make_design(config) -> DGP table + block table + task table + seeds
        └── prepare_run() -> immutable run manifest
            └── run_campaign() -> one worker per active DGP
                ├── generate_dgp() -> calibrate_dgp() -> saved population
                └── each unfinished (sample size, regime) block
                    └── each replication: run_replication()
                        ├── shared training and test samples
                        ├── oracle_accuracy()
                        └── evaluate_models() -> ten model rows
                    └── atomic checkpoint write
            └── aggregate_results.R -> results.csv / results.rds
```

## 3. Population model and data generation

Let `p` be the feature dimension and `K = n_classes` the number of classes. The data are generated from

$$
Y \in \{1,\ldots,K\}, \qquad X\mid Y=k \sim \mathcal N_p(\mu_k,\Sigma_k), \qquad \pi_k = 1/K.
$$

### 3.1 Covariance generation

`generate_covariance(p, lambda_dist)` draws `p` positive base eigenvalues, sorts them in descending order, draws a square standard-normal matrix and computes its QR decomposition. The orthogonal factor is sign-corrected using the diagonal of the triangular factor. The base covariance is

$$
\Sigma_{\mathrm{base}} = Q\operatorname{diag}(\lambda_1,\ldots,\lambda_p)Q^\top.
$$

The supported eigenvalue draws are:

| `lambda_dist` | R generator | Parameters |
|---|---|---|
| `exp` | `rexp(p)` | Rate 1 |
| `lnorm` | `rlnorm(p)` | Log-mean 0, log-SD 1 |
| `chisq` | `rchisq(p, df = p + 2)` | Degrees of freedom `p + 2` |

Numerical symmetry is enforced by averaging a matrix with its transpose. For structured scenarios, the base covariance is subsequently projected with `gips::project_matrix()` onto the space invariant under the specified cyclic permutation group. **The sampled eigenvalues are those of the unprojected base covariance; the final projected matrix need not retain the same eigenvalues.** The distributions also differ in absolute scale; they are not condition-number-only interventions.

### 3.2 Five data-generating scenarios

| Scenario | Population covariance | Imposed permutation symmetry |
|---|---|---|
| `gipslda` | One common covariance | Common nontrivial cyclic group |
| `gipsmultqda` | Separately generated class covariances | Same group for all classes |
| `gipsqda` | Separately generated class covariances | Class-specific groups from a fixed pool |
| `lda` | One common covariance | No imposed nontrivial symmetry |
| `qda` | Separately generated class covariances | No imposed nontrivial symmetry |

For shared covariance scenarios, the population object stores a copy for each class. The classical scenarios use the identity permutation `"()"` internally and the design label `permutation_type = "none"`. They are not duplicated over irrelevant permutation-factor levels.

The three named permutation types originate in the thesis:

| Type | `p = 5` | `p = 10` |
|---|---|---|
| `sparse_trans` | `(1,2)` | `(1,2)(5,6)(8,9)` |
| `dense_trans` | `(1,2)(3,4)` | `(1,2)(3,4)(5,6)(7,8)(9,10)` |
| `full_cycle` | `(1,2,3,4,5)` | `(1,2,3,4,5,6,7,8,9,10)` |

`get_permutations()` contains ten candidate permutations per dimension. It swaps the selected named permutation into the first position and takes exactly the first `K` elements. For `gipslda` and `gipsmultqda`, the first permutation is used for every class; for `gipsqda`, one permutation is assigned per class.

**Interpretation caveat:** in `gipsqda`, `permutation_type` changes the ordering of the pool, not necessarily its composition. For `K = 5` or `10`, the three named levels use the same set of permutations, up to ordering. For `K = 2`, sparse and dense also use the same set. These are independently seeded DGPs, not identical numerical duplicates, but the labels should not be interpreted as three distinct global symmetry strengths for class-specific QDA. Retain the grid for continuity with the thesis; account for this limitation in analysis.

### 3.3 Class means and sampling

`generate_means()` draws a `p x K` matrix from independent Uniform(0,1) variables, rejecting draws if any pair of class means is at most 0.05 apart in Euclidean distance. The means and covariances form a fixed DGP, with an explicit seed and equal class priors.

`sample_dgp()` generates observations separately for each class using independent standard-normal draws and a Cholesky factor of its covariance, then adds the corresponding mean. It accepts either one common per-class count or a vector of `K` counts. The returned data frame contains `X1, ..., Xp` and a factor response `Y` with levels `1, ..., K`.

The covariance convention is the ordinary multivariate-normal one: if `R = chol(Sigma)`, then `R^T R = Sigma`; row vectors of independent standard normals multiplied by `R` have covariance `Sigma`.

## 4. Oracle classifier and difficulty calibration

### 4.1 Oracle

`oracle_predict()` uses the true DGP parameters, rather than an estimated LDA/QDA classifier. Its class score is

$$
\delta_k(x) = -\tfrac12\left[\log|\Sigma_k| + (x-\mu_k)^\top\Sigma_k^{-1}(x-\mu_k)\right] + \log\pi_k.
$$

The common Gaussian normalization term is omitted. Cholesky decomposition is used for both the log determinant and Mahalanobis distance; no explicit matrix inverse is required. Classification uses the largest score (first class in an exact tie). Oracle accuracy on a finite sample is an estimate of population Bayes accuracy, not the exact population quantity.

### 4.2 Mean scaling instead of covariance scaling

The original thesis controlled class separability by multiplying the covariance matrices by a common scalar. The current pipeline calibrates a common factor `alpha` on the **means**, leaving every generated (and, where appropriate, projected) covariance unchanged:

$$
\mu_k^{\mathrm{cal}}=\alpha\mu_k,\qquad \Sigma_k^{\mathrm{cal}}=\Sigma_k.
$$

For compatibility with the earlier search parametrization, the code still searches over `psi > 0`, with `alpha = 1 / sqrt(psi)`. These two population problems are related by an invertible common rescaling of the observations:

$$
X\sim\mathcal N_p(\mu_k,\psi\Sigma_k)
\implies X/\sqrt\psi\sim\mathcal N_p(\mu_k/\sqrt\psi,\Sigma_k).
$$

The distributions are not identical, but the population Bayes classification problem is equivalent, since the transformation is bijective and common to all classes. Fitted classifiers need not be invariant to this transformation. In particular, the modified QDA implementations have scale-dependent covariance regularization, so changing covariance magnitude merely to calibrate difficulty would introduce an additional interaction with their estimation procedures.

Mean scaling preserves the **post-projection covariance scale and spectrum** during calibration. It does not remove all scale effects of the original eigenvalue distributions or guarantee equal fitted-model accuracy. It also does not remove the need for covariance regularization.

### 4.3 Calibration algorithm

`calibrate_dgp()`:

1. Draws one independent balanced calibration sample (`n_calibration_per_class` per class).
2. Recovers the class-centered residuals and holds both them and the originally drawn means fixed during the search.
3. Evaluates candidate values of `psi = 2^j`, `j = -12, ..., 12`, through the corresponding scaled means; reconstructs candidate samples as `alpha * Mu + residuals`.
4. Chooses the candidate with the smallest absolute difference between empirical oracle accuracy and `target_accuracy`. If necessary and a target crossing is found, refines the closest crossing by bisection (up to 25 calibration iterations by default).
5. Returns the scaled DGP with calibration metadata. `status = "ok"` means the empirical calibration accuracy is within the specified absolute tolerance; otherwise `status = "target_not_reached"`.

The main target is 0.85, with an absolute tolerance of 0.01 and 2,000 calibration observations per class. This target is an absolute accuracy, not a chance-adjusted target. In particular, equal accuracy across different class counts does not imply equal chance-adjusted difficulty. Calibration data are not used for fitting or for final evaluation. The oracle is evaluated again on the independent test sample of each replication.

### 4.4 Unattained targets and empirical validation

For heteroscedastic scenarios, classes can be distinguishable from covariance differences alone, even as `alpha` tends to zero. Consequently, reducing mean separation cannot always reduce Bayes accuracy to the desired target. A finite search on a finite calibration sample may also miss a reachable target; `target_not_reached` is not a mathematical proof of impossibility.

Keep these DGPs and report their achieved calibration/test oracle accuracies. Do not silently discard or regenerate them: this would condition the study on the generated covariance structures. A sensitivity analysis restricted to successful calibration is planned. Model failures and calibration failures are distinct.

The paired local pilot comparing covariance and mean scaling (20 DGPs, 2,400 model evaluations each) found a maximum absolute difference of zero in test oracle accuracy, identical LDA metrics up to numerical precision and scale-sensitive QDA results. Both had 16 successful calibrations and four unattained targets. Mean scaling was retained for its methodological rationale, not because of favorable benchmark rankings. This is a pilot diagnostic, not a final inference about scale robustness. The broader Eden test with an independent test-only seed obtained 188/198 successful calibrations.

## 5. Classifiers and optimizer budget

`get_model_specs()` in `R/models.R` is the authoritative roster. The two modified classical baselines are taken from the engineering-thesis implementation, rather than adding new MASS or regularized-DA competitors.

| Output label | Fitting function | `MAP` | `weighted_avg` |
|---|---|---|---|
| `LDAmod` | `ldamod()` | — | — |
| `QDAmod` | `qdamod()` | — | — |
| `gipsLDA_MAP` | `gipsDA::gipslda()` | TRUE | FALSE |
| `gipsLDA_BMA` | `gipsDA::gipslda()` | FALSE | FALSE |
| `gipsLDA_WA_MAP` | `gipsDA::gipslda()` | TRUE | TRUE |
| `gipsLDA_WA_BMA` | `gipsDA::gipslda()` | FALSE | TRUE |
| `gipsQDA_MAP` | `gipsDA::gipsqda()` | TRUE | — |
| `gipsQDA_BMA` | `gipsDA::gipsqda()` | FALSE | — |
| `gipsMultQDA_MAP` | `gipsDA::gipsmultqda()` | TRUE | — |
| `gipsMultQDA_BMA` | `gipsDA::gipsmultqda()` | FALSE | — |

`fit_model()` passes `Y ~ .`, the common training frame, and the known equal class priors to each classifier. It selects the appropriate package function and additional arguments. The known priors are controlled experimental inputs; the fitted classifier does not know the population covariance/mean parameters or the true group.

`MAP = TRUE` selects the maximum-a-posteriori symmetry model. `MAP = FALSE`, denoted `BMA` for convenience in output labels, uses the package's posterior-weighted covariance-projection estimator. Do not describe this as exact full Bayesian averaging of the predictive distributions. Its available symmetry models/weights depend on the package implementation and search. `store_probabilities = TRUE` is passed to all gipsDA variants; progress bars are disabled.

The classical and weighted-average gipsLDA covariance estimators coincide algebraically in the balanced design, apart from numerical effects. Both are retained deliberately; imbalance makes their comparison scientifically meaningful. The existing scale-dependent regularization and other implementation details are not modified by the simulation code.

| Dimension | Symmetry optimizer |
|---|---|
| `p = 5` | `BF` (brute force) |
| `p = 10` | `MH` (Metropolis–Hastings), `max_iter = 1000` |

`max_iter` in the configuration is the **MH** budget, not the calibration iteration limit. This dimension-dependent optimizer policy follows the thesis. Dimension and optimization algorithm are therefore confounded; do not interpret a change from `p=5` to `p=10` as an isolated dimension effect. Timings for the MAP variants include the cost of storing probabilities. No convergence or budget-sensitivity study is implemented in this campaign.

## 6. Experimental design and random-number protocol

### 6.1 Main publication configuration

The deadline-oriented arXiv v1 grid below restores the original campaign size (rather than the optional expanded 20-DGP/10-size grid). **Apply these values to `config/arxiv_v1.R` before launching the publication run.** The checked-out R configuration, not this README, is the executable source of truth.

| Parameter | Value |
|---|---|
| `scenarios` | `gipslda`, `gipsmultqda`, `gipsqda`, `lda`, `qda` |
| `p` | 5, 10 |
| `n_classes` | 2, 5, 10 |
| `lambda_dist` | `exp`, `lnorm`, `chisq` |
| `permutation_type` | `sparse_trans`, `dense_trans`, `full_cycle` (structured scenarios only) |
| `n_dgp` | 10 independently generated DGPs per base configuration |
| `n_reps` | 3 replications per DGP, size and regime |
| `n_per_class` | 3, 5, 8, 12, 18, 25, 35, 50 |
| `regimes` | `balanced`, `imbalanced` |
| `n_test_per_class` | 500 |
| `target_accuracy` | 0.85 |
| `n_calibration_per_class` | 2000 |
| `calibration_tolerance` | 0.01 |
| `max_iter` | 1000 |
| `master_seed` | 2137 |

The counts are derived as follows:

- Base configurations: `2 * 3 * 3 * (3 * 3 + 2) = 198` (three structured scenarios each have three permutation levels; two classical scenarios have one).
- DGPs: `198 * 10 = 1,980`.
- Blocks: `1,980 * 8 * 2 = 31,680`.
- Tasks: `31,680 * 3 = 95,040`.
- Model result rows: `95,040 * 10 = 950,400`.

A DGP is a population realization (fixed means, covariance matrices, priors, and calibration). A **block** is one DGP at one training-size/regime combination, containing all inner replications. A **task** is one inner replication within a block, with ten model evaluations. Do not use the words DGP, task and model fit interchangeably. A configuration/size/regime has 30 tasks but only ten independent population realizations.

### 6.2 Balanced and imbalanced training samples

For a nominal per-class size `n` and `K` classes, both regimes have exactly `K*n` training observations:

- Balanced: `n_k = n` for every class.
- Imbalanced: reserve two observations per class; randomly assign ranks `1, ..., K` to classes; allocate the remaining `K*(n-2)` observations proportionally to those ranks using floors and largest remainders. If rounding leaves all class counts equal and `n > 2`, move one observation from the lowest-weight class to the highest-weight class. At `K=2, n=3`, this produces `(2,4)` up to ordering rather than `(3,3)`.

The minimum of two observations per class supports sample covariance estimation even when the covariance is singular. The imbalance ratio is not fixed across sample sizes because of the minimum-count constraint. For `n=2` nontrivial imbalance is impossible at fixed total size; the publication grid starts at 3. Use `train_class_counts` for actual counts, not `n_per_class_mean` as a class-specific count.

The test set is **always balanced**, with 500 observations per class (total `500*K`). The true population and fitted prior are always uniform. The imbalanced experiment therefore studies unequal training information across classes, not a changed population prior or prior-shift correction. This deliberately isolates covariance estimation effects from estimating class prevalence.

For unregularized Gaussian class covariance estimates, rank is at most `min(p, n_k - 1)`. Small training samples therefore directly probe singular/ill-conditioned estimation regimes. The chosen learning-curve grid is per-class, not total sample size, and does not resolve every rank threshold explicitly.

### 6.3 Seed schedule and pairing

`make_design()` builds every row before computation, using `RNGkind("Mersenne-Twister", "Inversion", "Rejection")` and the master seed. It samples distinct seed values without replacement, then assigns them deterministically:

| Seed | Scope | Purpose |
|---|---|---|
| `dgp_seed` | DGP | Population covariance and means |
| `calibration_seed` | DGP | Independent calibration sample |
| `train_seed` | Task | Fresh training sample |
| `test_seed` | DGP and replication | Independent balanced test sample, reused across sizes and regimes |
| `model_seed` | DGP and replication | Randomness in fitting; reset before each model |
| `allocation_seed` | DGP and replication | Stable randomized imbalance weights across sizes |

Every model in a task receives the exact same train and test data and the same initial fitting seed. This supports paired comparisons. Different algorithms may consume different random numbers even after the same seed is set; identical optimization trajectories are not guaranteed. Training sets are freshly generated for each task and are **not nested** across learning-curve sizes. The test data are reused within a DGP/replication across sizes and regimes, so those observations are dependent. The deterministic design is independent of worker scheduling/count, but changing the grid can change the entire seed schedule. Do not assume two differently configured campaigns are paired merely because they share a master seed.

## 7. Evaluation and result semantics

`run_replication()` generates shared samples, computes test oracle accuracy and calls `evaluate_models()`. The latter evaluates the ten specifications, saving one row per model, including failures. `timed_call()` captures warnings and error messages and measures elapsed time. Predictions must have the expected number of valid class labels. Posterior matrices must have finite nonnegative entries, the correct class columns and rows summing to one (within numerical tolerance); columns are aligned to the response factor levels.

| Metric | Definition / interpretation |
|---|---|
| `accuracy` | Fraction of valid test labels predicted correctly; missing on fit/prediction failure |
| `penalized_accuracy` | Accuracy if class prediction succeeds; zero on fit/prediction failure |
| `auc` | Hand–Till multiclass AUC: mean over unordered class pairs of both directed rank-based AUCs; average ranks for ties |
| `logloss` | Negative mean log probability of the true class; probabilities floored at `1e-15` |
| `oracle_accuracy` | Empirical accuracy of the Bayes rule on the identical test sample |
| `oracle_gap` | `oracle_accuracy - accuracy`; smaller is better, and a negative finite-sample gap is possible |
| `fit_time_sec` | Elapsed model fitting time, including recorded warnings and fit overhead |
| `predict_time_sec` | Elapsed prediction time, including class-label validation |

Model success semantics:

| `status` | Meaning | Available performance metrics |
|---|---|---|
| `ok` | Fit, class prediction and probability metrics all succeeded | All |
| `fit_error` | Fitting raised an error | Penalized accuracy = 0; ordinary metrics missing |
| `predict_error` | Prediction raised an error or failed label validation | Penalized accuracy = 0; ordinary metrics missing |
| `metric_error` | Class prediction succeeded, but posterior validation or probability metric failed | Accuracy/penalized accuracy retained; AUC/log-loss missing |

`fit_success`, `predict_success` and `metrics_success` are recorded separately. Distinguish the rate of valid class prediction from the rate of complete metric success. Missing AUC/log-loss values are not replaced with zeros. Warnings are retained even on successful rows. A failed model is not silently removed from the denominator of the study.

No fitted objects, per-observation predictions or posterior matrices are persisted by the current runner. The stored population, task seeds, manifest and code make targeted reruns possible, subject to numerical/environment differences.

## 8. Reproducibility, execution and outputs

### 8.1 Run manifest and checkpoint contract

`prepare_run()` generates the design and writes `manifest.rds` containing a signature of the profile, configuration, full design, MD5 hashes of simulation source files (all R files under `R/`, `config/pilot.R`, the selected profile, the runner entry point and `renv.lock`), R version/platform, gips/gipsDA/MASS versions and BLAS/LAPACK information. The actual resolved config is part of the signature, including values inherited by `eden_check` from `arxiv_v1.R`. The environment is additionally validated against the lockfile on Eden. Git commit identity is printed in the Slurm log; retain that log together with the manifest.

`run_campaign()` processes DGPs in parallel using `parallel::mclapply(..., mc.preschedule = FALSE, mc.set.seed = FALSE)` on Unix-like systems. Each worker generates and calibrates one DGP if needed, then handles its unfinished blocks. A block is committed only after all of its replications have produced the expected number of model rows, including any explicitly recorded errors. Checkpoints and DGP objects use a temporary file followed by rename on the same filesystem. The parent records worker-level failures and stops if any DGP job failed.

The `.running/` lock prevents concurrent campaigns with the same run ID. A terminated job can leave a stale lock; remove it only after confirming that the owner job and its processes have stopped. Resuming the same run ID requires an identical manifest signature. Never change the scientific code, configuration, package environment or R runtime in the checkout used by an active/resumable run. Use a new run ID for intentionally different experiments. Use a separate checkout/worktree for development during a long run. Changing worker count is allowed; do not resume a macOS run on Linux, since the signature includes platform/environment information.

### 8.2 Output layout

```text
results/runs/<run_id>/
├── manifest.rds                  # Exact resolved design and signature
├── dgps.csv                      # DGP identifiers, factor levels and seeds
├── tasks.csv                     # Task/block identifiers, sizes, regimes and seeds
├── sessionInfo.txt               # R/platform and session details
├── dgp/dgp_000001.rds            # Calibrated means, covariances, permutations, priors
├── checkpoints/block_000001.rds # n_reps * 10 rows (including failures)
├── results.csv                   # Consolidated long-format results
└── results.rds                   # Same consolidated data, typed R representation
```

The stable key for the aggregated model-level data within one campaign is `(task_id, model)`. Identifiers are campaign-local, not globally stable. For within-DGP analysis, use `dgp_id` and `replication_id`. `aggregate_results.R` checks expected task IDs, unique task/model keys and row counts; it can aggregate partial campaigns and warns if incomplete. The Slurm wrapper adds a completeness check so an incomplete campaign cannot be reported as a successful completed job. A complete row count is not evidence that every model fit succeeded: inspect `status` separately.

### 8.3 Result columns

| Group | Column names |
|---|---|
| Experimental factors | `scenario`, `p`, `n_classes`, `lambda_dist`, `permutation_type`, `regime` |
| Identifiers | `dgp_id`, `dgp_rep`, `block_id`, `task_id`, `replication_id` |
| Sample sizes | `n_train`, `n_test`, `n_per_class_mean`, `train_class_counts`, `test_class_counts` |
| Reproducibility | `dgp_seed`, `calibration_seed`, `train_seed`, `test_seed`, `model_seed`, `allocation_seed` |
| Calibration | `psi`, `alpha`, `calibration_method`, `calibration_target`, `calibration_accuracy`, `calibration_status` |
| Model specification | `model`, `family`, `MAP`, `weighted_avg`, `optimizer`, `max_iter` |
| Performance | `accuracy`, `penalized_accuracy`, `auc`, `logloss`, `oracle_accuracy`, `oracle_gap` |
| Runtime and diagnostics | `fit_time_sec`, `predict_time_sec`, `fit_success`, `predict_success`, `metrics_success`, `status`, `error_message`, `warnings` |

`psi` is the equivalent search parameter, **not an applied covariance multiplier** in current runs; `alpha` is applied to means. The configuration records requested values while the result table contains realized class counts and calibration outcomes. `MAP`, `weighted_avg`, `optimizer` and `max_iter` may be missing when irrelevant for the model. In particular `max_iter` is recorded for MH variants only.

## 9. How to run locally

Use R **4.6.1** with the committed lockfile (`renv` 1.3.1, `gips` 1.3.1, `gipsDA` 1.0.0, `MASS` 7.3-66 and the other locked packages). `renv` restores R packages, not the R interpreter or native toolchain. R package versions such as `7.3-66` and `7.3.66` are semantically identical; the cluster validator normalizes version notation.

```bash
cd experiments
Rscript -e 'renv::restore(prompt = FALSE); renv::status()'
Rscript scripts/smoke_test.R
Rscript scripts/test_dgp.R
Rscript scripts/test_evaluation.R
Rscript scripts/test_design.R
```

Do not use `Rscript --vanilla` for ordinary simulation commands because the project `.Rprofile` activates `renv`. Do not snapshot automatically on another machine; the lockfile defines the scientific environment.

| Profile | DGPs | Blocks | Tasks | Model rows |
|---|---:|---:|---:|---:|
| `quick` | 5 | 10 | 10 | 100 |
| `pilot` | 20 | 120 | 240 | 2,400 |
| `eden_check` | 198 | 792 | 792 | 7,920 |
| `arxiv_v1` (deadline-oriented configuration) | 1,980 | 31,680 | 95,040 | 950,400 |

`quick` and `pilot` use reduced factor levels and settings. `eden_check` inherits the main configuration, replaces `n_dgp` and `n_reps` with one, uses sizes 3 and 50 and a separate test-only master seed `20261205`. It covers every base configuration without claiming that the main campaign was executed. It is an engineering validation, not a sample to pool with the main results.

```bash
Rscript scripts/run_simulation.R quick 1 quick-local
Rscript scripts/aggregate_results.R quick-local

# Restrict numerical library threads to avoid nested parallelism.
VECLIB_MAXIMUM_THREADS=1 OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 \
  Rscript scripts/run_simulation.R pilot 4 pilot-local
Rscript scripts/aggregate_results.R pilot-local
```

Use a new run ID if a previous run with that name was generated using another configuration. On Windows the current fork-based runner supports only one worker. On a shared cluster never run substantial simulations on the login node.

Inspect the intended main design without executing any fits:

```bash
Rscript -e 'source("config/arxiv_v1.R"); source("R/design.R"); d <- make_design(config); cat("DGPs:", nrow(d$dgps), "\nBlocks:", nrow(d$blocks), "\nTasks:", nrow(d$tasks), "\nFits:", 10*nrow(d$tasks), "\n")'
```

## 10. Run on Eden (CPU-only)

See [cluster/EDEN.md](cluster/EDEN.md) for SSH, Slurm accounts, storage, and configuration details. The current pipeline runs on **one compute node**, with multiple R processes. GPUs, CUDA and MPI are unnecessary. Request resources within the authorized account/partition limits; available CPUs reported by `sfree` do not guarantee immediate allocation.

### 10.1 Environment setup (once per compatible checkout/environment)

Use an authorized Slurm account and a private Micromamba environment when the system module does not provide R 4.6.1. The validated Eden setup uses R 4.6.1 from conda-forge, C/C++/Fortran compilers, `make`, `pkg-config`, GMP, `libuv`, and CMake. `fs` 2.1.0 requires libuv; building its bundled library also requires CMake. These native dependencies do not belong in `renv.lock`.

```bash
# On Eden, from experiments/ (do not overwrite an existing .env).
cp -n cluster/.env.example cluster/.env
chmod 600 cluster/.env
nano cluster/.env
```

Set `SBATCH_ACCOUNT` to your authorized account, `EDEN_PARTITION=student` if appropriate, `EDEN_NODE` to an optional single node (or empty), and for a private Micromamba installation:

```bash
R_MODULE=""
EDEN_R_BIN="$HOME/.local/envs/gipsda-r-4.6.1/bin"
```

`R_MODULE` is a module name, never a path. See `cluster/runtime.sh` for automatic activation and R version validation. Do not commit `.env` or private paths. For a fresh installation of the native runtime, use an appropriate compute allocation and follow the Micromamba setup in the cluster guide, installing the missing `libuv` and CMake dependencies as needed.

```bash
bash cluster/submit.sh 02:00:00 setup 4 16G
```

A successful setup restores and checks all locked R packages and writes `cluster/.runtime-ready` with the lockfile checksum. The simulation wrapper verifies that stamp and the locked versions; it does not install dependencies during a run. Do not mutate the runtime while a campaign is active.

### 10.2 Validation run

```bash
bash cluster/submit.sh 02:00:00 eden_check 8 16G eden-check-v1
watch -n 15 bash cluster/status.sh eden-check-v1
```

The cluster test runs the four test scripts and a reduced full-factorial simulation before aggregation and completeness verification. Use a new ID if repeating after a configuration change. To check a specific job, substitute the actual numeric Slurm ID:

```bash
sacct -j JOBID --format=JobID,State,Elapsed,AllocCPUS,ReqMem,MaxRSS,TotalCPU,ExitCode
```

### 10.3 Main publication campaign

After confirming the intended config and ensuring sufficient file quota:

```bash
sfree
lfs quota -hp $(id -u) /mnt/evafs
DRY_RUN=1 bash cluster/submit.sh 24:00:00 arxiv_v1 32 64G arxiv-v1-eden
bash cluster/submit.sh 24:00:00 arxiv_v1 32 64G arxiv-v1-eden
watch -n 30 bash cluster/status.sh arxiv-v1-eden
```

`submit.sh` takes `TIME PROFILE CPUS MEM [RUN_ID]`. It requests one node and one Slurm task, with `CPUS` allocated to R workers. The BLAS/OpenMP thread count is constrained to one per process. The batch job remains active if the SSH session is disconnected. The 24-hour limit is a scheduler ceiling, not a promised runtime; a dry run does not reserve resources. Set a shorter time limit if appropriate for the applicable account/partition rules.

```bash
squeue --me
ls -lt cluster/logs | head
# Use the actual submitted job ID to avoid confusing different runs.
tail -f cluster/logs/*JOBID*.log
```

Progress is completed blocks divided by planned blocks, **not a linear time estimator**: DGP calibration and fits vary substantially with dimension and class count. Slow DGPs may cluster at the end of the run. The job also needs time to combine and write all results.

If a job times out or is cancelled, confirm termination via `squeue`/`sacct` and inspect `results/runs/<run_id>/.running/owner.txt` if a lock remains. Only once no previous job/process is running, remove the stale lock:

```bash
rm -f results/runs/arxiv-v1-eden/.running/owner.txt
rmdir results/runs/arxiv-v1-eden/.running
```

Resubmit the same command with the same run ID and unchanged code/config/environment. Completed blocks will be skipped; an interrupted block may be recomputed. Never launch two jobs with the same run ID. Use `scancel JOBID` only when intentionally stopping a job.

### 10.4 Observed Eden validation benchmark

On 2026-12-06, job 2055133 (`eden-check-v1`) completed successfully with eight allocated CPUs and 16 GiB requested RAM:

| Quantity | Observed value |
|---|---:|
| Simulation wall time | 1,095.86 s |
| Full job elapsed time | 18 min 44 s |
| Total CPU time | 2 h 15 min 59 s |
| CPU utilization relative to allocation | Approximately 90.7% |
| Slurm-reported batch MaxRSS | 3,485 MiB (not necessarily total simultaneous worker peak) |
| Model rows with status `ok` | 7,920 / 7,920 |
| Successful oracle calibrations | 188 / 198 |
| Output directory | 8.1 MiB |

A crude linear fit-count extrapolation to the 950,400-row campaign gives about 9.1 hours at 32 CPU with ideal relative scaling, or about 12.2 hours at 75% of that scaling efficiency. Actual cost depends on hardware, scheduling, DGP calibration, sample sizes, I/O, aggregation, and parallel scaling. No measured 32-CPU benchmark is available at the time of writing. Prefer the smaller campaign under a tight delivery deadline; 20 DGPs and ten training sizes would require 2,376,000 model fits and roughly 22.8 hours at ideal relative scaling. The reduced grid is selected for time budget, not pilot performance.

The smaller campaign creates approximately 33,660 DGP/checkpoint files plus metadata. Verify remaining file-count quota in addition to disk quota, particularly when sharing the home directory with other ML environments. The CSV size extrapolates to roughly 450–500 MiB; exact size depends on diagnostic text. Full aggregation has not been stress-tested at this scale. The 64 GiB request provides headroom rather than reflecting a measured full-run requirement.

### 10.5 Collect and archive

On completion check `sacct`, the final log, `results.rds`, expected row count and status table. From the local `experiments/` directory, for example:

```bash
mkdir -p results/runs/arxiv-v1-eden
rsync -av --progress \
  eden:~/projects/gipsDA_paper/experiments/results/runs/arxiv-v1-eden/ \
  results/runs/arxiv-v1-eden/
```

For rapid analysis, copy the consolidated RDS/CSV, manifest, design CSVs, session information and relevant Slurm log first. Archive the DGPs and checkpoints as well for reproducibility/recovery; consider bundling the many small files into a tar archive on a compute allocation if transferring them individually is too slow. The cluster is not a backup. Keep important outputs elsewhere; do not commit massive generated output to Git.

## 11. What is different from the engineering thesis?

The goal is continuity with the original study while fixing methodological limitations and making the evaluation more auditable, not rewriting the gipsDA algorithms or retrospectively optimizing the benchmark to favor them.

The comparison below refers to the engineering-thesis repository at [commit `1c896c5`](https://github.com/AntoniKingston/gipsDAInzynierka/tree/1c896c5aec0837a43a1b10370cf53aad27f4c3cd), particularly the QR synthetic campaign, its utilities and covariance generator. It describes the inspected implementation rather than assuming that every thesis experiment used identical code.

| Aspect | Engineering thesis (inspected QR campaign) | Current arXiv v1 pipeline and motivation |
|---|---|---|
| Scientific scope | Five covariance scenarios; QR-based covariances; `p=5,10`, `K=2,5,10`, three eigenvalue families and permutation types | Retained for continuity. Explicit modular DGP objects and scenario labels separate population assumptions from fitted methods. |
| Base covariance | Random eigenvalues and sign-corrected QR factor | Retained; explicit symmetrization and separate generation/projection modules. |
| Covariance projection | `mapply(project_matrix, base_cov_matrices, perms)`; in class-specific QDA the untrimmed permutation pool can cause R argument recycling | Exactly `K` permutations for `K` classes; one covariance per class. Explicit shared-covariance representation. |
| Mean generation | Uniform class means redrawn during the calibration loop | A single random draw satisfying a minimum separation criterion, held fixed during calibration except for common mean scaling. |
| Calibration reference | Fits MASS LDA/QDA on simulated training data, checks training/test accuracy against chance-adjusted thresholds | True Bayes classifier using population parameters. Independent balanced calibration sample and a fixed absolute oracle target 0.85. Avoids using any fitted competitor to define problem difficulty. |
| Calibration scale | Decreases covariance multiplier iteratively | Holds covariances unchanged after generation/projection; scales means. This separates calibration from the absolute covariance magnitude relevant to fixed regularization. |
| Calibration diagnostics | Returns the last/accepted matrices and means | Stores target, achieved accuracy, `alpha`, equivalent `psi`, seed and status; retains target failures. Re-evaluates oracle on independent test data. |
| Pairing across classifiers | `accuracy_experiment()` generates new train/test samples inside each model-specific evaluation | All ten methods share exact train/test samples within a task. Allows paired comparisons and reduces avoidable between-model sampling noise. |
| MAP comparison | `MAP` is a job-level factor; separate jobs generate their own scenario populations and samples | MAP and posterior-weighted covariance variants evaluated within the same task and DGP with identical data and initial fitting seed. |
| Classical baselines | Modified `ldamod`, `qdamod`, repeated in both MAP job types | Same modified baselines; one evaluation per task. No additional MASS::lda/qda competitors. |
| Monte Carlo hierarchy | One population per scenario within a parameter/MAP job, many sample redraws at each size | Multiple independently generated populations per configuration, with inner sample replications. Enables population-level uncertainty and avoids treating redraws from one covariance as independent populations. |
| Permutation factor | Full job grid includes permutation types even for classical DGPs | Removes the irrelevant permutation factor from `lda` and `qda`; retains the class-specific QDA interpretation caveat. |
| Learning-curve design | Log-spaced nominal total training sizes from 16 to `K*50`, floored to equal per-class counts; 30 redraws per ordinary point and 100 at selected points | Explicit common per-class size grid; three inner redraws per independently generated population. Same evaluation procedure at every size. |
| Class imbalance | Balanced synthetic class sampling | Balanced and imbalanced training at equal total size, a minimum of two observations per class, common equal population/test priors. Explicitly investigates weighted-average gipsLDA. |
| Priors | Model calls in the inspected synthetic utility omit explicit priors | Known uniform priors passed to all synthetic models; isolates unequal training class counts from prior estimation. |
| Test sample | Nominal 1,000 observations total, divided among classes by flooring | 500 test observations per class, balanced; common within a task and reused across size/regime for the same DGP/replication. |
| Metrics | Accuracy and pROC multiclass AUC; no oracle gap or log-loss in the inspected utility | Accuracy, rank-based Hand–Till AUC, log-loss, empirical oracle accuracy/gap, fit and prediction time. Explicit posterior validation. |
| Failure policy | Fit/prediction failures returned zero accuracy and zero AUC in the inspected synthetic utility | Distinguishes unavailable metrics from zero performance; preserves zero-penalized accuracy for robustness reporting, logs errors/warnings and success flags. No zero imputation for AUC/log-loss. |
| Statistical tests | Thesis text describes signed-rank testing; `wilcoxon_test()` calls `wilcox.test(..., alternative="less", exact=FALSE)` without `paired=TRUE`, and synthetic samples were not paired | Design supports paired comparisons. Planned inference uses within-task differences summarized at independent DGP level. Formal inferential scripts are not implemented yet; do not claim that a paired test has already been run. |
| Runtime | Parallel jobs and plotting/summary objects produced together | Explicit fit/prediction timing, modular aggregation, separate analysis, checkpointed DGP/block execution and CPU-only Slurm support. |
| Reproducibility | Master seed and saved plot/population/test objects | Explicit seed schedule, locked versions, manifest with code/environment fingerprints, saved DGPs and model-level records; deterministic job scheduling semantics. |
| Real data | Several datasets; Breast Cancer script already used 30 predictors after dropping ID, without RF selection | Only Breast Cancer Wisconsin Diagnostic planned for v1, no RF feature selection. Other real datasets and expanded competitors are deferred. The new real-data script is not implemented yet. |

### 11.1 Why the hierarchy matters

The new pairing and independent DGPs are the most consequential changes. They address two distinct problems: comparisons no longer confound the method with different sampled data, and variation between population covariance structures can be quantified separately from variation in training samples conditional on a population. Reusing the same test data across training sizes provides a common test reference but creates dependence that must be respected in analysis.

The revised study is not a literal numerical replication of the thesis. In addition to code fixes, it changes the calibration target, test size, sample-size grid, priors, hierarchy and failure handling. Differences between old and new reported scores cannot be attributed to one change without a controlled ablation. The covariance-versus-mean-scaling pilot is one such controlled diagnostic.

## 12. Planned statistical analysis and manuscript deliverables

**This section is an analysis plan, not implemented inference.** `aggregate_results.R` currently validates and summarizes raw model rows; it does not run publication hypothesis tests or generate final figures.

Recommended analysis workflow:

1. Verify complete task/model coverage, count calibration statuses, report fit/prediction/full-metric success rates, and inspect warnings and errors by scenario, dimension, class count and size.
2. Plot learning curves of accuracy, oracle gap, AUC and log-loss. Compare fit/prediction time and success rates. State how factor levels and DGPs are weighted when pooling; do not accidentally overweight a scenario because it has more permutation-factor levels.
3. Compute paired contrasts by joining model results on `task_id` within a campaign. For conditional performance comparisons, use common-success pairs and report their denominator. Penalized accuracy gives a complementary all-attempt estimand.
4. For fixed configuration, size and regime, average paired inner-replication differences **within DGP** first; use the resulting independent DGP-level differences for paired inference/intervals. A paired Wilcoxon signed-rank test (`paired = TRUE` on aligned DGP-level model summaries), or an appropriate DGP-level/hierarchical bootstrap, can be used if the assumptions and estimand are appropriate. Do not treat 30 inner tasks, ten models, or repeated test cases as independent DGPs. With ten DGPs per configuration, emphasize uncertainty/effect sizes rather than relying on significance alone.
5. Prespecify primary contrasts and a multiplicity policy before testing large families of comparisons. Prioritize symmetry vs baseline, shared vs class-specific symmetry, MAP vs averaging, and WA vs classical gipsLDA under imbalance. Distinguish descriptive exploratory plots from confirmatory analysis.
6. Retain unattained calibration cases in the main analysis, report achieved oracle accuracy, and repeat relevant comparisons as a sensitivity analysis on successfully calibrated DGPs. Do not silently filter inconvenient results.
7. Complete the real-data experiment separately. The planned Breast Cancer Wisconsin Diagnostic study should use shared stratified splits, remove the identifier, avoid random-forest feature selection, document any preprocessing fitted only on training data, and specify prior handling and training-size protocol. These design details are not yet finalized. Repeated splits of a single observed dataset are not independent population replicates; interpret their uncertainty accordingly.

## 13. Known limitations and development rules

- The design currently supports `p` in `{5,10}` and `K` from 2 to 10 because the permutation pools are fixed. Extending dimensions requires more than editing the config.
- Only Gaussian synthetic data with exactly imposed symmetries (where applicable) are covered. Robustness to non-Gaussian observations, approximate symmetry, higher dimensions and alternative competing DA packages is not established.
- The 0.85 oracle target is not always reachable. Bayes accuracy is estimated from finite independent samples, and the calibration grid is finite.
- gipsQDA permutation labels are not a clean global symmetry-strength factor; base eigenvalue laws also change absolute scale. Do not overinterpret their main effects.
- The released gipsDA implementation and thesis baselines are intentionally used as-is, including scale-sensitive covariance regularization. The experiment is not a package bug-fix branch.
- The weighted-average and classical LDA estimators coincide for balanced class counts; do not claim independent evidence from duplicated balanced predictions. Under imbalanced counts they can differ.
- Timings depend on the runtime, BLAS, optimizer, CPU allocation and storage. Do not combine laptop and Eden wall-clock measurements as if they were measured on one machine.
- Manifest checks improve reproducibility but do not guarantee bitwise equality across operating systems, hardware and native libraries. The cluster test demonstrates functional correctness, not a formal numerical equivalence proof.
- The full-scale aggregation, storage and runtime estimates remain unvalidated until the main campaign is completed. Check quota and preserve the original run manifest.
- No final analysis/plotting or real-data implementation currently exists in this directory. When extending it, keep changes outside the source-fingerprinted simulation files during an active run, or work in a separate checkout. Document new methods, output schemas and tests before using them in the paper.

## 14. Quick context for collaborators and LLM-assisted development

When modifying or analyzing this project, start with `config/arxiv_v1.R`, `R/design.R`, `R/models.R`, `R/oracle.R`, `R/simulation.R`, `R/evaluate.R`, `R/runner.R`, and the CLI entry points. Treat this README as a map; the source and saved manifest define the exact behavior of a particular run.

Invariants that must not be broken accidentally:

- Exactly ten model result rows per task (even when some classifiers fail).
- Models receive identical train/test samples per task, with explicit uniform synthetic priors.
- Different DGPs are independent population draws; inner replications are nested within each DGP.
- Mean scaling does not modify covariance matrices; `psi` is only an equivalent calibration search coordinate.
- Balanced and imbalanced training have equal total counts; the test set is balanced in both.
- Do not silently remove failed DGPs or failed model rows; respect missing metrics and report denominators.
- Use seed schedules, not worker order, to control randomness; do not change a running campaign's scientific config or code.
- Keep descriptive validation separate from scientific inference; do not present pilots as final results.
- Do not add new baselines, change package versions, replace regularization or tune design choices using final results without documenting and agreeing on a new experimental protocol.

Useful code locations in the original thesis:

- [Main synthetic QR campaign](https://github.com/AntoniKingston/gipsDAInzynierka/blob/1c896c5aec0837a43a1b10370cf53aad27f4c3cd/manual_tests/models/compare_all_models_synthetic_qr.R)
- [Evaluation utilities and historical tests](https://github.com/AntoniKingston/gipsDAInzynierka/blob/1c896c5aec0837a43a1b10370cf53aad27f4c3cd/manual_tests/models/utils.R)
- [Historical scenario generation and calibration](https://github.com/AntoniKingston/gipsDAInzynierka/blob/1c896c5aec0837a43a1b10370cf53aad27f4c3cd/data/generate/generate_cov_mat_means_scenario_given.R)
- [Historical covariance generator](https://github.com/AntoniKingston/gipsDAInzynierka/blob/1c896c5aec0837a43a1b10370cf53aad27f4c3cd/data/generate/cov_mat_gen_met.R)
- [Thesis manuscript](https://github.com/AntoniKingston/gipsDAInzynierka/blob/1c896c5aec0837a43a1b10370cf53aad27f4c3cd/thesis/thesis/thesis-en.tex)
- [Historical Breast Cancer experiment](https://github.com/AntoniKingston/gipsDAInzynierka/blob/1c896c5aec0837a43a1b10370cf53aad27f4c3cd/manual_tests/models/test_models_breast.R)
- [gipsDA package source](https://github.com/AntoniKingston/gipsDA)
- [arXiv v1 experiments branch](https://github.com/fantasy2fry/gipsDA_paper/tree/experiments/arxiv-v1/experiments)

