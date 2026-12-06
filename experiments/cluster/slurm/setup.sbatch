#!/usr/bin/env bash
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=02:00:00
#SBATCH --partition=student

set -euo pipefail
cd "${SLURM_SUBMIT_DIR:?}"
source cluster/env.sh
source cluster/runtime.sh
# Avoid concurrent restores in the same project.
lock=cluster/.setup-running
mkdir "$lock" || { echo 'Another setup is running, or a stale setup lock exists.' >&2; exit 1; }
trap 'rmdir "$lock"' EXIT
rm -f cluster/.runtime-ready
printf 'Setup job %s on %s at %s\n' "$SLURM_JOB_ID" "$(hostname)" "$(date -Is)"
# Restore on a compute node, not on the shared login node. Never snapshot here.
export MAKEFLAGS="-j1"
# Build fs using its bundled libuv.
export USE_BUNDLED_LIBUV=1
Rscript -e 'options(Ncpus = as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "4"))); renv::restore(prompt = FALSE)'
Rscript cluster/check_env.R
Rscript -e 'renv::status()'
# Mark only a successfully restored and verified environment as ready.
sha256sum renv.lock > cluster/.runtime-ready
printf 'Setup complete at %s\n' "$(date -Is)"
