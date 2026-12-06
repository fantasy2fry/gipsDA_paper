#!/usr/bin/env bash
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --time=02:00:00
#SBATCH --partition=student

set -euo pipefail
cd "${SLURM_SUBMIT_DIR:?}"
source cluster/env.sh
source cluster/runtime.sh
profile=${1:?Missing profile}
run_id=${2:?Missing run ID}
workers=${SLURM_CPUS_PER_TASK:?Slurm did not allocate CPUs}
[[ "$workers" =~ ^[1-9][0-9]*$ ]] || exit 1
# No install/restore during a simulation. Verify the setup stamp and packages.
[[ ! -d cluster/.setup-running ]] || { echo 'Setup is still running.' >&2; exit 1; }
[[ -f cluster/.runtime-ready ]] || { echo 'Submit the setup job first.' >&2; exit 1; }
sha256sum -c cluster/.runtime-ready
printf 'Job %s | host=%s | profile=%s | run=%s | workers=%s | %s\n' \
    "$SLURM_JOB_ID" "$(hostname)" "$profile" "$run_id" "$workers" "$(date -Is)"
git rev-parse HEAD
Rscript cluster/check_env.R
# End-to-end tests, followed by full-factorial reduced-cost cluster validation.
if [[ "$profile" == eden_check ]]; then
    for test in smoke_test test_dgp test_evaluation test_design; do
        echo "== $test =="
        Rscript "scripts/$test.R"
    done
fi
# One R parent process, forking at most one worker per allocated CPU.
Rscript scripts/run_simulation.R "$profile" "$workers" "$run_id"

# Distributed shards are aggregated only after merging.
if [[ "${GIPS_SHARD_COUNT:-1}" != "1" ]]; then
    printf 'Shard %s/%s completed at %s\n' \
        "$GIPS_SHARD_INDEX" \
        "$GIPS_SHARD_COUNT" \
        "$(date -Is)"

    exit 0
fi

Rscript scripts/aggregate_results.R "$run_id"
# The existing aggregator accepts partial results. A successful Slurm job must not.
Rscript -e 'a <- commandArgs(TRUE); d <- file.path("results", "runs", a[1]); m <- readRDS(file.path(d,"manifest.rds")); x <- readRDS(file.path(d,"results.rds")); stopifnot(nrow(x) == nrow(m$signature$design$tasks)*10L, !anyDuplicated(x[c("task_id","model")])); cat("Complete campaign:",nrow(x),"model results\n")' "$run_id"
printf 'Job %s complete at %s\n' "$SLURM_JOB_ID" "$(date -Is)"
