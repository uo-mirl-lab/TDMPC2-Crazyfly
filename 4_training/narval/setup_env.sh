#!/bin/bash
# One-time Python setup on an Alliance cluster. Run on a LOGIN node (compute
# nodes have no internet), from the repository root:
#
#   bash 4_training/narval/setup_env.sh
#
# The cluster's own Python packages do not include MuJoCo 3.4.0 (the physics
# version used at home), so Python runs inside a plain Python 3.11 container
# where the exact same versions install from PyPI. The packages live in
# ~/envs/tdmpc2-ct; the container only provides Python itself.
set -e

module load apptainer
export APPTAINER_CACHEDIR=$SCRATCH/.apptainer
mkdir -p ~/containers ~/envs

IMAGE=~/containers/python311.sif
[ -f $IMAGE ] || apptainer pull $IMAGE docker://python:3.11-slim
# --cleanenv keeps the cluster's pip settings out of the container.
RUN="apptainer exec --cleanenv $IMAGE"

[ -d ~/envs/tdmpc2-ct ] || $RUN python -m venv ~/envs/tdmpc2-ct
$RUN ~/envs/tdmpc2-ct/bin/pip install --upgrade pip
# Exact versions from the home PC (made with `uv pip freeze`), so results from
# both machines can be compared directly.
$RUN ~/envs/tdmpc2-ct/bin/pip install -r 4_training/narval/requirements-lock.txt

# mujoco_playground needs the MuJoCo robot library and downloads it with git the first time. The container
# has no git and the compute nodes have no internet, so it is downloaded here, in the version it asks for.
LIBRARY=~/envs/tdmpc2-ct/lib/python3.11/site-packages/mujoco_playground/external_deps/mujoco_menagerie
if [ ! -d "$LIBRARY" ]; then
  rm -rf "$LIBRARY.part"
  git init -q "$LIBRARY.part"
  git -C "$LIBRARY.part" fetch -q --depth 1 https://github.com/deepmind/mujoco_menagerie.git \
    14ceccf557cc47240202f2354d684eca58ff8de4
  git -C "$LIBRARY.part" checkout -q FETCH_HEAD
  mv "$LIBRARY.part" "$LIBRARY"
fi

$RUN ~/envs/tdmpc2-ct/bin/python -c "import jax, mujoco, mujoco_playground; print('jax', jax.__version__, '| mujoco', mujoco.__version__)"
echo "Environment ready: ~/envs/tdmpc2-ct (run it with 4_training/narval/python.sh)"
