#!/usr/bin/env bash
# Source from any directory. The experiment project is experiments/.
_eden_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! -f "$_eden_root/cluster/.env" ]]; then
    echo 'Copy cluster/.env.example to cluster/.env and configure SBATCH_ACCOUNT.' >&2
    return 1 2>/dev/null || exit 1
fi
# shellcheck source=/dev/null
source "$_eden_root/cluster/.env"
export SBATCH_ACCOUNT="${SBATCH_ACCOUNT:-}"
export EDEN_PARTITION="${EDEN_PARTITION:-student}"
export EDEN_NODE="${EDEN_NODE:-}"
export R_MODULE="${R_MODULE:-}"
export EDEN_R_BIN="${EDEN_R_BIN:-}"
export MAIL_USER="${MAIL_USER:-}"
export EXPERIMENT_ROOT="$_eden_root"
export LOG_DIR="$EXPERIMENT_ROOT/cluster/logs"
export RENV_PROJECT="$EXPERIMENT_ROOT"
# Each fork is single-threaded; Slurm CPU allocation bounds the fork count.
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
export BLIS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 NUMEXPR_NUM_THREADS=1
export OMP_DYNAMIC=FALSE MKL_DYNAMIC=FALSE
mkdir -p "$LOG_DIR"
cd "$EXPERIMENT_ROOT" || return 1
unset _eden_root
