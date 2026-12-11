#!/bin/bash
# One job-array task = one test from tests.csv. Submit with ./submit.sh (it makes logs/ first).
#
#   each task runs one MATLAB on 2 cores: the solver is one step after another,
#   so more cores barely help (4 threads were only 8% faster than 1); the speed-up
#   comes from all 20 tests running side by side.
#SBATCH --job-name=fluid-tests
#SBATCH --partition=cpu
#SBATCH --array=1-20
#SBATCH --cpus-per-task=2
#SBATCH --mem=16G
#SBATCH --time=1-12:00:00
#SBATCH --output=logs/%x_%A_%a.out

MODE=${MODE:-full}
cd "$SLURM_SUBMIT_DIR" || exit 1
command -v matlab >/dev/null 2>&1 || module load matlab
echo "task $SLURM_ARRAY_TASK_ID ($MODE) on $(hostname), $(date)"
matlab -batch "runCase(${SLURM_ARRAY_TASK_ID}, \"${MODE}\");"
