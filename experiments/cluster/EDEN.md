# Running gipsDA simulations on Eden (CPU only)

These scripts adapt the `cluster/` workflow in the `efficient-llm-inference`
project to the R experiments. All paths below are relative to `experiments/`.
The existing Monte Carlo runner, checkpoints and model definitions remain in use.

## 1. Access and resources

Connect using your existing SSH alias `eden`. Outside the MiNI network, use the
faculty bastion as described in the NLP project's cluster/EDEN.md. Do not copy
its CUDA settings or Python environment into this project. Check that the Slurm
account you have been granted authorizes this research workload; ask the cluster
administrator if the account is restricted to course work.

References: https://hpc.mini.pw.edu.pl/dokuwiki/doku.php and
https://hpc.mini.pw.edu.pl/rules/. Inspect current allocations with `sfree`,
`sinfo -p student`, and `squeue --me`. The student partition was documented in the
NLP project as having a 24-hour time limit; check the current partition/account
limits if a submission is rejected. No GPU is requested. One Slurm task on one
node runs an R parent and up to `SLURM_CPUS_PER_TASK` forked workers. GPU nodes
can run CPU-only jobs if policy and scheduler permit; do not reserve unused GPUs.

## 2. Checkout and configuration

Commit the new cluster files on your laptop, then on Eden:

```bash
mkdir -p ~/projects
cd ~/projects
git clone --branch experiments/arxiv-v1 --single-branch https://github.com/fantasy2fry/gipsDA_paper.git
cd gipsDA_paper/experiments
cp cluster/.env.example cluster/.env
chmod 600 cluster/.env
nano cluster/.env
```

If the repo already exists, use `git switch experiments/arxiv-v1` and
`git pull --ff-only` instead of cloning again. For a private repo, use your
existing GitHub SSH setup (`git@github.com:fantasy2fry/gipsDA_paper.git`).

Set `SBATCH_ACCOUNT` to an authorized account. Leave `EDEN_NODE` empty to allow
Slurm to choose, or set it to `stud-2` if a specific node is appropriate.
Inspect available R runtimes:

```bash
command -v Rscript || true
Rscript --version 2>/dev/null || true
module avail R 2>&1 || true
command -v micromamba || true
command -v conda || true
```

The committed lockfile requires **R 4.6.1**. If the matching R is provided as a
module, set `R_MODULE` to the exact module name. If installed privately, set
`EDEN_R_BIN` to the absolute directory containing `Rscript`. If no matching runtime
exists, install a user-space R with the administrator's recommended method or
ask for the R module. For example, where micromamba and the exact conda-forge
version are available, create a separate environment with `r-base=4.6.1`
(and compilers/system libraries needed for source R packages). Do not use sudo
or alter the global R installation. `renv` does not install R itself. Do not
change `renv.lock` on Eden just to make setup succeed. A compiler, GMP, ICU,
libcurl and other development dependencies may be needed on Linux.

## 3. Restore R packages in a small batch job

```bash
bash cluster/submit.sh 02:00:00 setup 4 16G
squeue --me
ls -lt cluster/logs | head
```

Watch the job-specific log with `tail -f cluster/logs/slurm-JOBID-gips-setup.log`
(replace JOBID). `setup` checks the R version, runs `renv::restore()` on a compute
node, verifies every recorded package version and writes a local readiness stamp.
Wait for the setup job to finish successfully before submitting other jobs.
Do not run restore or change `.env`, the code or R runtime while jobs are active.
If setup fails, inspect the first compilation error. The job does not snapshot.

## 4. Validate the entire factor grid on Eden

```bash
bash cluster/submit.sh 02:00:00 eden_check 8 16G eden-check-v1
```

Runs all four existing tests and a reduced full-factorial simulation (198 DGPs,
792 blocks, 7920 fits, including 3 and 50 observations per class on average,
balanced and imbalanced classes). This exercises both BF and MH, all dimensions,
class counts, eigenvalue distributions and permutation settings. All result rows
must exist, but individual model failures are intentionally recorded, not hidden.
Review the status table, calibration failures, runtimes and warnings before a
publication run. Validation seeds are separate from the main run. Results:
`results/runs/eden-check-v1/results.csv`. Test resumption by submitting the exact
same command after it finishes; it should report zero pending DGPs. Existing
local Mac runs cannot be resumed on Linux because the manifest includes platform
and BLAS/LAPACK information; use separate run IDs.

