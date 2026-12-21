"""Train a TD-MPC2 hover model. The recipe is a file in 4_training/configs/.

    .venv/bin/python 4_training/train_hover.py --config-name=delay4 seed=0

A full run is 1 million steps. Any setting can be changed on the command line,
e.g. max_steps=4096 for a quick check.
"""

from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import setup_paths  # noqa: E402,F401  (makes the numbered folders importable)

import gymnasium as gym
from crazyflie_hover import CrazyflieHoverEnv

gym.register("CrazyflieHover-v0", entry_point=CrazyflieHoverEnv)

from tdmpc2_jax.train import train

if __name__ == "__main__":
    if not any(arg.startswith("--config-name") for arg in sys.argv[1:]):
        sys.argv.append("--config-name=delay4")
    sys.argv.append(f"--config-path={setup_paths.CONFIGS}")
    train()
