# gipsDA — empirical results and handover for arXiv v1

**Status: completed computational campaigns; exploratory statistical interpretation (6 December 2026).** This report accompanies `README.md`, `BREAST.md` and `ANALYSIS.md`. It is a collaborator-facing summary, not a finalized or peer-reviewed manuscript. Numerical results below were extracted from the supplied `gipsDA_analysis_results.tar.gz`. The two raw RDS inputs and their manifests were not part of that archive, so this is a review of the exported analysis, not an independent rerun of fitting or inference. All results refer to the current fixed experimental protocol.

## 1. Executive summary

- All **1,903,200 model evaluations** completed successfully: 1,900,800 synthetic and 2,400 WDBC. Completion is an engineering result; it is not evidence of universal superiority.
- Covariance-projection averaging (labeled BMA) is the strongest recurring empirical finding, particularly for QDA. With equal weight per scenario, gipsQDA_BMA improves accuracy over QDAmod by 6.68 percentage points and gipsMultQDA_BMA by 7.10 points. Mean log-loss decreases by approximately 75% and 77%, respectively.
- Structural LDA provides smaller gains, concentrated at small training sizes. At large training sizes the unstructured baseline may match or slightly exceed it.
- BMA improves on MAP in all 3,168 accuracy cell means for gipsQDA and in 3,162/3,168 for gipsMultQDA. These are counts of positive *cell means*, not independent hypothesis tests. BMA here means posterior-weighted covariance projection, not full Bayesian predictive averaging.
- Weighted-average LDA has no consistent practical advantage on the observed grid, including imbalanced training. This does not establish theoretical equivalence under imbalance.
- Calibration succeeded for 3,763 of 3,960 DGPs. All 197 exceptions are retained in the main analysis. Restricting to calibrated DGPs changes the target distribution, and removes one entire factorial cell.
- No accuracy cell-level signed-rank comparison survives the global Holm correction over 41,184 tests. The analysis is exploratory. Emphasize effect estimates and pointwise Monte Carlo intervals, not a declaration of adjusted significance.
- WDBC is an illustration of small-sample gains on one dataset, not an independent replication across populations or a clinical validation.

## 2. Completed study and validation

The synthetic campaign `arxiv-v1-eden` comprises 198 base configurations, 20 independent DGPs per configuration, eight nominal training sizes per class (3, 5, 8, 10, 11, 25, 35, 50), two training regimes, three inner replications and ten classifiers. The resulting 3,960 DGPs, 63,360 blocks and 190,080 tasks yield 1,900,800 model rows. Each task shares the same training/test data across classifiers. The test sample is balanced; uniform class priors are supplied to every classifier. The three inner replications are averaged before inference; an independent DGP is the unit at each fixed design cell. Reused DGPs and test draws across sizes/regimes induce dependence.

WDBC `breast-full-v1` comprises 30 stratified holdout splits of 569 observations, 171 held-out observations per split, 30 raw predictors, two classes and nested training sets of total sizes 20, 30, 40, 50, 60, 80, 100, 150. All ten classifiers receive the same data and empirical training priors. The budget is 1,500 MH iterations. No oracle or DGP calibration is defined for WDBC. The full run took 175.51 seconds on the author's MacBook (eight workers, reported run log); exact production Slurm durations should be taken from `sacct`, not inferred from earlier benchmarks.

The archive contains 19 CSV tables (15 synthetic and 4 WDBC), two LaTeX table snippets, two analysis metadata files and 42 PNG figures. All PNGs decoded successfully. The exported `model_status.csv` tables report 190,080 `ok` evaluations per synthetic classifier and 240 per WDBC classifier, with no other statuses. The task/model grid was also validated in the user's local R output. The complete raw records remain the source of truth.

## 3. Synthetic headline performance

### 3.1 Equal-scenario weighting (recommended headline summary)

Each of the five scenarios receives weight 1/5; within each scenario, the simulated grid is averaged. This prevents the three structured scenarios from receiving extra weight simply because they have three permutation levels. The original grid-weighted mean remains a legitimate second estimand. Neither summary is a probability-weighted claim about real applications.

