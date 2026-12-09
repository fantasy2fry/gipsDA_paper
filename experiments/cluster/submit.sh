#!/usr/bin/env bash
# Usage: bash cluster/submit.sh TIME PROFILE CPUS MEM [RUN_ID]
# e.g. bash cluster/submit.sh 02:00:00 setup 4 16G
#      bash cluster/submit.sh 02:00:00 eden_check 8 16G eden-check-v1
#      bash cluster/submit.sh 24:00:00 arxiv_v1 32 64G arxiv-v1-eden
set -euo pipefail
cd "$(dirname "$0")/.."
source cluster/env.sh
if [[ $# -lt 4 || $# -gt 5 ]]; then
    echo 'Usage: bash cluster/submit.sh TIME PROFILE CPUS MEM [RUN_ID]' >&2
    exit 2
fi
time_limit=$1; profile=$2; cpus=$3; mem=$4; run_id=${5:-$profile}
[[ -n "$SBATCH_ACCOUNT" ]] || { echo 'Set SBATCH_ACCOUNT in cluster/.env.' >&2; exit 1; }
[[ "$cpus" =~ ^[1-9][0-9]*$ ]] || { echo 'CPUS must be a positive integer.' >&2; exit 2; }
[[ "$run_id" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || { echo 'Invalid run ID.' >&2; exit 2; }
case "$profile" in
    setup|quick|pilot|eden_check|arxiv_v1) ;;
    *) echo "Unknown profile: $profile" >&2; exit 2;;
esac
# One node is required by mclapply. Do not request GPU resources inherited
# from a previous project. A node restriction is optional, not a requirement.
unset SBATCH_GRES SBATCH_GPUS SBATCH_GPUS_PER_NODE SBATCH_GPUS_PER_TASK SBATCH_GPUS_PER_SOCKET SBATCH_TRES_PER_TASK
opts=(--partition="$EDEN_PARTITION" --account="$SBATCH_ACCOUNT" --nodes=1 --ntasks=1
      --cpus-per-task="$cpus" --mem="$mem" --time="$time_limit"
      --job-name="gips-${run_id}" --chdir="$EXPERIMENT_ROOT"
      --output="$LOG_DIR/slurm-%j-%x.log" --open-mode=append --export=ALL)
if [[ -n "$EDEN_NODE" ]]; then
    [[ "$EDEN_NODE" =~ ^stud-[123]$ ]] || { echo 'Choose one node: stud-1, stud-2 or stud-3.' >&2; exit 2; }
    opts+=(--nodelist="$EDEN_NODE")
fi
[[ -z "$MAIL_USER" ]] || opts+=(--mail-type=END,FAIL --mail-user="$MAIL_USER")
[[ "${DRY_RUN:-0}" != 1 ]] || opts+=(--test-only)
if [[ "$profile" == setup ]]; then
    sbatch "${opts[@]}" cluster/slurm/setup.sbatch
else
    [[ -f "config/$profile.R" ]] || { echo "Missing config/$profile.R" >&2; exit 1; }
    sbatch "${opts[@]}" cluster/slurm/run.sbatch "$profile" "$run_id"
fi
