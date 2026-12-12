#!/bin/bash
# Submit the tests to Slurm. Run on Unity from anywhere:
#   ./submit.sh quick       2 short test runs (W02 water, A02 air), ~30 min (2 h limit): check everything works first
#   ./submit.sh             all 20 tests
#   ./submit.sh 3,7,12      only these tests (ids from tests.csv / EXPECTED.md)
#   ./submit.sh 1-10        a range
set -e
cd "$(dirname "$0")"
mkdir -p logs
if [ "$1" = "quick" ]; then
    sbatch --array=2,12 --time=02:00:00 --export=ALL,MODE=quick run_tests.sbatch
else
    sbatch --array="${1:-1-20}" run_tests.sbatch
fi
echo "watch with:  squeue -u \$USER     logs in: $(pwd)/logs/"