| Model | Accuracy | AUC | Log-loss | Oracle gap | Mean fit (s) |
|---|---:|---:|---:|---:|---:|
| LDAmod | 0.6989 | 0.8629 | 1.7692 | 0.1550 | 0.0024 |
| QDAmod | 0.6372 | 0.8465 | 6.3181 | 0.2167 | 0.0028 |
| gipsLDA_MAP | 0.7040 | 0.8673 | 1.2867 | 0.1499 | 0.2581 |
| gipsLDA_BMA | 0.7082 | 0.8709 | 1.0772 | 0.1456 | 0.2490 |
| gipsLDA_WA_MAP | 0.7040 | 0.8674 | 1.2879 | 0.1499 | 0.2405 |
| gipsLDA_WA_BMA | 0.7082 | 0.8709 | 1.0793 | 0.1457 | 0.2480 |
| gipsQDA_MAP | 0.6484 | 0.8511 | 4.1999 | 0.2055 | 2.5997 |
| gipsQDA_BMA | 0.7040 | 0.8855 | 1.5577 | 0.1499 | 2.7193 |
| gipsMultQDA_MAP | 0.6853 | 0.8691 | 2.5532 | 0.1686 | 0.5402 |
| gipsMultQDA_BMA | 0.7082 | 0.8868 | 1.4832 | 0.1457 | 0.5650 |

Mean oracle accuracy under equal-scenario weighting is 0.85388. Oracle gap is the empirical Bayes-reference accuracy minus fitted-model accuracy on the same test data, not a population excess-risk bound. Three BMA variants are tied to four decimal places in overall accuracy. The MultQDA averaging variant has the highest pooled AUC, whereas LDA averaging has the lowest pooled log-loss. These are descriptive summaries, not tests of a global ranking.

### 3.2 Design-weighted summary

| Model | Accuracy | AUC | Log-loss | Oracle gap | Mean fit (s) |
|---|---:|---:|---:|---:|---:|
| LDAmod | 0.7060 | 0.8686 | 1.7535 | 0.1468 | 0.0024 |
| QDAmod | 0.6367 | 0.8466 | 6.3744 | 0.2162 | 0.0028 |
| gipsLDA_MAP | 0.7132 | 0.8745 | 1.2550 | 0.1396 | 0.2535 |
| gipsLDA_BMA | 0.7176 | 0.8782 | 1.0449 | 0.1352 | 0.2532 |
| gipsLDA_WA_MAP | 0.7132 | 0.8745 | 1.2555 | 0.1396 | 0.2442 |
| gipsLDA_WA_BMA | 0.7176 | 0.8782 | 1.0465 | 0.1352 | 0.2519 |
| gipsQDA_MAP | 0.6530 | 0.8543 | 4.1784 | 0.1998 | 2.6309 |
| gipsQDA_BMA | 0.7111 | 0.8901 | 1.5104 | 0.1418 | 2.7528 |
| gipsMultQDA_MAP | 0.6929 | 0.8738 | 2.4891 | 0.1600 | 0.5404 |
| gipsMultQDA_BMA | 0.7167 | 0.8922 | 1.4167 | 0.1362 | 0.5654 |

In this estimand, each structured scenario has three times the weight of each classical scenario. The mean oracle accuracy is 0.85286. Relative to the matching classical baseline, the accuracy gains of gipsLDA_BMA, gipsQDA_BMA and gipsMultQDA_BMA are approximately 1.16, 7.44 and 8.00 percentage points, respectively. The same substantive conclusion holds under equal-scenario weighting, with somewhat smaller gains.

### 3.3 Accuracy by data-generating scenario

| Model | gipslda | gipsmultqda | gipsqda | lda | qda |
|---|---:|---:|---:|---:|---:|
| LDAmod | 0.7668 | 0.6873 | 0.6818 | 0.7646 | 0.5941 |
| QDAmod | 0.6377 | 0.6350 | 0.6358 | 0.6322 | 0.6453 |
| gipsLDA_MAP | 0.7725 | 0.6982 | 0.6921 | 0.7579 | 0.5992 |
| gipsLDA_BMA | 0.7775 | 0.7026 | 0.6963 | 0.7622 | 0.6025 |
| gipsLDA_WA_MAP | 0.7726 | 0.6982 | 0.6920 | 0.7579 | 0.5993 |
| gipsLDA_WA_BMA | 0.7775 | 0.7026 | 0.6963 | 0.7622 | 0.6025 |
| gipsQDA_MAP | 0.6612 | 0.6546 | 0.6550 | 0.6354 | 0.6356 |
| gipsQDA_BMA | 0.7211 | 0.7145 | 0.7153 | 0.6853 | 0.6839 |
| gipsMultQDA_MAP | 0.7125 | 0.6943 | 0.6906 | 0.6802 | 0.6489 |
| gipsMultQDA_BMA | 0.7363 | 0.7190 | 0.7160 | 0.6999 | 0.6700 |

