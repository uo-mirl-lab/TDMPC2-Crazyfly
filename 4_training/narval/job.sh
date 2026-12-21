#!/bin/bash
# One job on Narval: train one seed, or test it. launch.sh submits these.
#   MODE=train   train CONFIG to STEPS, continuing from the last checkpoint if there is one
#   MODE=eval    normal tests and disturbances (task_eval.py)
#   MODE=stress  hard tests (stress_eval.py)
#   MODE=follow  still and moving targets with the real drone's delay (follow_eval.py)
#SBATCH --account=def-cbelling-ab
#SBATCH --gres=gpu:a100_2g.10gb:1
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=3:00:00
#SBATCH --job-name=tdmpc2
#SBATCH --output=%x-%A_%a.out
set -e

MODE=${MODE:-train}
CONFIG=${CONFIG:-}
BATCH=${BATCH:?set BATCH, e.g. delay4}
STEPS=${STEPS:-1000000}
EXTRA=${EXTRA:-}
SEED=$SLURM_ARRAY_TASK_ID
BATCH_DIR=$SCRATCH/tdmpc2/$BATCH
RUN_DIR=$BATCH_DIR/$(printf "seed_%02d" "$SEED")

cd "${REPO:?set REPO, the folder of this repository on Narval}"
PY="bash 4_training/narval/python.sh"
mkdir -p "$RUN_DIR"
echo "$MODE seed $SEED of $BATCH on $(hostname), $(date), commit $(git rev-parse --short HEAD)"
nvidia-smi -L

if [ "$MODE" = "train" ]; then
  : "${CONFIG:?set CONFIG}"
  # Record what this batch ran: one entry per launch (each piece appends one).
  COMMIT=$(git rev-parse HEAD)
  DIRTY=$([ -n "$(git status --porcelain)" ] && echo true || echo false)
  echo "{\"seed\": $SEED, \"config\": \"$CONFIG\", \"extra\": \"$EXTRA\", \"steps\": $STEPS, \"commit\": \"$COMMIT\", \"uncommitted_changes\": $DIRTY, \"job\": \"${SLURM_ARRAY_JOB_ID}_${SEED}\", \"start\": \"$(date -Is)\"}" >> "$BATCH_DIR/launches.jsonl"
  nvidia-smi --query-gpu=timestamp,utilization.gpu,memory.used,memory.total \
    --format=csv -l 30 >> "$RUN_DIR/gpu_usage.csv" 2>&1 &
  GPU_LOGGER=$!
  trap 'kill $GPU_LOGGER 2>/dev/null || true' EXIT
  if [ ! -d "$RUN_DIR/checkpoint/$STEPS" ]; then
    $PY 4_training/train_hover.py --config-name="$CONFIG" seed="$SEED" \
      max_steps="$STEPS" hydra.run.dir="$RUN_DIR" $EXTRA
  fi
  echo "seed $SEED trained to $STEPS steps, $(date)"
elif [ "$MODE" = "eval" ]; then
  # EXPECT_STEPS: refuse to test a run whose training did not finish.
  if [ -n "${EXPECT_STEPS:-}" ] && [ ! -d "$RUN_DIR/checkpoint/$EXPECT_STEPS" ]; then
    echo "seed $SEED: no checkpoint at $EXPECT_STEPS steps, not testing"; exit 1
  fi
  $PY 5_testing/task_eval.py "$RUN_DIR" --all ${EVAL_ARGS:-}
  echo "seed $SEED tested, $(date)"
elif [ "$MODE" = "follow" ]; then
  # follow_eval.py (wave 9, Dec 8, 2026): still and moving targets under real-drone delays.
  if [ -n "${EXPECT_STEPS:-}" ] && [ ! -d "$RUN_DIR/checkpoint/$EXPECT_STEPS" ]; then
    echo "seed $SEED: no checkpoint at $EXPECT_STEPS steps, not testing"; exit 1
  fi
  $PY 5_testing/follow_eval.py "$RUN_DIR" ${EVAL_ARGS:-}
  echo "seed $SEED follow-tested, $(date)"
elif [ "$MODE" = "stress" ]; then
  # stress_eval.py: harder conditions than task_eval (Nov 22, 2026), final snapshot.
  # STRESS_MODES: planner, plan64x2, policy (policy network alone = the laptop mode), comma separated.
  $PY 5_testing/stress_eval.py "$RUN_DIR" --modes "${STRESS_MODES:-planner,plan64x2}" --set "${STRESS_SET:-stress}"
  echo "seed $SEED stress-tested, $(date)"
else
  echo "unknown MODE $MODE"; exit 1
fi
