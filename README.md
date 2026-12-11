# gipsDA: Gaussian Classification with Learned Covariance Symmetries

This repository contains the research paper, experimental code and results for `gipsDA`, an R package for Gaussian discriminant analysis with learned covariance symmetries. The study investigates whether exploiting permutation symmetries improves covariance estimation and classification, particularly when training samples are small relative to the feature dimension.

The R package is maintained separately on [GitHub](https://github.com/AntoniKingston/gipsDA) and [CRAN](https://cran.r-project.org/package=gipsDA).

For the research objectives, see [experiments/README.md, Section 1](experiments/README.md#1-research-objectives).

## Repository structure

| Path | Description |
| --- | --- |
| [`paper/`](paper/) | Manuscript, bibliography, figures and rendered documents. |
| [`experiments/R/`](experiments/R/) | Data generation, classifiers, evaluation and simulation functions. |
| [`experiments/config/`](experiments/config/) | Experimental configurations and run profiles. |
| [`experiments/scripts/`](experiments/scripts/) | Experiment execution, tests, aggregation, analysis and plotting. |
| [`experiments/analysis/`](experiments/analysis/) | Statistical analysis functions. |
| [`experiments/cluster/`](experiments/cluster/) | HPC execution and Slurm configuration. |
| [`experiments/data/`](experiments/data/) | Dataset documentation and download instructions. |
| [`experiments/publication/`](experiments/publication/) | Experimental figures and statistical tables. |
| [`experiments/results/`](experiments/results/) | Local output directory for generated results. |

For the detailed structure and computational workflow, see [experiments/README.md, Section 2](experiments/README.md#2-directory-structure-and-execution-flow).

## Paper

The manuscript describes the theoretical foundations of symmetry-based discriminant analysis, the R implementation and its empirical evaluation.

- [Manuscript (PDF)](paper/gipsDA-paper.pdf)
- [Manuscript source (R Markdown)](paper/gipsDA-paper.Rmd)

The empirical findings are documented in [experiments/RESULTS.md](experiments/RESULTS.md).

## Methods

The benchmark compares ten classifiers: two modified classical LDA/QDA baselines and eight variants of gipsLDA, gipsMultQDA and gipsQDA. The variants compare single-symmetry MAP estimation with posterior-weighted covariance-projection averaging (BMA), including an alternative weighted-average estimator (WA) for gipsLDA.

See [experiments/README.md, Section 5](experiments/README.md#5-classifiers-and-optimizer-budget) for the full list of classifiers and optimization settings.

## Experiments

### Synthetic data

The Monte Carlo study covers five Gaussian covariance scenarios, two feature dimensions (5 and 10), three class counts (2, 5 and 10), eight nominal training sizes per class, and balanced and imbalanced training samples. Problem difficulty is calibrated using the true Bayes classifier. The study contains 3,960 independently generated populations and 1,900,800 model evaluations.

See [data generation (Section 3)](experiments/README.md#3-population-model-and-data-generation), [oracle calibration (Section 4)](experiments/README.md#4-oracle-classifier-and-difficulty-calibration) and [experimental design (Section 6)](experiments/README.md#6-experimental-design-and-random-number-protocol) in `experiments/README.md`.

### Real data

The Breast Cancer Wisconsin Diagnostic benchmark evaluates the same ten classifiers on 30 stratified holdout splits of a dataset containing 569 observations and 30 predictors. Eight training sample sizes are considered, yielding 2,400 model evaluations.

See [experiments/BREAST.md](experiments/BREAST.md#protocol) for the protocol and [experiments/data/WDBC.md](experiments/data/WDBC.md) for the dataset source.

## Results

The [publication directory](experiments/publication/README.md) contains the figures and statistical tables from both completed experimental campaigns.

| Experiment | Figures | Tables |
| --- | --- | --- |
| Synthetic | [PNG figures](experiments/publication/synthetic/figures/) | [CSV and LaTeX tables](experiments/publication/synthetic/tables/) |
| Breast Cancer | [PNG figures](experiments/publication/breast/figures/) | [CSV and LaTeX tables](experiments/publication/breast/tables/) |

The statistical analysis is exploratory. The synthetic study uses paired DGP-level comparisons, and the real-data study reports descriptive split-level variation. Complete generated runs are not tracked by Git.

See [experiments/RESULTS.md, Section 1](experiments/RESULTS.md#1-executive-summary) for the main findings and [experiments/ANALYSIS.md](experiments/ANALYSIS.md#synthetic-estimands) for the statistical methodology.

## Reproducibility

The experiments use R, with package dependencies pinned in [`experiments/renv.lock`](experiments/renv.lock). From the repository root, a small validation run can be executed with:

```bash
cd experiments
Rscript -e 'renv::restore(prompt = FALSE)'
Rscript scripts/run_simulation.R quick 1 quick-local
Rscript scripts/aggregate_results.R quick-local
```

The original campaigns used R 4.6.1. The quick profile is intended for validation, not publication estimates.

See [local execution (Section 9)](experiments/README.md#9-how-to-run-locally), the [Eden HPC guide](experiments/cluster/EDEN.md), and [analysis and figure generation](experiments/ANALYSIS.md#run) for full reproduction instructions.