The shared-covariance scenarios favor LDA models, while heteroscedastic scenarios generally benefit from covariance-specific modeling. The highest mean accuracy in the `gipsmultqda` and `gipsqda` scenarios is attained by gipsMultQDA_BMA, although in `gipsqda` its margin over gipsQDA_BMA is small. In classical `qda`, gipsQDA_BMA attains 0.6839 versus QDAmod 0.6453. In classical `lda`, LDAmod attains 0.7646 versus gipsLDA_BMA 0.7622. Thus structural regularization can help under misspecification, but not universally. The scenario label describes the generator, not the fitted method.

## 4. Learning curves and paired contrasts

At each fixed configuration, training size and regime, compute the candidate-minus-reference difference for accuracy/AUC and reference-minus-candidate for log-loss on identical tasks, average the inner replications per DGP, and then summarize the independent DGP differences. Positive gain is better. The reported intervals for scenario-level curves combine cell-specific independent-DGP variances using equal fixed-cell weights and approximate Welch–Satterthwaite degrees of freedom. They are pointwise 95% intervals conditional on the fixed design, not simultaneous confidence bands.

### 4.1 Representative paired effects

Selected after seeing the aggregate results, to illustrate effect magnitude and exceptions; not a prespecified family of hypothesis tests. Accuracy gains and endpoints are in percentage points.

| Scenario | Regime | n/class | Contrast | Gain (pp) | Pointwise 95% CI (pp) | DGP pairs |
|---|---:|---:|---:|---:|---:|---:|
| gipslda | balanced | 3 | gipsLDA_BMA vs LDAmod | +3.68 | [+3.49, +3.86] | 1080 |
| gipslda | balanced | 50 | gipsLDA_BMA vs LDAmod | -0.11 | [-0.14, -0.08] | 1080 |
| gipsmultqda | balanced | 3 | gipsMultQDA_BMA vs QDAmod | -0.36 | [-0.59, -0.12] | 1080 |
| gipsmultqda | balanced | 8 | gipsMultQDA_BMA vs QDAmod | +13.12 | [+12.92, +13.31] | 1080 |
| gipsmultqda | imbalanced | 8 | gipsMultQDA_BMA vs QDAmod | +17.86 | [+17.65, +18.07] | 1080 |
| gipsqda | balanced | 8 | gipsQDA_BMA vs QDAmod | +11.33 | [+11.14, +11.52] | 1080 |
| gipsqda | imbalanced | 3 | gipsQDA_BMA vs gipsQDA_MAP | +11.62 | [+11.39, +11.85] | 1080 |
| gipsqda | imbalanced | 50 | gipsQDA_BMA vs QDAmod | +3.18 | [+3.12, +3.25] | 1080 |
| gipslda | imbalanced | 8 | gipsMultQDA_BMA vs QDAmod | +19.48 | [+19.22, +19.73] | 1080 |

The largest observed gain among the gipsMultQDA_BMA vs QDAmod scenario-level points is +19.48 pp in `gipslda`, imbalanced, n=8 (pointwise interval [19.22, 19.73]). This illustrates performance against an unnecessarily flexible QDA baseline in a common-covariance population; it is not evidence that MultQDA beats the correctly specified LDA. At n=3, MultQDA_BMA can be slightly worse than QDAmod (e.g. balanced `gipsmultqda`); gains often peak around n=8–11 rather than increasing monotonically as n decreases. As n grows, differences tend to shrink. The LDA difference even reverses slightly at n=50 in the common-symmetry example.

### 4.2 Dimension and class count

