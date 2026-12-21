#!/bin/bash
# Train one recipe on Narval for several seeds, then test every seed. Run on a login node:
#
#   bash 4_training/narval/launch.sh delay4            # seeds 0 to 10
#   SEEDS=0-2 bash 4_training/narval/launch.sh follow4
#
# The recipe is a file of 4_training/configs/. Results: $SCRATCH/tdmpc2/<recipe>/seed_XX/
# A 1M-step run is two jobs of 500k steps: the second continues from the first one's checkpoint.
set -e
RECIPE=${1:?give a recipe, e.g. delay4}
SEEDS=${SEEDS:-0-10}
export REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
JOB=$REPO/4_training/narval/job.sh
[ -f "$REPO/4_training/configs/$RECIPE.yaml" ] || { echo "no recipe $RECIPE in 4_training/configs"; exit 1; }
mkdir -p "$SCRATCH/tdmpc2"
cd "$SCRATCH"          # the job logs land here

after=""
for steps in 500000 1000000; do
  id=$(sbatch --parsable --array=$SEEDS --job-name=$RECIPE $after \
       --export=ALL,MODE=train,CONFIG=$RECIPE,BATCH=$RECIPE,STEPS=$steps "$JOB")
  echo "$RECIPE: train to $steps steps, job $id"
  after="--dependency=aftercorr:$id"
done
for mode in eval stress follow; do
  id=$(sbatch --parsable --array=$SEEDS --job-name=$RECIPE-$mode $after \
       --export=ALL,MODE=$mode,BATCH=$RECIPE,EXPECT_STEPS=1000000 "$JOB")
  echo "$RECIPE: $mode tests, job $id"
done
