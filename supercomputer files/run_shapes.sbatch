#!/bin/bash
# One job-array task = one test from shape_tests.csv (circles and airfoils, air).
# Submit with ./submit_shapes.sh, which sets the time limit to end before the maintenance.
#SBATCH --job-name=fluid-shapes
#SBATCH --partition=cpu
#SBATCH --array=1-15
#SBATCH --cpus-per-task=2
#SBATCH --mem=24G
#SBATCH --time=19:00:00
#SBATCH --output=logs/%x_%A_%a.out

MODE=${MODE:-full}
cd "$SLURM_SUBMIT_DIR" || exit 1
echo "task $SLURM_ARRAY_TASK_ID ($MODE) on $(hostname), $(date)"

if ! command -v matlab >/dev/null 2>&1; then
    MOD=${MATLAB_MODULE:-$(module -t avail matlab 2>&1 | grep -iE '^matlab/' | sed 's/(.*)//' | sort -V | tail -1)}
    echo "loading module: ${MOD:-none found}"
    [ -n "$MOD" ] && module load "$MOD"
fi
if ! command -v matlab >/dev/null 2>&1; then
    echo "ERROR: no matlab. Run 'module spider matlab', then MATLAB_MODULE=matlab/<version> ./submit_shapes.sh"
    exit 1
fi
echo "using $(command -v matlab)"

# the job's real time left (Slurm may have shortened it to fit before the maintenance,
# see --time-min in submit_shapes.sh) -> stop simulating 75 min before the end,
# so there is time to save results and render the 5 outputs
to_sec() {
    local t=$1 d=0 a b c
    if [[ $t == *-* ]]; then d=${t%%-*}; t=${t#*-}; fi
    IFS=: read -r a b c <<< "$t"
    if [ -z "$c" ]; then c=$b; b=$a; a=0; fi
    echo $(( d*86400 + 10#$a*3600 + 10#$b*60 + 10#$c ))
}
LEFT=$(squeue -h -j "$SLURM_JOB_ID" -o %L 2>/dev/null)
if [[ $LEFT =~ ^[0-9:-]+$ ]]; then
    export SIM_DEADLINE=$(( $(date +%s) + $(to_sec "$LEFT") - 4500 ))
    echo "time left $LEFT: simulation stops by $(date -d @$SIM_DEADLINE 2>/dev/null || echo $SIM_DEADLINE)"
fi
matlab -batch "runShapeCase(${SLURM_ARRAY_TASK_ID}, \"${MODE}\");"
