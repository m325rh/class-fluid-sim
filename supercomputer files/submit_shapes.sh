#!/bin/bash
# Submit the circle and airfoil tests (shape_tests.csv) to Slurm, timed to end before maintenance.
#   ./submit_shapes.sh quick      2 short runs (C03 circle, F04 airfoil), ~20 min: check it works first
#   ./submit_shapes.sh            all 15 tests
#   ./submit_shapes.sh 1-6        only the circles;  ./submit_shapes.sh 7-15  only the airfoils
#   ./submit_shapes.sh 3,5        only these tests
# The time limit is the time until MAINT (minus 15 min), at most 19 h. --time-min lets Slurm
# start a job later with a shorter limit instead of leaving it stuck with
# "ReqNodeNotAvail, Reserved for maintenance". Runs that run out of time stop early and
# still save their results and videos.
set -e
cd "$(dirname "$0")"
mkdir -p logs
MAINT=${MAINT:-"2026-12-13 17:00"}            # Unity maintenance start (local time)
left=$(( $(date -d "$MAINT" +%s) - $(date +%s) - 900 ))
max=$(( 19*3600 ))
(( left > max )) && left=$max
if (( left < 7200 )); then
    echo "only $((left/60)) min before maintenance ($MAINT): too little to run. Change MAINT=... if it moved."
    exit 1
fi
TIME=$(printf '%d:%02d:00' $((left/3600)) $(((left%3600)/60)))
echo "time limit $TIME (maintenance $MAINT)"
if [ "$1" = "quick" ]; then
    sbatch --array=3,10 --time=01:30:00 --export=ALL,MODE=quick run_shapes.sbatch
else
    sbatch --array="${1:-1-15}" --time="$TIME" --time-min=03:00:00 run_shapes.sbatch
fi
echo "watch with:  squeue -u \$USER     logs in: $(pwd)/logs/fluid-shapes_*"