The following contrasts are descriptive, design-weighted means across sizes and regimes within a fixed (p,K) pair; each row retains the simulated scenario mixture. Values are percentage points.

| p | K | LDA BMA − LDAmod | QDA BMA − QDAmod | MultQDA BMA − QDAmod |
|---|---:|---:|---:|---:|
| 5 | 2 | +0.98 | +3.84 | +4.02 |
| 5 | 5 | +0.86 | +7.14 | +7.28 |
| 5 | 10 | +0.41 | +8.64 | +8.80 |
| 10 | 2 | +1.28 | +4.03 | +4.60 |
| 10 | 5 | +2.16 | +9.25 | +10.27 |
| 10 | 10 | +1.27 | +11.76 | +13.05 |

The largest pooled QDA-family gains occur at p=10 and K=10. Dimension is confounded with optimizer (BF for p=5; MH for p=10), and the class-count comparison also changes total training size and chance accuracy. The table therefore does not isolate a causal dimension, optimizer or class-count effect. Consult `scenario_dimension_classes.csv` for interactions by scenario and `cell_descriptive.csv` for eigenvalue/permutation strata. Do not rank permutation strength globally in class-specific QDA: the selected pools can differ only by ordering.

### 4.3 MAP versus BMA

| Contrast | Positive mean-gain cells | All cells | Fraction (%) |
|---|---:|---:|---:|
| gipsLDA_BMA vs gipsLDA_MAP | 3093 | 3168 | 97.63 |
| gipsLDA_WA_BMA vs gipsLDA_WA_MAP | 3086 | 3168 | 97.41 |
| gipsQDA_BMA vs gipsQDA_MAP | 3168 | 3168 | 100.00 |
| gipsMultQDA_BMA vs gipsMultQDA_MAP | 3162 | 3168 | 99.81 |

Averaging is associated with higher accuracy especially in the QDA families. This pattern is consistent with reduced sensitivity to selecting a single covariance symmetry from noisy data. The study does not directly measure covariance-estimation error, posterior uncertainty or optimizer convergence, so it cannot identify that mechanism causally. BMA and MAP retain the same nominal search budgets. Their runtime need not be identical.

### 4.4 Class imbalance and weighted-average LDA

The design-weighted accuracy loss from balanced to imbalanced training is 4.65 pp for QDAmod, 1.26 pp for gipsQDA_BMA and 1.32 pp for gipsMultQDA_BMA (rounded from reported regime means). This is compatible with greater robustness to unequal training class sizes; it is a descriptive contrast and not a formal interaction test. The test prior remains uniform in both regimes. For gipsLDA, the classical and weighted-average covariance estimators coincide algebraically under balance, with small numerical deviations possible. Under imbalance they need not coincide, but the largest absolute scenario-level accuracy gain in either WA-versus-corresponding-LDA curve is only about 0.12 pp. Do not claim a substantial advantage or formal equivalence of WA on this basis.

## 5. Multiplicity and inference

The exported `paired_cells.csv` contains 3,168 fixed cells (198 × 8 × 2), 13 contrasts and four metrics, hence 164,736 rows. Accuracy has 41,184 two-sided DGP-level Wilcoxon signed-rank tests (`exact=FALSE`); the other metrics have no p-values. The analysis averages inner differences before testing. The signed-rank test assumes appropriately symmetric difference distributions and is not in general a test of a mean difference. The t-based intervals target mean differences. These are distinct inferential objects.

All 41,184 Holm-adjusted p-values equal 1; none is below 0.05. There are 28,133 unadjusted accuracy p-values below 0.05; the smallest unadjusted p-value is approximately 9.4 × 10^-5, above the first Holm threshold of 0.05/41,184 ≈ 1.21 × 10^-6. With this very large family and 20 DGPs per fixed cell, the chosen asymptotic test/correction has very limited resolving power. This outcome must not be hidden. Do not report the unadjusted count as discoveries, call effects globally significant, or redefine the family after seeing these values to manufacture rejections. Conversely, failure to reject does not establish equivalence.

