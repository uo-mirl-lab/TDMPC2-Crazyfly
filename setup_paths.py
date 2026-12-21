"""Makes the numbered folders importable. Every script starts with `import setup_paths`.

The folders are numbered in reading order, so their files import each other by
name (`import hover_task`, `import rate_control`) whatever folder they are in.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FOLDERS = ["1_drone_physics", "2_flight_conditions", "3_tdmpc2_brain", "4_training", "5_testing", "5_testing/baselines", "7_real_drone"]
CONFIGS = ROOT / "4_training" / "configs"     # training recipes
MODELS = ROOT / "6_trained_models"            # trained models
FLIGHTS = ROOT / "8_results" / "flights"      # logs of every flight

for folder in reversed(FOLDERS):
    path = str(ROOT / folder)
    if path not in sys.path:
        sys.path.insert(0, path)