## 5. Production

Review `config/arxiv_v1.R`, commit it, and do not edit the checkout during the
campaign. Current proposed design: 1,980 DGPs, 31,680 blocks, 95,040 replications,
950,400 model fits. Run only after successful validation:

```bash
DRY_RUN=1 bash cluster/submit.sh 24:00:00 arxiv_v1 32 64G arxiv-v1-eden
bash cluster/submit.sh 24:00:00 arxiv_v1 32 64G arxiv-v1-eden
```

The first command only tests scheduler feasibility; it does not reserve anything.
Monitor from the login host:

```bash
bash cluster/status.sh arxiv-v1-eden
squeue --me
sacct -j JOBID --format=JobID,State,Elapsed,AllocCPUS,ReqMem,MaxRSS,ExitCode
```

Logs live in `cluster/logs/`, outputs in `results/runs/<run_id>/`. Both are
ignored by Git. Check quota (Lustre file count is important):

```bash
lfs quota -hp $(id -u) /mnt/evafs
```

The original design creates at least 33,660 DGP/checkpoint files plus metadata.
Keep space for package caches, logs, aggregated CSV/RDS files and other projects.
Avoid `du` over the entire home on Lustre. Copy important results off the cluster.

## 6. Resume after cancellation or time limit

Do not submit overlapping jobs with the same run ID. `scancel JOBID` cancels a
job; completed atomically written checkpoint files remain. A forcibly terminated
R process may leave a `.running` directory. First verify the old job is terminal
with `squeue` and `sacct`, including all job steps; check the owner metadata:

```bash
cat results/runs/arxiv-v1-eden/.running/owner.txt
```

Only when no process is still working on that run, remove the stale lock:

```bash
rm -f results/runs/arxiv-v1-eden/.running/owner.txt
rmdir results/runs/arxiv-v1-eden/.running
```

Resubmit the same production command. CPU count/time may change, but code, config,
R/packages and platform signature must match. Incompatible resumes are refused.
If setup was forcibly interrupted, verify it is no longer active before removing
its empty `cluster/.setup-running/` directory, then resubmit setup.

## 7. Retrieve results (from laptop)

```bash
mkdir -p results/runs/arxiv-v1-eden
rsync -av --progress \
  eden:~/projects/gipsDA_paper/experiments/results/runs/arxiv-v1-eden/results.csv \
  results/runs/arxiv-v1-eden/
rsync -av --progress \
  eden:~/projects/gipsDA_paper/experiments/results/runs/arxiv-v1-eden/results.rds \
  eden:~/projects/gipsDA_paper/experiments/results/runs/arxiv-v1-eden/manifest.rds \
  eden:~/projects/gipsDA_paper/experiments/results/runs/arxiv-v1-eden/sessionInfo.txt \
  results/runs/arxiv-v1-eden/
```

Run the above from your local `experiments/` folder. For full archival replication,
also copy the `dgp/`, `checkpoints/`, `dgps.csv` and `tasks.csv` after completion;
consider creating a tar archive on Eden for the many small files. Do not commit
large raw results or credentials to Git. `results.csv` contains one row per model
and task; a complete campaign is required for the planned main analysis.

## Changes relative to the existing runner

- Add an `eden_check` profile and pass the actual Slurm CPU allocation to R.
- Refuse a worker count above the Slurm allocation and record run-lock ownership.
- Fix the integer-rounding edge case: `K=2`, average `n=3`, imbalanced previously
  yielded `(3,3)`; now it yields `(2,4)` in randomized class order.
- Preserve the existing config/arxiv_v1.R, model code and mean-scaling oracle.
- The full design remains a proposal. In `gipsqda`, for K=5/10, the three
  permutation labels rearrange the same set of groups (not three distinct
  global symmetry levels). Treat them as mixtures/replicate strata, or redesign
  this factor before committing a different final configuration.