Scenario-level pointwise intervals quantify Monte Carlo uncertainty for fixed-design average effects, without multiplicity adjustment. Their often narrow widths are compatible with many independently generated DGPs across cells. They cannot be treated as simultaneous confidence bands or as Holm-adjusted tests. The reported analysis is exploratory, because aggregate results were inspected before these contrasts and tests were finalized. If the manuscript requires a smaller confirmatory family, agree on scientifically motivated estimands and an independent validation campaign before making confirmatory claims. No additional fitting is required for the current descriptive report.

## 6. Calibration diagnostics and sensitivity

| Scenario | DGPs | Calibrated | Target not reached | Success (%) |
|---|---:|---:|---:|---:|
| gipslda | 1080 | 1080 | 0 | 100.00 |
| gipsmultqda | 1080 | 1032 | 48 | 95.56 |
| gipsqda | 1080 | 999 | 81 | 92.50 |
| lda | 360 | 360 | 0 | 100.00 |
| qda | 360 | 292 | 68 | 81.11 |

The 197 exceptions all have achieved empirical calibration accuracy at or above 0.86 to the precision of the recorded values (minimum 0.8600, maximum 0.9940; mean 0.9099); none is below 0.84. Of these, 188 occur at K=2 (62 at p=5 and 126 at p=10), and nine at p=10, K=5. This concentration in heteroscedastic scenarios is consistent with covariance-only separability, but failure of a finite search is not proof of an unattainable population target. The original DGPs are not regenerated or silently excluded.

The calibrated-only comparison has an important limitation: the classical `qda`, p=10, K=2, `exp`, `none` factorial cell has zero successful calibrations out of 20. Consequently its scenario-level sensitivity curves contain only 17 of 18 fixed cells; the analysis intentionally suppresses intervals for these partially observed cell sets. Across all exported scenario/size/regime/contrast accuracy means, the largest absolute change from full to calibrated-only estimates is 1.03 pp (MultQDA_MAP vs QDAmod, classical qda, balanced, n=11: +1.90 to +2.93 pp). The corresponding maxima for AUC and log-loss gains are 0.00907 and 0.414. These are comparisons of different retained DGP distributions, not a same-population causal sensitivity experiment. The main patterns are broadly similar; do not claim identical estimands or complete robustness. In a supplement, show both `paired_curves.csv` and `paired_curves_calibration_ok.csv` with cell coverage.

## 7. Real-data illustration: Breast Cancer Wisconsin Diagnostic

| Model | Accuracy | AUC | Log-loss | Mean fit (s) |
|---|---:|---:|---:|---:|
| LDAmod | 0.9340 | 0.9768 | 0.4297 | 0.0149 |
| QDAmod | 0.9290 | 0.9635 | 1.0800 | 0.0026 |
| gipsLDA_MAP | 0.9369 | 0.9789 | 0.3670 | 1.3043 |
| gipsLDA_BMA | 0.9375 | 0.9794 | 0.3595 | 0.5228 |
| gipsLDA_WA_MAP | 0.9368 | 0.9788 | 0.3722 | 0.5108 |
| gipsLDA_WA_BMA | 0.9372 | 0.9791 | 0.3653 | 0.5129 |
| gipsQDA_MAP | 0.9317 | 0.9686 | 0.9771 | 0.9245 |
| gipsQDA_BMA | 0.9349 | 0.9749 | 0.8282 | 0.8703 |
| gipsMultQDA_MAP | 0.9343 | 0.9703 | 0.8922 | 0.5632 |
| gipsMultQDA_BMA | 0.9346 | 0.9703 | 0.8791 | 0.5645 |

The highest mean accuracy, AUC and lowest log-loss in this dataset belong to gipsLDA_BMA. The global advantage is modest. The main interest is the small-training-size regime. At total n=20, the paired effects are:

| Contrast | Mean gain (pp) | SD (pp) | Empirical 2.5/97.5% quantiles (pp) | Positive split fraction (%) |
|---|---:|---:|---:|---:|
| gipsLDA_BMA vs LDAmod | +1.95 | 3.27 | [-2.92, +8.95] | 73.3 |
| gipsQDA_BMA vs QDAmod | +4.21 | 4.58 | [-1.92, +15.16] | 80.0 |
| gipsMultQDA_BMA vs QDAmod | +2.26 | 3.06 | [-2.08, +7.92] | 73.3 |

