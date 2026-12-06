# Wisconsin Diagnostic Breast Cancer dataset

Source: UCI Machine Learning Repository, Breast Cancer Wisconsin (Diagnostic),
<https://archive.ics.uci.edu/dataset/17/breast+cancer+wisconsin+diagnostic>.

Download from `experiments/`:

```bash
mkdir -p data
curl -fL https://archive.ics.uci.edu/ml/machine-learning-databases/breast-cancer-wisconsin/wdbc.data -o data/wdbc.data
```

The original headerless file has 569 rows: identifier, diagnosis (`B` or `M`),
then 30 numeric predictors. There are 357 benign and 212 malignant observations.
The loader checks this structure and removes the identifier before fitting.
No random-forest feature selection, imputation, global standardization, or other
external feature transformation is applied in the primary experiment. The
classifiers retain their own internal estimation/regularization procedures.
Keep the source and file checksum with the run; the raw data checksum is part
of the manifest. Do not substitute the older Wisconsin (Original) dataset.
