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
echo "task $SLURM_ARRAY_TASK_ID ($MODE) on $(hostname), $(date)"

# Unity needs a version: load MATLAB_MODULE if set (e.g. MATLAB_MODULE=matlab/r2024b ./submit.sh),
# otherwise the newest matlab module installed
if ! command -v matlab >/dev/null 2>&1; then
    MOD=${MATLAB_MODULE:-$(module -t avail matlab 2>&1 | grep -iE '^matlab/' | sed 's/(.*)//' | sort -V | tail -1)}
    echo "loading module: ${MOD:-none found}"
    [ -n "$MOD" ] && module load "$MOD"
fi
if ! command -v matlab >/dev/null 2>&1; then
    echo "ERROR: no matlab. Run 'module spider matlab' to see the versions, then submit with"
    echo "       MATLAB_MODULE=matlab/<version> ./submit.sh"
    exit 1
fi
echo "using $(command -v matlab)"

# time left in this job ([D-]HH:MM:SS) -> deadline 45 min before the limit, so a run
# that is too slow stops, saves its results and renders its videos instead of being killed
to_sec() {
    local t=$1 d=0 a b c
    if [[ $t == *-* ]]; then d=${t%%-*}; t=${t#*-}; fi
    IFS=: read -r a b c <<< "$t"
    if [ -z "$c" ]; then c=$b; b=$a; a=0; fi
    echo $(( d*86400 + 10#$a*3600 + 10#$b*60 + 10#$c ))
}
LEFT=$(squeue -h -j "$SLURM_JOB_ID" -o %L 2>/dev/null)
if [[ $LEFT =~ ^[0-9:-]+$ ]]; then
    export SIM_DEADLINE=$(( $(date +%s) + $(to_sec "$LEFT") - 2700 ))
    echo "time left $LEFT: simulation stops by $(date -d @$SIM_DEADLINE 2>/dev/null || echo $SIM_DEADLINE)"
fi
matlab -batch "runCase(${SLURM_ARRAY_TASK_ID}, \"${MODE}\");"