At n=150 these three differences are approximately −0.06, −0.06 and +0.02 pp, respectively. The split-to-split quantiles above are not confidence intervals. Thirty randomized splits reuse the same observed patients; they are not independent population realizations. No population-level significance test is claimed. The WDBC protocol preserves original feature scales and uses empirical training priors; it differs from the synthetic uniform-prior design. Because only one real dataset was used, do not claim broad external validity or clinical utility. Log-loss improvement is not alone proof of probability calibration.

## 8. Runtime and numerical reliability

All attempts have recorded `ok` status, so ordinary and zero-penalized accuracy coincide. This does not imply the absence of warnings; the archive does not include raw warning text, per-observation predictions or confusion matrices. The mean synthetic fitting time (equal-scenario weighting) ranges from approximately 0.0024 s for LDAmod and 0.0028 s for QDAmod to 0.249 s for gipsLDA_BMA, 0.565 s for gipsMultQDA_BMA and 2.719 s for gipsQDA_BMA. Prediction times are similar in absolute magnitude (around 0.005 s). The accuracy gains therefore come with nontrivial fitting overhead, particularly for class-specific QDA. Timing is descriptive and hardware-/load-dependent; do not combine MacBook and Eden measurements as one controlled runtime comparison. The raw run logs and `sacct` output should be retained for actual resource reporting.

## 9. Recommended paper figures and tables

Paths below are relative to `results/analysis/synthetic/arxiv-v1-eden/` or `results/analysis/breast/breast-full-v1/`. The uploaded figures are 300-DPI PNGs; labels show actual sizes at equally spaced ordinal grid positions, not a linear numeric x scale. Use captions to state this explicitly. Representative plots were visually reviewed and all 42 PNGs decoded successfully. Multi-panel layouts can become dense when scaled to a single journal column; use full-width figures or family panels. Fit-time plots with a common linear scale compress the fast LDA/baseline curves; consider a separately labeled logarithmic time axis only if needed for manuscript layout, not as a change to the data.

| Priority | File | Purpose |
|---|---:|---:|
| Main synthetic | figures/paired_accuracy_gains_imbalanced.png | Largest practical effects and pointwise intervals |
| Main synthetic | figures/paired_accuracy_gains_balanced.png | Matched balanced comparison |
| Main or supplement | figures/learning_curves_accuracy_balanced.png; ..._imbalanced.png | All models, five DGP scenarios |
| Supplement | figures/by_family/learning_curves_accuracy_*_LDA.png; *_QDA.png | Separate families for overlapping curves |
| Main WDBC | figures/learning_curves.png; figures/paired_accuracy_gains.png | Real-data illustration |
| Supplement | figures/learning_curves_auc_*.png; learning_curves_logloss_*.png | Probability-based metrics |
| Supplement | figures/learning_curves_fit_time_sec_*.png; learning_curves_predict_time_sec_*.png | Computational overhead |
| Headline table | tables/overall_equal_scenario.tex (synthetic); overall_descriptive.tex (WDBC) | Existing LaTeX tabular snippets |
| Supplement tables | tables/paired_cells.csv; paired_curves.csv; paired_curves_calibration_ok.csv | Inference, effect sizes and sensitivity |

Suggested caption for paired synthetic gain figure: *Mean paired accuracy difference (percentage points) between each covariance-averaging classifier and its modified classical baseline. Inner replications are averaged within DGP; fixed factorial cells are equally weighted within each scenario. Error bars denote pointwise approximate 95% Monte Carlo intervals, not multiplicity-adjusted simultaneous bands. The zero line indicates no average advantage. Sample sizes are displayed at equally spaced design-grid positions.*

## 10. Draft manuscript text (English)

### Results

