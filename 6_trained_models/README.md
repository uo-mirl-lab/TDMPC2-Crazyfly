# Trained models

| Model | What it is | Result |
|---|---|---|
| **`delay4_w256_seed03`** | **The model we use.** Trained with the real drone's delay | **1.3 cm on the real drone** |
| `follow4_w256_seed04` | Same recipe, trained with a moving target | real drone: 14 cm from the moving target point at 0.8 m/s |
| `sim_champion_w512_seed04` | Best recipe in simulation. Not flown, planner too slow for the laptop | hover 0.9 cm in simulation, 78 % of the hard tests |
| `past/medium_w256_seed04` | First real flights, trained with almost no delay | 8.8 cm on the real drone, it bounces |
| `past/small_w128_seed03` | First real flights, smaller network | bounces too |

Real-drone errors are medians over one flight each. Every recipe was trained several times with different random
seeds; the number in the name is the one kept. `sim_champion` seed 4 is the best of 10 on the hard tests; the
average of the 10 is 72 %.

In each folder: `checkpoint/` (the weights after 1 million steps) and `.hydra/config.yaml` (the exact settings).
The matching recipe is in `4_training/configs/`.

To fly one: `--model delay4`, `follow4`, `medium` or `small`. For any other folder: `--run-dir <folder>`.
