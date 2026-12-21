#!/bin/bash
# Copy the results of the runs from Narval into outputs/, without the large checkpoints.
# From the repository root, with a working `ssh narval`:
#   bash 4_training/narval/pull_results.sh
set -e
mkdir -p outputs
SCRATCH_DIR=$(ssh narval 'echo $SCRATCH')
rsync -am --exclude='checkpoint/' --exclude='snapshots/' "narval:$SCRATCH_DIR/tdmpc2/" outputs/
