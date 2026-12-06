#!/usr/bin/env bash
# Read-only progress and scheduler status; run on the login node.
set -euo pipefail
cd "$(dirname "$0")/.."
run_id=${1:-arxiv-v1-eden}
[[ "$run_id" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || exit 2
root="results/runs/$run_id"
squeue --me || true
if [[ ! -d "$root" ]]; then
    echo "Run not initialized: $root"
    exit 0
fi
if [[ -f "$root/tasks.csv" ]]; then
    tasks=$(($(wc -l < "$root/tasks.csv") - 1))
    # Count distinct blocks using the known column name, not a fixed position.
    blocks=$(awk -F, 'NR==1 {for(i=1;i<=NF;i++) if($i=="\"block_id\"" || $i=="block_id") c=i; next} c {seen[$c]=1} END {for(i in seen)n++; print n+0}' "$root/tasks.csv")
    echo "Planned tasks: $tasks ($((tasks * 10)) model fits)"
else
    blocks=0
fi
complete=0
if [[ -d "$root/checkpoints" ]]; then
    complete=$(find "$root/checkpoints" -maxdepth 1 -type f -name 'block_*.rds' | wc -l)
fi
printf 'Completed checkpoints: %d / %d\n' "$complete" "$blocks"
if (( blocks > 0 )); then
    awk -v a="$complete" -v b="$blocks" 'BEGIN {printf "Progress: %.2f%%\n",100*a/b}'
fi
if [[ -d "$root/.running" ]]; then
    echo 'Run lock exists:'
    [[ ! -f "$root/.running/owner.txt" ]] || cat "$root/.running/owner.txt"
fi
