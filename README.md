# gipsDA: Gaussian Classification with Learned Covariance Symmetries

This repository contains the manuscript, experimental implementation and empirical results for the gipsDA paper. The project investigates how learning permutation symmetries in covariance matrices can improve Gaussian discriminant analysis, particularly when the number of training observations is small relative to the feature dimension.

The `gipsDA` R package is developed separately: [package source](https://github.com/AntoniKingston/gipsDA) | [CRAN](https://cran.r-project.org/package=gipsDA). This repository uses the package to conduct experiments and prepare the manuscript; it is not the package source repository.

**Read more:** [Experimental research objectives (Section 1)](experiments/README.md#1-research-objectives) and [Summary of empirical findings (Section 1)](experiments/RESULTS.md#1-executive-summary).

## 1. Where to start

The repository is intended to support both manuscript preparation and reproducible research. Depending on what you want to do, start with the following files:

| If you want to... | Start here |
| --- | --- |
| Read or edit the paper | [Manuscript source](paper/gipsDA-paper.Rmd) or [rendered PDF](paper/gipsDA-paper.pdf) |
| Understand the main experimental findings | [RESULTS.md, Section 1](experiments/RESULTS.md#1-executive-summary) |
| Find figures and tables for the paper | [Publication materials](experiments/publication/README.md) |
| Understand how the synthetic data were generated | [Experiment documentation, Section 3](experiments/README.md#3-population-model-and-data-generation) |
| Understand the experimental settings and sample sizes | [Experiment documentation, Section 6](experiments/README.md#6-experimental-design-and-random-number-protocol) |
| Understand the statistical tests and uncertainty estimates | [ANALYSIS.md](experiments/ANALYSIS.md#synthetic-estimands) |
| Understand the Breast Cancer experiment | [BREAST.md](experiments/BREAST.md#protocol) |
| Reproduce the experiments locally or on Eden | [Local execution, Section 9](experiments/README.md#9-how-to-run-locally) or [EDEN.md](experiments/cluster/EDEN.md) |
| Compare the new study with the engineering thesis | [Experiment documentation, Section 11](experiments/README.md#11-what-is-different-from-the-engineering-thesis) |

## 2. Repository structure

```text
.
├── README.md                     # This overview
├── paper/                        # Manuscript and related files
│   ├── gipsDA-paper.Rmd           # Main editable manuscript
│   ├── gipsDA-paper.pdf           # Rendered manuscript
│   ├── gipsDA-paper.html          # Rendered HTML version
│   ├── RJreferences.bib           # Bibliography
│   ├── figures/                  # Figures used by the manuscript
│   └── motivation-letter/        # Submission letter template
└── experiments/
    ├── README.md                 # Detailed experimental methodology
    ├── RESULTS.md                # Findings, limitations and manuscript suggestions
    ├── ANALYSIS.md               # Statistical analysis and plotting methodology
    ├── BREAST.md                 # Real-data benchmark protocol
    ├── R/                        # Core simulation and evaluation functions
    ├── config/                   # Experiment configurations
    ├── scripts/                  # Command-line entry points and tests
    ├── analysis/                 # Statistical analysis functions
    ├── cluster/                  # Eden HPC and Slurm integration
    ├── data/                     # Dataset documentation and local inputs
    ├── publication/              # Tracked figures and statistical tables
    ├── results/                  # Local generated outputs (not tracked)
    └── renv.lock                 # Locked R package dependencies
```

The two main directories have different purposes: `paper/` is where the article is written, while `experiments/` contains the computational work supporting the article. The `publication/` directory inside `experiments/` provides ready-to-use results without requiring any new model fitting.

**Read more:** [Directory structure and execution flow (Section 2)](experiments/README.md#2-directory-structure-and-execution-flow) and [Publication materials](experiments/publication/README.md).

## 3. Manuscript

The paper introduces symmetry-based covariance estimation for Gaussian classification, describes the gipsDA methodology and R implementation, and includes synthetic and real-data experiments.

| File or directory | Purpose |
| --- | --- |
| [`paper/gipsDA-paper.Rmd`](paper/gipsDA-paper.Rmd) | Main manuscript source. Edit this file when changing the article. |
| [`paper/gipsDA-paper.pdf`](paper/gipsDA-paper.pdf), [`gipsDA-paper.html`](paper/gipsDA-paper.html) | Rendered versions for reading and review. |
| [`paper/RJreferences.bib`](paper/RJreferences.bib) | Bibliographic references. |
| [`paper/figures/`](paper/figures/) | Manuscript illustrations, including the model hierarchy. |
| [`paper/gipsDA-paper.R`](paper/gipsDA-paper.R), [`gipsDA-paper.tex`](paper/gipsDA-paper.tex) | Generated R and LaTeX files; make manuscript changes in the R Markdown source instead. |
| [`paper/RJwrapper.tex`](paper/RJwrapper.tex), [`RJournal.sty`](paper/RJournal.sty) | R Journal formatting and LaTeX infrastructure. |
| [`paper/motivation-letter/`](paper/motivation-letter/) | Motivation letter template; it still needs to be adapted to this paper before submission. |

The manuscript uses the `rjtools::rjournal_article` output format. The existing rendered files should not be assumed to incorporate every result in the experimental report. Experimental figures can be selected from `experiments/publication/` and added to the manuscript as needed.

**Read more:** [Recommended paper figures and tables (RESULTS.md, Section 9)](experiments/RESULTS.md#9-recommended-paper-figures-and-tables) and [Draft results and discussion text (Section 10)](experiments/RESULTS.md#10-draft-manuscript-text-english).

## 4. Methods and research questions

Classical LDA estimates one shared within-class covariance matrix, whereas QDA estimates a separate covariance matrix for each class. When training samples are small, these estimates may be unstable or singular. gipsDA uses learned permutation symmetries to reduce the effective number of covariance parameters and improve estimation.

The experiments compare ten classifiers:

| Family | Variants | Main distinction |
| --- | --- | --- |
| LDA | `LDAmod` | Modified classical shared-covariance baseline. |
| QDA | `QDAmod` | Modified classical class-specific covariance baseline. |
| gipsLDA | `gipsLDA_MAP`, `gipsLDA_BMA` | One shared covariance with learned symmetry. |
| Weighted-average gipsLDA | `gipsLDA_WA_MAP`, `gipsLDA_WA_BMA` | Alternative covariance aggregation in the LDA family. |
| gipsMultQDA | `gipsMultQDA_MAP`, `gipsMultQDA_BMA` | Different class covariances sharing a symmetry group. |
| gipsQDA | `gipsQDA_MAP`, `gipsQDA_BMA` | Class-specific covariances and symmetry groups. |

`MAP` selects a single maximum-a-posteriori symmetry model. `BMA` denotes posterior-weighted averaging of covariance projections, rather than full Bayesian averaging of predictive distributions. `WA` denotes the alternative weighted-average gipsLDA covariance estimator. The experiments assess when structural estimation helps, whether averaging improves on MAP, and whether the WA variant is useful under unequal training class sizes.

**Read more:** [Research objectives (Section 1)](experiments/README.md#1-research-objectives), [Classifiers and optimizer budget (Section 5)](experiments/README.md#5-classifiers-and-optimizer-budget) and the [MAP/BMA comparison (RESULTS.md, Section 4.3)](experiments/RESULTS.md#43-map-versus-bma).

## 5. Synthetic experiments

The synthetic study evaluates all ten classifiers under five Gaussian data-generating scenarios. Scenario names describe the true population covariance structure, not the method fitted to the data.

| Scenario | Population covariance structure |
| --- | --- |
| `gipslda` | One common covariance with imposed permutation symmetry. |
| `gipsmultqda` | Different class covariances with a common imposed symmetry. |
| `gipsqda` | Different class covariances with class-specific imposed symmetries. |
| `lda` | One common covariance with no imposed nontrivial symmetry. |
| `qda` | Different class covariances with no imposed nontrivial symmetry. |

The main experimental design is defined in [`config/arxiv_v1.R`](experiments/config/arxiv_v1.R):

| Factor | Values |
| --- | --- |
| Feature dimension | 5, 10 |
| Number of classes | 2, 5, 10 |
| Base eigenvalue distributions | Exponential, log-normal, chi-squared |
| Permutation types (structured scenarios) | `sparse_trans`, `dense_trans`, `full_cycle` |
| Nominal training observations per class | 3, 5, 8, 10, 11, 25, 35, 50 |
| Training regimes | Balanced and imbalanced |
| Independent populations per base configuration | 20 |
| Inner replications per population, size and regime | 3 |
| Test observations per class | 500 |
| Target oracle accuracy | 0.85 (absolute tolerance 0.01) |

The sample-size grid concentrates on small-sample regimes, including the transition from singular to potentially invertible ordinary within-class sample covariances. In the imbalanced regime, the nominal size represents the average number of observations per class; actual class counts differ, but the total training size is unchanged and each class contains at least two observations.

Each independently generated population (DGP) is calibrated against the true Gaussian Bayes classifier by scaling class means. All ten fitted methods use the same training and test samples within a task. Population parameters are not passed to the fitted models; the common uniform class prior is a controlled input. Calibration failures are retained and examined in a separate sensitivity analysis.

The completed synthetic campaign (`arxiv-v1-eden`) comprises **198 base configurations, 3,960 DGPs, 190,080 tasks and 1,900,800 model evaluations**. It was executed in two shards on the Eden HPC cluster.

**Read more:** [Data generation (Section 3)](experiments/README.md#3-population-model-and-data-generation), [Oracle calibration (Section 4)](experiments/README.md#4-oracle-classifier-and-difficulty-calibration), [Experimental design (Section 6)](experiments/README.md#6-experimental-design-and-random-number-protocol), and [Changes relative to the engineering thesis (Section 11)](experiments/README.md#11-what-is-different-from-the-engineering-thesis).

## 6. Real-data experiment

The real-data benchmark uses the Breast Cancer Wisconsin Diagnostic (WDBC) dataset from the UCI Machine Learning Repository. It contains 569 observations, 30 numerical features and two diagnosis classes. The identifier is removed, and the original feature scales are retained.

The benchmark uses 30 stratified holdout splits. Each split has a fixed test set of 171 observations and nested training subsets of total sizes 20, 30, 40, 50, 60, 80, 100 and 150. All ten classifiers are evaluated on identical data within each split and size. Unlike the synthetic experiment, there is no known population oracle or difficulty calibration.

The completed campaign (`breast-full-v1`) contains **240 tasks and 2,400 model evaluations**. Since the splits reuse the same dataset, their variation is reported descriptively rather than treated as independent population-level evidence.

**Read more:** [Real-data protocol](experiments/BREAST.md#protocol), [Dataset source and download instructions](experiments/data/WDBC.md), and [Real-data findings (RESULTS.md, Section 7)](experiments/RESULTS.md#7-real-data-illustration-breast-cancer-wisconsin-diagnostic).

## 7. Experimental code and workflow

The implementation is modular. There is no need to read every R file to understand or use the results.

| Location | Responsibility |
| --- | --- |
| [`experiments/R/`](experiments/R/) | Population generation, design, model fitting, evaluation metrics, simulation and checkpointing. |
| [`experiments/R/baselines/`](experiments/R/baselines/) | Modified classical LDA and QDA implementations. |
| [`experiments/config/`](experiments/config/) | `quick`, `pilot`, `eden_check`, `arxiv_v1` and WDBC settings. |
| [`experiments/scripts/`](experiments/scripts/) | Entry points for running experiments, merging outputs, analysis, plotting and tests. |
| [`experiments/analysis/`](experiments/analysis/) | Shared statistical helpers and separate synthetic/WDBC analysis implementations. |
| [`experiments/cluster/`](experiments/cluster/) | R environment setup, Slurm submission, monitoring and resumable execution. |

The main synthetic workflow is:

```text
Configuration -> deterministic design and seeds -> DGP generation and calibration
  -> paired model evaluations -> checkpoints -> merge and aggregate
  -> statistical tables -> PNG figures -> publication materials
```

The WDBC workflow uses its own split generator and runner, then follows the same separation between model evaluations, statistical analysis and plotting. The analysis and plotting scripts do not need to fit classifiers again. The tracked `publication/` directory contains copies of the final analysis outputs.

**Read more:** [Implementation and execution flow (Section 2)](experiments/README.md#2-directory-structure-and-execution-flow), [Run manifests and checkpoints (Section 8)](experiments/README.md#8-reproducibility-execution-and-outputs), and [Analysis execution](experiments/ANALYSIS.md#run).

## 8. Results and how to find them

All **1,903,200 model evaluations** across the two main campaigns completed with status `ok`. The main findings are summarized in `RESULTS.md`; the actual tables and figures are stored separately in `publication/`.

The most consistent descriptive finding is an advantage of covariance-projection averaging over MAP, particularly for QDA. Symmetry-based LDA shows smaller gains, mainly at small sample sizes. The WA variant does not show a consistent practical advantage on the observed grid. These are exploratory findings, not claims of universal superiority or established equivalence.

### Figures

| Material | Location |
| --- | --- |
| Synthetic learning curves (all models) | [Synthetic figures](experiments/publication/synthetic/figures/) |
| Separate LDA and QDA learning curves | [Synthetic figures by family](experiments/publication/synthetic/figures/by_family/) |
| Paired accuracy gains against baselines | [Balanced](experiments/publication/synthetic/figures/paired_accuracy_gains_balanced.png), [imbalanced](experiments/publication/synthetic/figures/paired_accuracy_gains_imbalanced.png) |
| Real-data learning curves | [WDBC figures](experiments/publication/breast/figures/) |
| Real-data separate model families | [WDBC figures by family](experiments/publication/breast/figures/by_family/) |

There are 42 PNG figures, exported at 300 DPI. Synthetic figures include accuracy, multiclass AUC, log-loss, oracle gap, fitting time and prediction time. The all-model and family-specific layouts use the same underlying results.

### Tables

| What you are looking for | File |
| --- | --- |
| Overall synthetic model performance, equal weight per scenario | [`overall_equal_scenario.csv`](experiments/publication/synthetic/tables/overall_equal_scenario.csv) ([LaTeX](experiments/publication/synthetic/tables/overall_equal_scenario.tex)) |
| Overall synthetic model performance, design-weighted | [`overall_design_weighted.csv`](experiments/publication/synthetic/tables/overall_design_weighted.csv) |
| Results broken down by scenario, dimension or class count | [`by_scenario.csv`](experiments/publication/synthetic/tables/by_scenario.csv), [`by_dimension_classes.csv`](experiments/publication/synthetic/tables/by_dimension_classes.csv), [`scenario_dimension_classes.csv`](experiments/publication/synthetic/tables/scenario_dimension_classes.csv) |
| Performance versus training size and regime | [`learning_curves.csv`](experiments/publication/synthetic/tables/learning_curves.csv) |
| Detailed factorial-cell summaries | [`cell_descriptive.csv`](experiments/publication/synthetic/tables/cell_descriptive.csv) |
| Paired effects, uncertainty and tests | [`paired_cells.csv`](experiments/publication/synthetic/tables/paired_cells.csv), [`paired_curves.csv`](experiments/publication/synthetic/tables/paired_curves.csv) |
| Calibration sensitivity | [`paired_curves_calibration_ok.csv`](experiments/publication/synthetic/tables/paired_curves_calibration_ok.csv), [`learning_curves_calibration_ok.csv`](experiments/publication/synthetic/tables/learning_curves_calibration_ok.csv) |
| Calibration and model execution diagnostics | [`calibration_by_scenario.csv`](experiments/publication/synthetic/tables/calibration_by_scenario.csv), [`calibration_dgps.csv`](experiments/publication/synthetic/tables/calibration_dgps.csv), [`model_status.csv`](experiments/publication/synthetic/tables/model_status.csv) |
| Overall WDBC performance | [`overall_descriptive.csv`](experiments/publication/breast/tables/overall_descriptive.csv) ([LaTeX](experiments/publication/breast/tables/overall_descriptive.tex)) |
| WDBC learning curves and paired split summaries | [`learning_curves.csv`](experiments/publication/breast/tables/learning_curves.csv), [`paired_splits_descriptive.csv`](experiments/publication/breast/tables/paired_splits_descriptive.csv) |

The detailed cell CSV files are large; download them rather than relying on GitHub's file preview. The headline LaTeX files contain tabular snippets that can be included in the manuscript.

**Read more:** [Main synthetic findings (Section 3)](experiments/RESULTS.md#3-synthetic-headline-performance), [Paired comparisons (Section 4)](experiments/RESULTS.md#4-learning-curves-and-paired-contrasts), [Recommended figures and tables (Section 9)](experiments/RESULTS.md#9-recommended-paper-figures-and-tables) and [Analysis output definitions](experiments/ANALYSIS.md#outputs).

## 9. Statistical analysis and interpretation

Synthetic comparisons are paired within tasks, with inner replications averaged within DGP before inference. The independently generated population is the unit of analysis at a fixed experimental cell. Scenario-level intervals quantify pointwise Monte Carlo uncertainty, not simultaneous confidence bands.

The report provides both equal-scenario and design-weighted summaries. They differ because the structured scenarios have additional permutation levels. The primary analysis retains all DGPs, including the 197 out of 3,960 that did not achieve the oracle calibration target within tolerance. A separate sensitivity analysis excludes those cases and records missing factorial cells.

Accuracy cell-level signed-rank tests were adjusted globally using Holm's method; none of the 41,184 comparisons survived that correction. The analysis is exploratory, so the results should be discussed in terms of estimated effects, uncertainty and observed patterns rather than confirmatory significance. For WDBC, split-level summaries are descriptive because the splits reuse the same dataset.

**Read more:** [Synthetic estimands](experiments/ANALYSIS.md#synthetic-estimands), [Multiplicity and inference (RESULTS.md, Section 5)](experiments/RESULTS.md#5-multiplicity-and-inference), [Calibration sensitivity (Section 6)](experiments/RESULTS.md#6-calibration-diagnostics-and-sensitivity), and [Known limitations (experiment documentation, Section 13)](experiments/README.md#13-known-limitations-and-development-rules).

## 10. Raw results and additional analysis

The repository intentionally tracks the analysis code, figures and statistical tables rather than the complete generated runs. The full model-level CSV/RDS files, manifests and logs are distributed separately to collaborators. The `results/` directory is ignored by Git for generated runs and analysis outputs.

When the shared results archive is extracted into `experiments/`, the relevant layout for the completed runs is:

```text
experiments/results/
├── runs/arxiv-v1-eden/           # Synthetic results, manifest, DGP/task metadata
├── real_data/breast-full-v1/    # WDBC results, manifest and task metadata
└── analysis/
    ├── synthetic/arxiv-v1-eden/ # Derived synthetic tables and figures
    └── breast/breast-full-v1/   # Derived WDBC tables and figures
```

Each consolidated results table contains one row per model evaluation. Use `(task_id, model)` as the key within a campaign; `task_id` identifies the shared data used for paired comparisons. Synthetic records include `dgp_id`, `replication_id`, scenario, dimension, class count, regime, realized sample sizes, calibration diagnostics, model specification, performance metrics and runtime. The manifest contains the resolved design and reproducibility information. Original synthetic DGP objects and checkpoint files may need to be retrieved from the cluster archive separately; they are not required to analyse the consolidated metrics.

**Read more:** [Output layout (Section 8.2)](experiments/README.md#82-output-layout), [Result columns (Section 8.3)](experiments/README.md#83-result-columns), [WDBC output format](experiments/BREAST.md#results) and [Final handover](experiments/ANALYSIS.md#final-handover).

## 11. Reproducing the experiments

You do not need to reproduce the full computational campaign to read the paper or use the tracked results. To run the experiments, use the R environment recorded in `experiments/renv.lock` (original run: R 4.6.1).

### Small local validation

From the repository root:

```bash
cd experiments
Rscript -e 'renv::restore(prompt = FALSE)'
Rscript scripts/smoke_test.R
Rscript scripts/test_dgp.R
Rscript scripts/test_evaluation.R
Rscript scripts/test_design.R
Rscript scripts/run_simulation.R quick 1 quick-local
Rscript scripts/aggregate_results.R quick-local
```

Use a new run ID if a previous run with that name has an incompatible configuration. The `quick` profile is for testing, not scientific reporting. The larger `pilot` and `eden_check` profiles provide additional validation. The full `arxiv_v1` profile is intended for substantial CPU workloads on Eden or an equivalent environment, not routine local testing.

### Regenerate statistical tables and figures

If the original aggregated RDS files and manifests are available in the expected directories, run from `experiments/`:

```bash
Rscript scripts/test_analysis.R
Rscript scripts/analyze_synthetic.R arxiv-v1-eden
Rscript scripts/analyze_breast.R breast-full-v1
Rscript scripts/replot_results.R
```

If the derived CSV tables are already present, only the last command is needed to regenerate figures. These commands write into `results/analysis/`; they do not automatically replace the tracked copies in `publication/`.

The WDBC benchmark has separate download and execution instructions. The Eden guide describes environment setup, validation, production runs, resuming jobs and collecting results.

**Read more:** [Local execution (Section 9)](experiments/README.md#9-how-to-run-locally), [Eden execution (Section 10)](experiments/README.md#10-run-on-eden-cpu-only), [Eden operational guide](experiments/cluster/EDEN.md), [WDBC protocol and commands](experiments/BREAST.md#run-from-experiments), and [Regenerating figures](experiments/ANALYSIS.md#regenerate-figures-only).

## 12. Working on the paper

For manuscript preparation, start with the existing experimental report and select the figures and tables relevant to the research questions. Use the raw results only when an additional breakdown or analysis is required. Record any new experimental settings or analysis decisions explicitly; do not silently replace the results of the completed campaigns.

The experimental documentation is the detailed technical reference. This root README is intended to remain a practical entry point for collaborators, so methodological details should be updated in the relevant document rather than duplicated here.

**Read more:** [Suggested manuscript text (RESULTS.md, Section 10)](experiments/RESULTS.md#10-draft-manuscript-text-english), [Handover checklist (Section 11)](experiments/RESULTS.md#11-handover-and-reproducibility-checklist), and [Development rules (experiment documentation, Section 13)](experiments/README.md#13-known-limitations-and-development-rules).