Across 3,960 independently generated Gaussian populations and 190,080 paired train–test tasks, all ten discriminant classifiers completed the 1,900,800 planned evaluations successfully. Covariance-projection averaging yielded the largest improvements in the QDA family. When the five generative scenarios were weighted equally, gipsQDA_BMA and gipsMultQDA_BMA improved mean classification accuracy over the modified QDA baseline by 6.68 and 7.10 percentage points, respectively, and reduced mean logarithmic loss by 75.3% and 76.5%. The corresponding accuracy gain for gipsLDA_BMA over modified LDA was 0.93 percentage points. Advantages depended strongly on sample size and population structure. For example, with eight training observations per class in the imbalanced common-symmetry heteroscedastic scenario, gipsMultQDA_BMA improved paired mean accuracy by 17.86 percentage points (pointwise 95% Monte Carlo interval: 17.65–18.07). Differences diminished at larger sample sizes, and the classical LDA baseline slightly outperformed structural LDA in some conditions. Cell-level signed-rank comparisons did not survive the global Holm adjustment over 41,184 tests; we therefore emphasize exploratory effect estimates rather than adjusted significance claims.

### Real-data results

On the Wisconsin Diagnostic Breast Cancer dataset, all 2,400 evaluations completed successfully. Across 30 stratified holdout splits and eight training sizes, gipsLDA_BMA achieved mean accuracy 0.9375 and AUC 0.9794, compared with 0.9340 and 0.9768 for modified LDA. At a total training size of 20, its mean paired accuracy advantage was 1.95 percentage points; the corresponding advantage of gipsQDA_BMA over modified QDA was 4.21 percentage points. At a training size of 150, these differences were close to zero. These observations are descriptive because the splits reuse the same dataset.

### Discussion

The observed improvements are consistent with the use of symmetry-based covariance estimators as a form of structural regularization in small-sample discriminant analysis. Averaging over covariance projections appeared particularly beneficial when class-specific covariance estimation was difficult, whereas selecting a single MAP symmetry often performed worse. However, the simulations do not directly identify the mechanism behind these gains, and structural modeling did not improve every scenario. The findings depend on the released implementations, the fixed regularization and optimizer budgets, the chosen Gaussian population families and the specified training/test protocols. The single real-data experiment provides a complementary illustration rather than proof of generalization to arbitrary datasets. Calibration failures were retained in the main analysis; restricting to successful calibrations produced broadly similar accuracy gains but changed the retained populations and eliminated one complete factorial cell. Future work could examine alternative regularization and optimization budgets, non-Gaussian and approximately symmetric populations, feature scaling, and additional real datasets.

## 11. Handover and reproducibility checklist

- [x] Synthetic campaign completed and merged; 1,900,800 rows verified.
- [x] WDBC campaign completed; 2,400 rows verified in reported outputs.
- [x] Exported analysis tables and 42 PNGs reviewed (archive-level checks).
- [x] Report both scenario weighting conventions, all calibration exceptions and the actual multiplicity outcome.
- [ ] Run `Rscript scripts/test_analysis.R` in the local repository if not already done; archive lacks its console output.
- [ ] Commit source code, `RESULTS.md`, final `README.md`, `ANALYSIS.md` and `BREAST.md`; no large generated raw runs in Git.
- [ ] Share the existing analysis archive, raw result RDS files, manifests, design CSVs, job logs and WDBC data/source information with collaborators through a durable storage location. Preserve Eden checkpoint/DGP archive or an external backup before cleanup. Keep access rights appropriate.
- [ ] Capture actual production job durations, allocations and states (`sacct -j 2055156,2055157 --format=JobID,State,Elapsed,AllocCPUS,MaxRSS,TotalCPU,ExitCode`) and the merge log. Exact durations are not supplied in the analysis archive.
- [ ] Agree with coauthors on headline weighting, figure selection and explicitly exploratory inference wording before submission. No new experiments are necessary solely to close this computational work package.

### Input fingerprints (as recorded by the exported analysis)

| Input | MD5 |
|---|---|
| `results/runs/arxiv-v1-eden/manifest.rds` | `1f1ffd8bf08308146a236abf4f609834` |
| `results/runs/arxiv-v1-eden/results.rds` | `c1db3a2c4cab3ede5b983461cef54f4b` |
| `results/real_data/breast-full-v1/manifest.rds` | `b7f595f94aa756f6ddacf6970ba18de2` |
| `results/real_data/breast-full-v1/results.rds` | `d44c48ea430cc8b17deb1118a938acd2` |

These are recorded hashes, not hashes independently recomputed from the raw inputs in this review. Both analysis runs record R 4.6.1 and macOS aarch64. The raw campaign environment and code fingerprints reside in the separate manifests and logs.
